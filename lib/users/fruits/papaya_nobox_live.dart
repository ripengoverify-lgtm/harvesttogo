import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'package:image/image.dart' as img;
import 'package:tflite_flutter/tflite_flutter.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

class PapayaLiveFeedPage extends StatefulWidget {
  const PapayaLiveFeedPage({Key? key}) : super(key: key);

  @override
  State<PapayaLiveFeedPage> createState() => _PapayaLiveFeedPageState();
}

class _PapayaLiveFeedPageState extends State<PapayaLiveFeedPage> {
  bool _flashOn = false;
  CameraController? _controller;
  Interpreter? _fourClassInterpreter;
  Interpreter? _fourClassBackupInterpreter;
  Interpreter? _typeInterpreter;
  Interpreter? _stageInterpreter;
  String _prediction = "Processing...";
  bool _ready = false;

  final int inferenceIntervalMs = 1000;
  int _lastRun = 0;

  // Unified input size for all models
  final int inputSize = 128;
  
  // Labels for each model
  final List<String> labelsFourClass = ["Not Papaya", "Papaya"];
  // final List<String> labelsFourClass = ["Harvest", "Not Papaya", "Papaya", "Ready to Eat"];
  final List<String> labelsType = ["Red Lady", "Sinta"];
  final List<String> labelsStage = ["Harvest", "Post-Harvest", "Ready to Eat"];

  @override
  void initState() {
    super.initState();
    _initCamera().then((_) async {
      await _loadModels();
      if (mounted) {
        setState(() => _ready = true);
      }
    });
  }

  Future<void> _initCamera() async {
    final cameras = await availableCameras();
    if (cameras.isEmpty) {
      setState(() => _prediction = "No cameras available");
      return;
    }

    _controller = CameraController(
      cameras[0],
      ResolutionPreset.medium,
      imageFormatGroup: ImageFormatGroup.yuv420,
    );

    await _controller!.initialize();
    await _controller!.setFlashMode(FlashMode.off);

    // Start stream and throttle based on time
    _controller!.startImageStream((CameraImage image) async {
      final now = DateTime.now().millisecondsSinceEpoch;
      if (now - _lastRun < inferenceIntervalMs) return;
      _lastRun = now;

      if (_fourClassInterpreter == null || _typeInterpreter == null || _stageInterpreter == null) return;

      try {
        await _runPipeline(image);
      } catch (e) {
        setState(() {
          _prediction = "❌ Error: $e";
        });
      }
    });

    if (mounted) setState(() {});
  }

  Future<Interpreter> _loadModel(String assetPath) async {
    final byteData = await rootBundle.load(assetPath);
    final directory = await getApplicationDocumentsDirectory();
    final modelFile = File('${directory.path}/${assetPath.split('/').last}');
    await modelFile.writeAsBytes(
      byteData.buffer.asUint8List(byteData.offsetInBytes, byteData.lengthInBytes),
      flush: true,
    );
    return Interpreter.fromFile(modelFile);
  }

  Future<void> _loadModels() async {
    try {
      _fourClassInterpreter = await _loadModel("assets/papaya_identify.tflite");
      _fourClassBackupInterpreter = await _loadModel("assets/papaya_model_4class.tflite");
      _typeInterpreter = await _loadModel("assets/papaya_type_new.tflite");
      _stageInterpreter = await _loadModel("assets/papaya_model_1.tflite");
    } catch (e) {
      setState(() {
        _prediction = "❌ Failed to load models: $e";
      });
    }
  }

  /// Ensure int in [0,255]
  int clampTo8bit(num val) => math.max(0, math.min(255, val.toInt()));

