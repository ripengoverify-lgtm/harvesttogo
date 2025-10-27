import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'package:image/image.dart' as img;
import 'package:tflite_flutter/tflite_flutter.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:flutter/foundation.dart';

class PapayaBboxLive {
  final Rect rect;
  final double score;
  final String label;

  PapayaBboxLive({required this.rect, required this.score, required this.label});
}

class PapayaBboxLiveCameraPage extends StatefulWidget {
  const PapayaBboxLiveCameraPage({Key? key}) : super(key: key);

  @override
  State<PapayaBboxLiveCameraPage> createState() => _PapayaBboxLiveCameraPageState();
}

class _PapayaBboxLiveCameraPageState extends State<PapayaBboxLiveCameraPage> {
  CameraController? _controller;
  Interpreter? _interpreter;
  Interpreter? _typeInterpreter;
  Interpreter? _stageInterpreter;
  Interpreter? _qualityInterpreter; // <-- added
  bool _isCameraInitialized = false;
  bool _isModelLoaded = false;
  List<PapayaBboxLive> _boxes = [];

  final int inputSize = 640;
  final String modelAsset = 'assets/papaya_box.tflite';
  final String labelAsset = 'assets/live_papaya_labels.txt';
  List<String> labels = [];

  String? _modelPathOnDisk;

  bool _isBusy = false;
  int _lastRun = 0;
  final int inferenceIntervalMs = 200;

  final List<String> typeLabels = ["Other", "Red Lady", "Sinta"];
  final List<String> stageLabels = [
    "Harvest",
    "Post-Harvest",
    "Pre-Harvest",
    "Ready to Eat"
  ];
  final List<String> qualityLabels = ["Rotten", "Fresh"]; // <-- added

  @override
  void initState() {
    super.initState();
    _initCamera();
    _loadLabelsAndModel();
  }

  Future<void> _loadLabelsAndModel() async {
    try {
      final labelString = await rootBundle.loadString(labelAsset);
      labels = labelString
          .split('\n')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();
    } catch (e) {
      labels = ["Papaya"];
      debugPrint('⚠ Failed to load labels: $e');
    }
    await _loadModel();
    await _loadTypeAndStageModels(); // still same name, now also loads quality
  }

  Future<void> _initCamera() async {
    final cameras = await availableCameras();
    if (cameras.isNotEmpty) {
      _controller = CameraController(
        cameras[0],
        ResolutionPreset.high,
        imageFormatGroup: ImageFormatGroup.yuv420,
      );
      await _controller!.initialize();
      _controller!.startImageStream(_processCameraImage);
      if (mounted) setState(() => _isCameraInitialized = true);
    }
  }

  Future<void> _loadModel() async {
    try {
      final byteData = await rootBundle.load(modelAsset);
      final directory = await getApplicationDocumentsDirectory();
      final modelFile = File('${directory.path}/${modelAsset.split('/').last}');
      await modelFile.writeAsBytes(byteData.buffer.asUint8List(), flush: true);

      _interpreter = Interpreter.fromFile(modelFile);
      _modelPathOnDisk = modelFile.path;

      setState(() => _isModelLoaded = true);
    } catch (e) {
      _isModelLoaded = false;
      debugPrint('⚠ Failed to load model: $e');
    }
  }

  // Modified to also load quality model (minimal change)
  Future<void> _loadTypeAndStageModels() async {
    try {
      final typeData = await rootBundle.load('assets/papaya_type_new.tflite');
      final stageData = await rootBundle.load('assets/papaya_model_1.tflite');
      // load quality model
      final qualityData = await rootBundle.load('assets/papaya_quality.tflite');
      final dir = await getApplicationDocumentsDirectory();

      final typeFile = File('${dir.path}/papaya_type_new.tflite');
      final stageFile = File('${dir.path}/papaya_model_1.tflite');
      final qualityFile = File('${dir.path}/papaya_quality.tflite');
      await typeFile.writeAsBytes(typeData.buffer.asUint8List());
      await stageFile.writeAsBytes(stageData.buffer.asUint8List());
      await qualityFile.writeAsBytes(qualityData.buffer.asUint8List());

      _typeInterpreter = Interpreter.fromFile(typeFile);
      _stageInterpreter = Interpreter.fromFile(stageFile);
      _qualityInterpreter = Interpreter.fromFile(qualityFile);
    } catch (e) {
      debugPrint('⚠ Failed to load type/stage models: $e');
    }
  }

