import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:image/image.dart' as img;
import 'package:ripengo/users/fruits/papaya_bbox_live.dart';
import 'package:ripengo/users/fruits/papaya_stage_description.dart';
import 'package:tflite_flutter/tflite_flutter.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';

class DetectionBox {
  final Rect rect;
  final String type;
  final double typeConf;
  final String stage;
  final double stageConf;
  final String quality;
  final double qualityConf;
  final String description;
  final Color? stageColor;

  DetectionBox({
    required this.rect,
    required this.type,
    required this.typeConf,
    required this.stage,
    required this.stageConf,
    required this.quality,
    required this.qualityConf,
    required this.description,
    required this.stageColor,
  });
}

class PapayaPage extends StatefulWidget {
  final String treeId;
  final String batchId;
  final String treeName;
  final String farmId;

  const PapayaPage({
    super.key,
    required this.treeId,
    required this.batchId,
    required this.treeName,
    required this.farmId,
  });

  @override
  State<PapayaPage> createState() => _PapayaPageState();
}

class _PapayaPageState extends State<PapayaPage> {
  Interpreter? _yoloInterpreter;
  Interpreter? _typeInterpreter;
  Interpreter? _stageInterpreter;
  Interpreter? _qualityInterpreter;
  bool _isProcessing = false;
  XFile? _capturedImage;

  List<DetectionBox> _detectedBoxes = [];

  final int inputSize = 640;
  final List<String> typeLabels = ["Other", "Red Lady", "Sinta"];
  final List<String> stageLabels = [
    "Harvest",
    "Post-Harvest",
    "Pre-Harvest",
    "Ready to Eat",
  ];
  final List<String> qualityLabels = ["Rotten", "Fresh"];

  Future<void> _loadModelsIfNeeded() async {
    if (_yoloInterpreter != null &&
        _typeInterpreter != null &&
        _stageInterpreter != null &&
        _qualityInterpreter != null)
      return;

    setState(() => _isProcessing = true);
    try {
      _yoloInterpreter = await Interpreter.fromAsset(
        'assets/papaya_box.tflite',
      );
      _typeInterpreter = await Interpreter.fromAsset(
        'assets/papaya_type_new.tflite',
      );
      _stageInterpreter = await Interpreter.fromAsset(
        'assets/papaya_model_1.tflite',
      );
      _qualityInterpreter = await Interpreter.fromAsset(
        'assets/papaya_quality.tflite',
      );
    } catch (e) {
      debugPrint("❌ Failed to load models: $e");
    }
    setState(() => _isProcessing = false);
  }

  Future<void> _pickImage(ImageSource source) async {
    setState(() {
      _isProcessing = true;
      _detectedBoxes = [];
    });

    try {
      final picked = await ImagePicker().pickImage(source: source);
      if (picked == null) {
        setState(() => _isProcessing = false);
        return;
      }
      _capturedImage = picked;

      await _loadModelsIfNeeded();
      if (_yoloInterpreter == null ||
          _typeInterpreter == null ||
          _stageInterpreter == null ||
          _qualityInterpreter == null) {
        setState(() => _isProcessing = false);
        return;
      }

      final rawImage = img.decodeImage(await _capturedImage!.readAsBytes());
      if (rawImage == null) {
        setState(() => _isProcessing = false);
        return;
      }

      // Run YOLO → get boxes
      final boxes = await _runInferenceOnImage(rawImage);

      // Run type + stage + quality per box
      final List<DetectionBox> results = [];
      for (var b in boxes) {
        final cropped = img.copyCrop(
          rawImage,
          x: b.left.toInt().clamp(0, rawImage.width - 1),
          y: b.top.toInt().clamp(0, rawImage.height - 1),
          width: b.width.toInt().clamp(1, rawImage.width),
          height: b.height.toInt().clamp(1, rawImage.height),
        );

        final typeRes = await _runSingleModel(
          cropped,
          _typeInterpreter!,
          typeLabels,
          128,
        );
        final stageRes = await _runSingleModel(
          cropped,
          _stageInterpreter!,
          stageLabels,
          128,
        );
        final qualityRes = await _runSingleModel(
          cropped,
          _qualityInterpreter!,
          qualityLabels,
          128,
        );

        results.add(
          DetectionBox(
            rect: b,
            type: typeRes["label"],
            typeConf: typeRes["confidence"],
            stage: stageRes["label"],
            stageConf: stageRes["confidence"],
            quality: qualityRes["label"],
            qualityConf: qualityRes["confidence"],
            description: PapayaStageDescription.getStageDescription(
              stageRes["label"],
            ),
            stageColor: PapayaStageDescription.getStageColor(stageRes["label"]),
          ),
        );
      }

      setState(() {
        _detectedBoxes = results;
        _isProcessing = false;
      });
    } catch (e) {
      debugPrint("❌ Error during prediction: $e");
      setState(() => _isProcessing = false);
    }
  }

