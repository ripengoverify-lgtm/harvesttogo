// Replace your existing file with this full code (only inference/parse sections changed).
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'package:image/image.dart' as img;
import 'package:tflite_flutter/tflite_flutter.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:flutter/foundation.dart';

class BoundingBox {
  final Rect rect;
  final double score;
  final String label;

  BoundingBox({required this.rect, required this.score, required this.label});
}

class BoundingBoxsCameraPages extends StatefulWidget {
  const BoundingBoxsCameraPages({Key? key}) : super(key: key);

  @override
  State<BoundingBoxsCameraPages> createState() => _BoundingBoxsCameraPagesState();
}

class _BoundingBoxsCameraPagesState extends State<BoundingBoxsCameraPages> {
  CameraController? _controller;
  Interpreter? _interpreter;
  bool _isCameraInitialized = false;
  bool _isModelLoaded = false;
  List<BoundingBox> _boxes = [];
  int _srcWidth = 0;
  int _srcHeight = 0;

  final int inputSize = 640;
  final String modelAsset = 'assets/live_banana.tflite';
  final String labelAsset = 'assets/live_banana_labels.txt';
  List<String> labels = [];

  bool _isBusy = false;
  int _lastRun = 0;
  final int inferenceIntervalMs = 200; // process ~5 FPS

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
      labels = ["banana"];
      debugPrint('⚠️ Failed to load labels: $e');
    }
    await _loadModel();
  }

  Future<void> _initCamera() async {
    final cameras = await availableCameras();
    if (cameras.isNotEmpty) {
      _controller = CameraController(
        cameras[0],
        ResolutionPreset.medium,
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
      final modelFile =
          File('${directory.path}/${modelAsset.split('/').last}');
      await modelFile.writeAsBytes(
        byteData.buffer.asUint8List(byteData.offsetInBytes, byteData.lengthInBytes),
        flush: true,
      );

      // Load interpreter
      _interpreter = Interpreter.fromFile(modelFile);
      debugPrint('✅ Model loaded');
      setState(() => _isModelLoaded = true);
    } catch (e) {
      _isModelLoaded = false;
      debugPrint('❌ Failed to load model: $e');
    }
  }

  void _processCameraImage(CameraImage image) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    if (_isBusy || now - _lastRun < inferenceIntervalMs) return;
    _isBusy = true;
    _lastRun = now;

    if (!_isModelLoaded || _interpreter == null) {
      _isBusy = false;
      return;
    }

    try {
      _srcWidth = image.width;
      _srcHeight = image.height;
      final results = await compute(_runInference, {
        "image": image,
        "inputSize": inputSize,
        "labels": labels,
        "interpreterAddress": _interpreter!.address,
        "srcW": image.width,
        "srcH": image.height,
      });

      if (mounted) {
        setState(() => _boxes = results);
      }
    } catch (e) {
      debugPrint('⚠️ Inference error: $e');
    }

    _isBusy = false;
  }

  /// This static function runs on an isolate. It MUST use only JSON-serializable args.
  static List<BoundingBox> _runInference(Map<String, dynamic> args) {
    final CameraImage image = args["image"];
    final int inputSize = args["inputSize"];
    final List<String> labels = List<String>.from(args["labels"]);
    final int interpreterAddress = args["interpreterAddress"];
    final int srcW = args["srcW"];
    final int srcH = args["srcH"];

    // Reuse interpreter by address (tflite_flutter supports creating interpreter from address).
    final interpreter = Interpreter.fromAddress(interpreterAddress);

    // Convert YUV -> RGB and letterbox to inputSize while preserving aspect ratio
    final rgbImage = _convertYUV420toImage(image);
    final double scale = math.min(inputSize / srcW, inputSize / srcH);
    final int newW = (srcW * scale).round();
    final int newH = (srcH * scale).round();
    final int padX = ((inputSize - newW) / 2).floor();
    final int padY = ((inputSize - newH) / 2).floor();
    final img.Image resizedKeepAspect = img.copyResize(rgbImage, width: newW, height: newH);
    final img.Image canvasImg = img.Image(width: inputSize, height: inputSize);
    // Paste resizedKeepAspect into canvasImg at (padX, padY) manually for compatibility
    for (int yy = 0; yy < newH; yy++) {
      final int dy = padY + yy;
      if (dy < 0 || dy >= inputSize) continue;
      for (int xx = 0; xx < newW; xx++) {
        final int dx = padX + xx;
        if (dx < 0 || dx >= inputSize) continue;
        final pixel = resizedKeepAspect.getPixel(xx, yy);
        canvasImg.setPixel(dx, dy, pixel);
      }
    }

    // Prepare input tensor [1, H, W, 3] normalized 0..1
    final input = List.generate(
      inputSize,
      (y) => List.generate(
        inputSize,
        (x) {
          final pixel = canvasImg.getPixel(x, y);
          return [pixel.r / 255.0, pixel.g / 255.0, pixel.b / 255.0];
        },
      ),
    );
    final inputTensor = [input]; // shape: [1, H, W, 3]

    // Prepare output buffer according to interpreter output shape
    final outputShape = interpreter.getOutputTensor(0).shape; // expected [1, numChannel, numElements]
    if (outputShape.length != 3) {
      return <BoundingBox>[];
    }
    final batch = outputShape[0];
    final numChannel = outputShape[1];
    final numElements = outputShape[2];

    // Create nested list to match interpreter expected output shape
    final outputNested = List.generate(
      batch,
      (_) => List.generate(
        numChannel,
        (_) => List.filled(numElements, 0.0),
      ),
    );

    // Run inference
    interpreter.run(inputTensor, outputNested);

    // Flatten [1, C, N] into [C*N] row-major by (j,c) -> idx = c + N*j
    final out0 = outputNested[0];
    final outputFlat = List<double>.filled(numChannel * numElements, 0.0);
    for (int j = 0; j < numChannel; j++) {
      final row = out0[j];
      for (int c = 0; c < numElements; c++) {
        outputFlat[c + numElements * j] = (row[c] is num) ? (row[c] as num).toDouble() : 0.0;
      }
    }

    return _parseDetectionsYOLO_flat(
      outputFlat,
      numChannel,
      numElements,
      labels,
      inputSize,
      srcW,
      srcH,
      scale,
      padX.toDouble(),
      padY.toDouble(),
    );
  }

  static List<BoundingBox> _parseDetectionsYOLO_flat(
      List<dynamic> flat,
      int numChannel,
      int numElements,
      List<String> labels,
      int inputSize,
      int srcW,
      int srcH,
      double scale,
      double padX,
      double padY) {
    // Convert dynamic list to double list safely
    final List<double> array = List<double>.generate(flat.length, (i) {
      final v = flat[i];
      if (v is double) return v;
      if (v is int) return v.toDouble();
      if (v is num) return v.toDouble();
      return 0.0;
    });

    const double CONFIDENCE_THRESHOLD = 0.3; // match Kotlin implementation
    final List<BoundingBox> boxes = [];

    for (int c = 0; c < numElements; c++) {
      double maxConf = -1.0;
      int maxIdx = -1;

      // Kotlin scans channels starting at 4 (no explicit objectness multiplication)
      for (int j = 4; j < numChannel; j++) {
        final int idx = c + numElements * j;
        if (idx < 0 || idx >= array.length) continue;
        final double val = array[idx];
        if (val > maxConf) {
          maxConf = val;
          maxIdx = j - 4;
        }
      }

      if (maxConf > CONFIDENCE_THRESHOLD && maxIdx >= 0 && maxIdx < labels.length) {
        // read box coords (Kotlin reads cx, cy, w, h from channels 0..3)
        double cx = array[c + numElements * 0];
        double cy = array[c + numElements * 1];
        double w = array[c + numElements * 2];
        double h = array[c + numElements * 3];

        // Some YOLO models output pixels instead of normalized 0..1. Normalize defensively.
        if (cx > 1.0 || cy > 1.0 || w > 1.0 || h > 1.0) {
          cx /= inputSize;
          cy /= inputSize;
          w /= inputSize;
          h /= inputSize;
        }

        final double x1 = cx - (w / 2.0);
        final double y1 = cy - (h / 2.0);
        final double x2 = cx + (w / 2.0);
        final double y2 = cy + (h / 2.0);

        // Discard invalid normalized boxes (same as your KT)
        if (x1 < 0.0 || x1 > 1.0) continue;
        if (y1 < 0.0 || y1 > 1.0) continue;
        if (x2 < 0.0 || x2 > 1.0) continue;
        if (y2 < 0.0 || y2 > 1.0) continue;

        // Convert normalized model coords -> model pixels
        final double mx1 = x1 * inputSize;
        final double my1 = y1 * inputSize;
        final double mx2 = x2 * inputSize;
        final double my2 = y2 * inputSize;

        // Unpad and scale back to original source pixel coordinates
        double ox1 = (mx1 - padX) / scale;
        double oy1 = (my1 - padY) / scale;
        double ox2 = (mx2 - padX) / scale;
        double oy2 = (my2 - padY) / scale;

        // Clip to source bounds
        ox1 = ox1.clamp(0.0, srcW.toDouble());
        oy1 = oy1.clamp(0.0, srcH.toDouble());
        ox2 = ox2.clamp(0.0, srcW.toDouble());
        oy2 = oy2.clamp(0.0, srcH.toDouble());

        final rect = Rect.fromLTRB(ox1, oy1, ox2, oy2);

        boxes.add(BoundingBox(
          rect: rect,
          score: maxConf.clamp(0.0, 1.0),
          label: labels[maxIdx],
        ));
      }
    }

    return _nonMaxSuppression(boxes, 0.5); // IOU threshold = 0.5
  }

  static List<BoundingBox> _nonMaxSuppression(
      List<BoundingBox> boxes, double iouThreshold) {
    boxes.sort((a, b) => b.score.compareTo(a.score));
    final selected = <BoundingBox>[];

    while (boxes.isNotEmpty) {
      final best = boxes.removeAt(0);
      selected.add(best);

      boxes.removeWhere((box) => _iou(best.rect, box.rect) > iouThreshold);
    }
    return selected;
  }

  static double _iou(Rect a, Rect b) {
    final interRect = a.intersect(b);
    final inter = interRect.width * interRect.height;
    if (inter <= 0) return 0.0;
    final union = a.width * a.height + b.width * b.height - inter;
    return inter / union;
  }

  static img.Image _convertYUV420toImage(CameraImage image) {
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
        // Standard BT.601 conversion
        final double rD = Y + 1.402 * (V - 128);
        final double gD = Y - 0.344136 * (U - 128) - 0.714136 * (V - 128);
        final double bD = Y + 1.772 * (U - 128);
        final int R = math.max(0, math.min(255, rD.round()));
        final int G = math.max(0, math.min(255, gD.round()));
        final int B = math.max(0, math.min(255, bD.round()));
        imgRGB.setPixelRgba(x, y, R, G, B, 255);
      }
    }
    return imgRGB;
  }

  @override
  void dispose() {
    _controller?.dispose();
    _interpreter?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Bounding Box Camera')),
      body: !_isCameraInitialized || !_isModelLoaded || _controller == null
          ? const Center(child: CircularProgressIndicator())
          : Stack(
              fit: StackFit.expand,
              children: [
                CameraPreview(_controller!),
                CustomPaint(
                  painter: BoundingBoxPainter(_boxes, _srcWidth, _srcHeight),
                  child: Container(),
                ),
              ],
            ),
    );
  }
}