  void _processCameraImage(CameraImage image) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    if (_isBusy || now - _lastRun < inferenceIntervalMs) return;
    _isBusy = true;
    _lastRun = now;

    if (!_isModelLoaded || _interpreter == null || _modelPathOnDisk == null) {
      _isBusy = false;
      return;
    }

    try {
      // Run YOLO inference in a separate isolate
      final results = await compute(_runInference, {
        "image": image,
        "inputSize": inputSize,
        "labels": labels,
        "modelPath": _modelPathOnDisk!,
        "cameraLens": _controller!.description.lensDirection, // pass lens info
      });

      if (mounted) {
        // Convert full camera image once with rotation/mirroring
        final fullImage = _convertYUV420toImage(
          image,
          direction: _controller!.description.lensDirection,
        );

        final List<PapayaBboxLive> updatedBoxes = [];
        for (var box in results) {
          // ✅ FIXED copyCrop API
          final cropped = img.copyCrop(
            fullImage,
            x: box.rect.left.toInt().clamp(0, fullImage.width - 1),
            y: box.rect.top.toInt().clamp(0, fullImage.height - 1),
            width: box.rect.width.toInt().clamp(1, fullImage.width),
            height: box.rect.height.toInt().clamp(1, fullImage.height),
          );

          String typeLabel = "";
          String stageLabel = "";
          String qualityLabel = "";

          if (_typeInterpreter != null) {
            final resType = await _runSingleModel(cropped, _typeInterpreter!, typeLabels, 128);
            // append confidence percentage
            typeLabel = "${resType["label"]} ${(resType["confidence"] * 100).toStringAsFixed(1)}%";
          }
          if (_stageInterpreter != null) {
            final resStage = await _runSingleModel(cropped, _stageInterpreter!, stageLabels, 128);
            stageLabel = "${resStage["label"]} ${(resStage["confidence"] * 100).toStringAsFixed(1)}%";
          }
          // run quality model (new)
          if (_qualityInterpreter != null) {
            final resQuality = await _runSingleModel(cropped, _qualityInterpreter!, qualityLabels, 128);
            qualityLabel = "${resQuality["label"]} ${(resQuality["confidence"] * 100).toStringAsFixed(1)}%";
          }

          updatedBoxes.add(PapayaBboxLive(
            rect: box.rect,
            score: box.score,
            label: "$typeLabel\n$stageLabel\n$qualityLabel", // line breaks (no arrows)
          ));
        }

        setState(() => _boxes = updatedBoxes);
      }
    } catch (e) {
      debugPrint('⚠ Inference error: $e');
    }