  /// Convert CameraImage (YUV420) to img.Image (RGB)
  img.Image _convertYUV420toImage(CameraImage image) {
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

        // YUV to RGB conversion (BT.601-ish)
        final double rD = Y + 1.370705 * (V - 128);
        final double gD = Y - 0.337633 * (U - 128) - 0.698001 * (V - 128);
        final double bD = Y + 1.732446 * (U - 128);

        final int R = clampTo8bit(rD.round());
        final int G = clampTo8bit(gD.round());
        final int B = clampTo8bit(bD.round());

        imgRGB.setPixelRgba(x, y, R, G, B, 255);
      }
    }

    return imgRGB;
  }

  /// Full inference pipeline for a single frame
  Future<void> _runPipeline(CameraImage image) async {
    if (_fourClassInterpreter == null || _fourClassBackupInterpreter == null || 
        _typeInterpreter == null || _stageInterpreter == null) return;

    final img.Image rgbImage = _convertYUV420toImage(image);

    // Step 1a: First four-class model
    final resultFourClass = await _runModel(
      rgbImage,
      _fourClassInterpreter!,
      inputSize,
      labelsFourClass,
    );

    // Step 1b: Backup four-class model
    final resultFourClassBackup = await _runModel(
      rgbImage,
      _fourClassBackupInterpreter!,
      inputSize,
      ["Harvest", "Not Papaya", "Post-Harvest", "Ready to Eat"],
    );

    final label1b = resultFourClassBackup["label"] as String;

    // If BOTH models say "Not Papaya", return early
    if (resultFourClass["label"] == "Not Papaya" && label1b == "Not Papaya") {
      setState(() {
        _prediction = "Not Papaya";
      });
      return;
    }

    // Step 2: Papaya type
    String typeLabel;
    if (label1b == "Harvest" || label1b == "Post-Harvest" || label1b == "Ready to Eat") {
      // Force Red Lady when backup model says these classes
      typeLabel = "Red Lady";
    } else {
      // Run the type model normally
      final resultType = await _runModel(
        rgbImage,
        _typeInterpreter!,
        inputSize,
        labelsType,
      );
      typeLabel = resultType["label"] as String;
    }

    // Step 3: Papaya stage
    final resultStage = await _runModel(
      rgbImage,
      _stageInterpreter!,
      inputSize,
      labelsStage,
    );

    setState(() {
      final stageLabel = resultStage["label"] as String;
      _prediction = "$typeLabel\n$stageLabel";
    });
  }

  /// Run a TFLite interpreter on an img.Image and return typed result
  Future<Map<String, dynamic>> _runModel(
    img.Image inputImage,
    Interpreter interpreter,
    int inputSize,
    List<String> labels,
  ) async {
    final resized = img.copyResize(inputImage, width: inputSize, height: inputSize);

    // Build input tensor as shape [1,inputSize,inputSize,3]
    final input = List.generate(inputSize, (y) {
      return List.generate(inputSize, (x) {
        final pixel = resized.getPixel(x, y);
        final r = pixel.r / 255.0;
        final g = pixel.g / 255.0;
        final b = pixel.b / 255.0;
        return [r, g, b];
      });
    });
    final inputTensor = [input];

    // IMPORTANT: make output explicitly typed so reduce's function signature matches
    final List<List<double>> output = List.generate(1, (_) => List<double>.filled(labels.length, 0.0));

    interpreter.run(inputTensor, output);

    // typed scores so reduce uses (double,double)=>double
    final List<double> scores = List<double>.from(output[0]);
    final double topScore = scores.reduce((double a, double b) => a > b ? a : b);
    final int predIndex = scores.indexOf(topScore);

    return {
      "label": labels[predIndex],
      "confidence": scores[predIndex],
    };
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready || _controller == null || !_controller!.value.isInitialized) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text("Papaya Classifier"),
        actions: [
          IconButton(
            icon: Icon(_flashOn ? Icons.flash_on : Icons.flash_off),
            onPressed: () async {
              if (_controller != null) {
                _flashOn = !_flashOn;
                await _controller!.setFlashMode(_flashOn ? FlashMode.torch : FlashMode.off);
                setState(() {});
              }
            },
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(child: CameraPreview(_controller!)),
          const SizedBox(height: 10),
          Text(
            _prediction,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _controller?.dispose();
    _fourClassInterpreter?.close();
    _fourClassBackupInterpreter?.close();
    _typeInterpreter?.close();
    _stageInterpreter?.close();
    super.dispose();
  }
}