class BoundingBoxPainter extends CustomPainter {
  final List<BoundingBox> boxes;
  final int srcWidth;
  final int srcHeight;
  BoundingBoxPainter(this.boxes, this.srcWidth, this.srcHeight);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.red
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;

    // Map from source image (srcWidth x srcHeight) to canvas (size) using BoxFit.cover
    if (srcWidth <= 0 || srcHeight <= 0) return;
    final double scale = math.max(size.width / srcWidth, size.height / srcHeight);
    final double displayW = srcWidth * scale;
    final double displayH = srcHeight * scale;
    final double dx = (size.width - displayW) / 2.0;
    final double dy = (size.height - displayH) / 2.0;

    for (final box in boxes) {
      Rect rect = Rect.fromLTRB(
        dx + box.rect.left * scale,
        dy + box.rect.top * scale,
        dx + box.rect.right * scale,
        dy + box.rect.bottom * scale,
      );

      // Constrain to canvas
      rect = rect.intersect(Offset.zero & size);
      if (rect.width < 1 || rect.height < 1) continue;

      canvas.drawRect(rect, paint);

      final labelText = "${box.label} ${(box.score * 100).toStringAsFixed(1)}%";
      final textPainter = TextPainter(
        text: TextSpan(
          text: labelText,
          style: const TextStyle(color: Colors.white, fontSize: 12),
        ),
        textDirection: TextDirection.ltr,
      );
      textPainter.layout();
      final double pad = 4;
      final labelRect = Rect.fromLTWH(
        rect.left,
        rect.top,
        textPainter.width + pad * 2,
        textPainter.height + pad * 2,
      ).intersect(Offset.zero & size);

      // Draw label background
      final bgPaint = Paint()
        ..color = Colors.black.withOpacity(0.6)
        ..style = PaintingStyle.fill;
      canvas.drawRect(labelRect, bgPaint);
      textPainter.paint(canvas, Offset(labelRect.left + pad, labelRect.top + pad));
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