    _isBusy = false;
  }

  // ---------- STATIC METHODS FOR BBOX / MODEL ----------
  static Future<Map<String, dynamic>> _runSingleModel(
    img.Image image,
    Interpreter interpreter,
    List<String> labels,
    int modelInputSize,
  ) async {
    final resized = img.copyResize(image, width: modelInputSize, height: modelInputSize);

    final input = List.generate(modelInputSize, (y) {
      return List.generate(modelInputSize, (x) {
        final pixel = resized.getPixel(x, y);
        return [
          pixel.r / 255.0,
          pixel.g / 255.0,
          pixel.b / 255.0,
        ];
      });
    });
    final inputTensor = [input];

    final output = List.generate(1, (_) => List<double>.filled(labels.length, 0.0));
    interpreter.run(inputTensor, output);

    final List<double> scores = List<double>.from(output[0]);
    final double topScore = scores.reduce((a, b) => a > b ? a : b);
    final int predIndex = scores.indexOf(topScore);

    return {"label": labels[predIndex], "confidence": scores[predIndex]};
  }

  static List<PapayaBboxLive> _runInference(Map<String, dynamic> args) {
    final CameraImage image = args["image"];
    final int inputSize = args["inputSize"];
    final List<String> labels = args["labels"];
    final String modelPath = args["modelPath"];

    final rgbImage = _convertYUV420toImage(image);
    final resized = img.copyResize(rgbImage, width: inputSize, height: inputSize);

    final input = List.generate(inputSize, (y) =>
        List.generate(inputSize, (x) {
          final pixel = resized.getPixel(x, y);
          return [
            pixel.r / 255.0,
            pixel.g / 255.0,
            pixel.b / 255.0,
          ];
        })
    );
    final inputTensor = [input];

    final interpreter = Interpreter.fromFile(File(modelPath));
    final outputShape = interpreter.getOutputTensor(0).shape;
    var output = List.generate(outputShape[0], (_) =>
        List.generate(outputShape[1], (_) => List.filled(outputShape[2], 0.0)));

    interpreter.run(inputTensor, output);
    interpreter.close();

    return _parseDetectionsYOLO(output, labels, inputSize);
  }

  static List<PapayaBboxLive> _parseDetectionsYOLO(List output, List<String> labels, int inputSize) {
    final out = output[0];
    final numChannel = out.length;
    final numElements = out[0].length;
    const threshold = 0.1;

    List<PapayaBboxLive> boxes = [];

    for (int c = 0; c < numElements; c++) {
      final cx = out[0][c];
      final cy = out[1][c];
      final w = out[2][c];
      final h = out[3][c];

      for (int j = 5; j < numChannel; j++) {
        final conf = out[j][c];
        if (conf > threshold && (j - 5) < labels.length) {
          final x1 = cx - (w / 2.0);
          final y1 = cy - (h / 2.0);
          final x2 = cx + (w / 2.0);
          final y2 = cy + (h / 2.0);

          if (x1 < 0 || x2 > 1 || y1 < 0 || y2 > 1) continue;

          boxes.add(PapayaBboxLive(
            rect: Rect.fromLTWH(
              x1 * inputSize,
              y1 * inputSize,
              (x2 - x1) * inputSize,
              (y2 - y1) * inputSize,
            ),
            score: conf,
            label: labels[j - 5],
          ));
        }
      }
    }

    return _nonMaxSuppression(boxes, 0.5);
  }

  static List<PapayaBboxLive> _nonMaxSuppression(List<PapayaBboxLive> boxes, double iouThreshold) {
    boxes.sort((a, b) => b.score.compareTo(a.score));
    final selected = <PapayaBboxLive>[];

    while (boxes.isNotEmpty) {
      final best = boxes.removeAt(0);
      selected.add(best);
      boxes.removeWhere((box) => _iou(best.rect, box.rect) > iouThreshold);
    }
    return selected;
  }

  static double _iou(Rect a, Rect b) {
    final inter = a.intersect(b).width * a.intersect(b).height;
    if (inter <= 0) return 0.0;
    final union = a.width * a.height + b.width * b.height - inter;
    return inter / union;
  }

  static img.Image _convertYUV420toImage(CameraImage image, {CameraLensDirection direction = CameraLensDirection.back}) {
    final int width = image.width;
    final int height = image.height;
    final img.Image imgRGB = img.Image(width: width, height: height);

    final yPlane = image.planes[0];
    final uPlane = image.planes[1];
    final vPlane = image.planes[2];

    final uvRowStride = uPlane.bytesPerRow;
    final uvPixelStride = uPlane.bytesPerPixel ?? 1;

    final yBytes = yPlane.bytes;
    final uBytes = uPlane.bytes;
    final vBytes = vPlane.bytes;

    for (int y = 0; y < height; y++) {
      final int uvRow = (y >> 1) * uvRowStride;
      for (int x = 0; x < width; x++) {
        final int yIndex = y * yPlane.bytesPerRow + x;
        final int uvIndex = uvRow + (x >> 1) * uvPixelStride;

        final int Y = yBytes[yIndex];
        final int U = uBytes[uvIndex];
        final int V = vBytes[uvIndex];

        final double rD = Y + 1.370705 * (V - 128);
        final double gD = Y - 0.337633 * (U - 128) - 0.698001 * (V - 128);
        final double bD = Y + 1.732446 * (U - 128);

        imgRGB.setPixelRgba(
          x,
          y,
          math.max(0, math.min(255, rD.round())),
          math.max(0, math.min(255, gD.round())),
          math.max(0, math.min(255, bD.round())),
          255,
        );
      }
    }

    // ✅ FIXED copyRotate API
    img.Image rotated = img.copyRotate(imgRGB, angle: 90);

    // Mirror horizontally if front camera
    if (direction == CameraLensDirection.front) {
      rotated = img.flipHorizontal(rotated);
    }

    return rotated;
  }

  @override
  void dispose() {
    _controller?.dispose();
    _interpreter?.close();
    _typeInterpreter?.close();
    _stageInterpreter?.close();
    _qualityInterpreter?.close(); // <-- close quality interpreter
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Papaya Detection')),
      body: !_isCameraInitialized || !_isModelLoaded || _controller == null
          ? const Center(child: CircularProgressIndicator())
          : Stack(
              fit: StackFit.expand,
              children: [
                FittedBox(
                  fit: BoxFit.cover,
                  child: SizedBox(
                    width: _controller!.value.previewSize!.height,
                    height: _controller!.value.previewSize!.width,
                    child: CameraPreview(_controller!),
                  ),
                ),
                CustomPaint(
                  painter: PapayaBboxLivePainter(
                    _boxes,
                    modelInputSize: inputSize,
                    cameraLens: _controller!.description.lensDirection,
                  ),
                ),
              ],
            ),
    );
  }
}