  Future<List<Rect>> _runInferenceOnImage(img.Image image) async {
    final resized = img.copyResize(image, width: inputSize, height: inputSize);

    final input = List.generate(inputSize, (y) {
      return List.generate(inputSize, (x) {
        final pixel = resized.getPixel(x, y);
        return [pixel.r / 255.0, pixel.g / 255.0, pixel.b / 255.0];
      });
    });
    final inputTensor = [input];

    final outputShape = _yoloInterpreter!.getOutputTensor(0).shape;
    var output = List.generate(
      outputShape[0],
      (_) => List.generate(
        outputShape[1],
        (_) => List.filled(outputShape[2], 0.0),
      ),
    );

    _yoloInterpreter!.run(inputTensor, output);

    return _parseDetectionsYOLO(output, inputSize);
  }

  Future<Map<String, dynamic>> _runSingleModel(
    img.Image image,
    Interpreter interpreter,
    List<String> labels,
    int modelInputSize,
  ) async {
    final resized = img.copyResize(
      image,
      width: modelInputSize,
      height: modelInputSize,
    );

    final input = List.generate(modelInputSize, (y) {
      return List.generate(modelInputSize, (x) {
        final pixel = resized.getPixel(x, y);
        return [pixel.r / 255.0, pixel.g / 255.0, pixel.b / 255.0];
      });
    });
    final inputTensor = [input];

    final output = List.generate(
      1,
      (_) => List<double>.filled(labels.length, 0.0),
    );
    interpreter.run(inputTensor, output);

    final List<double> scores = List<double>.from(output[0]);
    final double topScore = scores.reduce((a, b) => a > b ? a : b);
    final int predIndex = scores.indexOf(topScore);

    return {"label": labels[predIndex], "confidence": topScore};
  }

  List<Rect> _parseDetectionsYOLO(List output, int inputSize) {
    final out = output[0];
    final numChannel = out.length;
    final numElements = out[0].length;
    const threshold = 0.1;

    List<Rect> boxes = [];

    for (int c = 0; c < numElements; c++) {
      final cx = out[0][c];
      final cy = out[1][c];
      final w = out[2][c];
      final h = out[3][c];

      for (int j = 5; j < numChannel; j++) {
        final conf = out[j][c];
        if (conf > threshold) {
          final x1 = cx - (w / 2.0);
          final y1 = cy - (h / 2.0);
          final x2 = cx + (w / 2.0);
          final y2 = cy + (h / 2.0);

          if (x1 < 0 || x2 > 1 || y1 < 0 || y2 > 1) continue;

          boxes.add(
            Rect.fromLTWH(
              x1 * inputSize,
              y1 * inputSize,
              (x2 - x1) * inputSize,
              (y2 - y1) * inputSize,
            ),
          );
        }
      }
    }

    return _nonMaxSuppression(boxes, 0.5);
  }

  List<Rect> _nonMaxSuppression(List<Rect> boxes, double iouThreshold) {
    final selected = <Rect>[];
    final sorted = boxes.toList();

    while (sorted.isNotEmpty) {
      final best = sorted.removeAt(0);
      selected.add(best);
      sorted.removeWhere((b) => _iou(best, b) > iouThreshold);
    }
    return selected;
  }

  double _iou(Rect a, Rect b) {
    final inter = a.intersect(b).width * a.intersect(b).height;
    if (inter <= 0) return 0.0;
    final union = a.width * a.height + b.width * b.height - inter;
    return inter / union;
  }