class PapayaBboxLivePainter extends CustomPainter {
  final List<PapayaBboxLive> boxes;
  final int modelInputSize;
  final CameraLensDirection cameraLens;

  PapayaBboxLivePainter(
    this.boxes, {
    this.modelInputSize = 640,
    this.cameraLens = CameraLensDirection.back,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.red
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;

    if (boxes.isEmpty) return;

    for (final box in boxes) {
      // Scale boxes from model input size to actual screen size
      double scaleX = size.width / modelInputSize;
      double scaleY = size.height / modelInputSize;

      double left = box.rect.left * scaleX;
      double top = box.rect.top * scaleY;
      double right = box.rect.right * scaleX;
      double bottom = box.rect.bottom * scaleY;

      // Mirror horizontally if front camera
      if (cameraLens == CameraLensDirection.front) {
        final tempLeft = size.width - right;
        final tempRight = size.width - left;
        left = tempLeft;
        right = tempRight;
      }

      final rect = Rect.fromLTRB(left, top, right, bottom);
      canvas.drawRect(rect, paint);

      // --- Text drawing with white background ---
      final textPainter = TextPainter(
        text: TextSpan(
          text: box.label,
          style: const TextStyle(color: Colors.red, fontSize: 14),
        ),
        textDirection: TextDirection.ltr,
      );
      textPainter.layout();

      // Position text just above the box
      final bgRect = Rect.fromLTWH(
        left,
        top - textPainter.height - 2, // place above
        textPainter.width + 4,
        textPainter.height + 2,
      );

      // Draw white background
      final bgPaint = Paint()..color = Colors.white;
      canvas.drawRect(bgRect, bgPaint);

      // Draw the label text on top
      textPainter.paint(canvas, Offset(bgRect.left + 2, bgRect.top + 1));
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