  Future<void> uploadPapayaResult(
    File imageFile, {
    required String treeId,
    required String batchId,
    required String treeName,
    required String farmId,
    required String typeLabel,
    required String stageLabel,
    required String qualityLabel,
    required int percentage,
  }) async {
    var uri = Uri.parse("https://harvesttogo.is-great.org.168.0.101/back/add/save_result.php");
    var request = http.MultipartRequest("POST", uri);

    request.files.add(
      await http.MultipartFile.fromPath(
        'image',
        imageFile.path,
        filename: 'papaya_${DateTime.now().millisecondsSinceEpoch}.jpg',
      ),
    );

    request.fields.addAll({
      'tree_id': treeId,
      'batch_id': batchId,
      'tree_name': treeName,
      'farm_id': farmId,
      'type_label': typeLabel,
      'fruits_num': '1',
      'percentage': percentage.toString(),
      'shot_num': '1',
      'fruit_name': 'Papaya',
      'fruit_category': typeLabel,
      'description': stageLabel,
      'ripeness_label': stageLabel,
      'quality_label': qualityLabel,
    });

    try {
      var streamedResponse = await request.send();
      var response = await http.Response.fromStream(streamedResponse);

      if (response.statusCode == 200 &&
          jsonDecode(response.body)['success'] == true) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Results saved successfully!'),
            backgroundColor: Colors.green,
          ),
        );
      } else {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Failed to save results'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Upload failed: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  void dispose() {
    _yoloInterpreter?.close();
    _typeInterpreter?.close();
    _stageInterpreter?.close();
    _qualityInterpreter?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Papaya"),
        actions: [
          if (_capturedImage != null)
            IconButton(
              icon: const Icon(Icons.clear),
              onPressed:
                  () => setState(() {
                    _capturedImage = null;
                    _detectedBoxes = [];
                  }),
            ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            if (_capturedImage != null)
              Stack(
                children: [
                  Image.file(File(_capturedImage!.path)),
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _BoundingBoxPainter(_detectedBoxes),
                    ),
                  ),
                ],
              )
            else
              Container(
                height: 200,
                color: Colors.grey[200],
                child: const Center(child: Text("No image selected")),
              ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                ElevatedButton.icon(
                  onPressed:
                      _isProcessing
                          ? null
                          : () => _pickImage(ImageSource.gallery),
                  icon: const Icon(Icons.photo),
                  label: const Text('Gallery'),
                ),
                ElevatedButton.icon(
                  onPressed:
                      _isProcessing
                          ? null
                          : () => _pickImage(ImageSource.camera),
                  icon: const Icon(Icons.camera_alt),
                  label: const Text('Camera'),
                ),
                ElevatedButton.icon(
                  onPressed:
                      _isProcessing
                          ? null
                          : () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder:
                                    (context) =>
                                        const PapayaBboxLiveCameraPage(),
                              ),
                            );
                          },
                  icon: const Icon(Icons.videocam),
                  label: const Text('Live'),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _buildResultSection(),
          ],
        ),
      ),
    );
  }

  Widget _buildResultSection() {
    if (_detectedBoxes.isEmpty) {
      return const Text("No detections yet", style: TextStyle(fontSize: 16));
    }

    return Column(
      children: [
        Card(
          margin: const EdgeInsets.symmetric(vertical: 8),
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children:
                  _detectedBoxes.map((b) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            "${b.type} (${(b.typeConf * 100).toStringAsFixed(1)}%)\n"
                            "${b.stage} (${(b.stageConf * 100).toStringAsFixed(1)}%)\n"
                            "${b.quality} (${(b.qualityConf * 100).toStringAsFixed(1)}%)",
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: b.stageColor ?? Colors.black,
                            ),
                          ),
                          if (b.description.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 4.0),
                              child: Text(
                                b.description,
                                style: const TextStyle(
                                  fontSize: 15,
                                  color: Colors.black54,
                                ),
                              ),
                            ),
                        ],
                      ),
                    );
                  }).toList(),
            ),
          ),
        ),
        const SizedBox(height: 16),
        ElevatedButton.icon(
          icon: const Icon(Icons.save),
          label: const Text("Save Results"),
          style: ElevatedButton.styleFrom(
            minimumSize: const Size.fromHeight(50),
          ),
          onPressed: () async {
            if (_capturedImage == null) return;
            for (var b in _detectedBoxes) {
              await uploadPapayaResult(
                File(_capturedImage!.path),
                treeId: widget.treeId,
                batchId: widget.batchId,
                treeName: widget.treeName,
                farmId: widget.farmId,
                typeLabel: b.type,
                stageLabel: b.stage,
                qualityLabel: b.quality,
                percentage: (b.stageConf * 100).round(),
              );
            }
          },
        ),
      ],
    );
  }
}

class _BoundingBoxPainter extends CustomPainter {
  final List<DetectionBox> boxes;

  _BoundingBoxPainter(this.boxes);

  @override
  void paint(Canvas canvas, Size size) {
    final boxPaint =
        Paint()
          ..strokeWidth = 2
          ..style = PaintingStyle.stroke;

    for (final box in boxes) {
      final rect = Rect.fromLTRB(
        box.rect.left * size.width / 640,
        box.rect.top * size.height / 640,
        box.rect.right * size.width / 640,
        box.rect.bottom * size.height / 640,
      );

      boxPaint.color = box.stageColor ?? Colors.red;
      canvas.drawRect(rect, boxPaint);

      final textPainter = TextPainter(
        text: TextSpan(
          text:
              "${box.type} (${(box.typeConf * 100).toStringAsFixed(1)}%)\n${box.stage} (${(box.stageConf * 100).toStringAsFixed(1)}%)\n${box.quality} (${(box.qualityConf * 100).toStringAsFixed(1)}%)",
          style: TextStyle(color: box.stageColor ?? Colors.red, fontSize: 14),
        ),
        textDirection: TextDirection.ltr,
      );
      textPainter.layout();

      final bgRect = Rect.fromLTWH(
        rect.left,
        rect.top - textPainter.height - 2,
        textPainter.width + 4,
        textPainter.height + 2,
      );

      final bgPaint = Paint()..color = Colors.white;
      canvas.drawRect(bgRect, bgPaint);
      textPainter.paint(canvas, Offset(bgRect.left + 2, bgRect.top + 1));
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
