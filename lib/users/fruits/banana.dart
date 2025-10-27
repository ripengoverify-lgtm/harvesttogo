import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:image/image.dart' as img;
import 'banana_live_feed_page.dart';
import 'package:tflite_flutter/tflite_flutter.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'banana_stage_description.dart';
import '../../header_section.dart';

class BananaPage extends StatefulWidget {
  final String treeId;
  final String batchId;
  final String treeName;
  final String farmId;

  const BananaPage({
    super.key,
    required this.treeId,
    required this.batchId,
    required this.treeName,
    required this.farmId,
  });

  @override
  State<BananaPage> createState() => _BananaPageState();
}

class _BananaPageState extends State<BananaPage> {
  Interpreter? _qualityInterpreter;

  Future<void> uploadBananaResult(
    File imageFile, {
    required String treeId,
    required String batchId,
    required String treeName,
    required String farmId,
    required String typeLabel,
    required String stageLabel,
    required int percentage,
    required String description,
    required String qualityLabel,
  }) async {
    var uri = Uri.parse("https://harvesttogo.is-great.org/back/add/save_result.php");
    var request = http.MultipartRequest("POST", uri);

    // Add image file
    request.files.add(
      await http.MultipartFile.fromPath(
        'image',
        imageFile.path,
        filename: 'banana_${DateTime.now().millisecondsSinceEpoch}.jpg',
      ),
    );

    // Add other fields (match banana backend)
    request.fields.addAll({
      'tree_id': treeId,
      'batch_id': batchId,
      'tree_name': treeName,
      'farm_id': farmId,
      'type_label': typeLabel,
      'fruits_num': '1',
      'percentage': percentage.toString(),
      'shot_num': '1',
      'fruit_name': 'Banana',
      'fruit_category': typeLabel,
      'description': description,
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
        // Navigate back to TreeImagePage after successful save
        // Pass true to indicate successful save
        Navigator.of(context).pop(true);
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

  Interpreter? _typeInterpreter;
  Interpreter? _stageInterpreter;
  bool _isProcessing = false;
  XFile? _capturedImage;
  String _result = "";
  String _description = "";
  Color? _stageColor;

  Future<void> _loadModelsIfNeeded() async {
    if (_typeInterpreter != null &&
        _stageInterpreter != null &&
        _qualityInterpreter != null)
      return;
    setState(() => _isProcessing = true);
    try {
      _typeInterpreter = await Interpreter.fromAsset(
        'assets/banana_typev2.tflite',
      );
      _stageInterpreter = await Interpreter.fromAsset(
        'assets/banana_lavel1.tflite',
      );
      _qualityInterpreter = await Interpreter.fromAsset(
        'assets/banana_quality.tflite',
      );
    } catch (e) {
      debugPrint('Model load error: $e');
      setState(() {
        _result = "❌ Failed to load models: $e";
        _isProcessing = false;
      });
    }
  }

  Future<void> _pickImage(ImageSource source) async {
    setState(() {
      _isProcessing = true;
      _result = "Processing...";
    });
    try {
      final picked = await ImagePicker().pickImage(source: source);
      if (picked == null) {
        setState(() => _isProcessing = false);
        return;
      }
      _capturedImage = picked;
      await _loadModelsIfNeeded();
      if (_typeInterpreter == null ||
          _stageInterpreter == null ||
          _qualityInterpreter == null) {
        setState(() => _isProcessing = false);
        return;
      }

      final rawImage = img.decodeImage(await _capturedImage!.readAsBytes());
      if (rawImage == null) {
        setState(() {
          _result = "❌ Failed to decode image";
          _isProcessing = false;
        });
        return;
      }

      final resized = img.copyResize(rawImage, width: 128, height: 128);
      final inputTensor = List.generate(
        1,
        (_) => List.generate(
          128,
          (y) => List.generate(128, (x) {
            final pixel = resized.getPixel(x, y);
            return [pixel.r / 255.0, pixel.g / 255.0, pixel.b / 255.0];
          }),
        ),
      );

      // Debug: print input tensor shape
      debugPrint(
        'Input tensor shape: '
        '${inputTensor.length} x '
        '${inputTensor[0].length} x '
        '${inputTensor[0][0].length} x '
        '${inputTensor[0][0][0].length}',
      );

      // STEP 1: Run banana_lavel1.tflite (stage detection)
      var stageOutput = List.filled(4, 0.0).reshape([1, 4]);
      try {
        _stageInterpreter!.run(inputTensor, stageOutput);
      } catch (e) {
        debugPrint('TFLite stageInterpreter run error: $e');
        setState(() {
          _result = "❌ Error: $e";
          _description = "";
          _stageColor = null;
          _isProcessing = false;
        });
        return;
      }
      final stageValues = List<double>.from(stageOutput[0]);
      int stageIndex = stageValues.indexOf(
        stageValues.reduce((a, b) => a > b ? a : b),
      );
      String stageLabel =
          ["Pre-Harvest", "Harvest", "Post-Harvest", "Ready to Eat"][stageIndex];

      // STEP 2: Run banana_typev2.tflite (type detection)
      var typeOutput = List.filled(3, 0.0).reshape([1, 3]);
      try {
        _typeInterpreter!.run(inputTensor, typeOutput);
      } catch (e) {
        debugPrint('TFLite typeInterpreter run error: $e');
        setState(() {
          _result = "❌ Error: $e";
          _isProcessing = false;
        });
        return;
      }
      final typeValues = List<double>.from(typeOutput[0]);
      int typeIndex = typeValues.indexOf(
        typeValues.reduce((a, b) => a > b ? a : b),
      );
      String typeLabel = ["Not Banana", "Saba", "Senorita"][typeIndex];

      // STEP 3: Run banana_quality.tflite (quality detection)
      String qualityLabel = "";
      var qualityOutput = List.filled(2, 0.0).reshape([1, 2]);
      try {
        _qualityInterpreter!.run(inputTensor, qualityOutput);
      } catch (e) {
        debugPrint('TFLite qualityInterpreter run error: $e');
        qualityLabel = "Unknown";
      }
      final qualityValues = List<double>.from(qualityOutput[0]);
      int qualityIndex = qualityValues.indexOf(
        qualityValues.reduce((a, b) => a > b ? a : b),
      );
      qualityLabel = ["Good", "Bad"][qualityIndex];

      // Build result based on stage and type
      String resultText;
      String description = "";
      Color? stageColor;

      if (typeLabel == "Not Banana") {
        resultText = "Not Banana";
      } else if (stageLabel == "Pre-Harvest" || stageLabel == "Harvest") {
        // For Pre-Harvest/Harvest: Don't show type, just level and quality
        resultText = "Level: $stageLabel\nQuality: $qualityLabel";
        description = BananaStageDescription.getStageDescription(stageLabel);
        stageColor = BananaStageDescription.getStageColor(stageLabel);
      } else {
        // For Post-Harvest/Ready to Eat: Show type, level, and quality
        resultText = "Type: $typeLabel\nLevel: $stageLabel\nQuality: $qualityLabel";
        description = BananaStageDescription.getStageDescription(stageLabel);
        stageColor = BananaStageDescription.getStageColor(stageLabel);
      }

      setState(() {
        _result = resultText;
        _description = description;
        _stageColor = stageColor;
        _isProcessing = false;
      });
    } catch (e) {
      debugPrint('Prediction error: $e');
      setState(() {
        _result = "❌ Error during prediction: $e";
        _isProcessing = false;
      });
    }
  }

  void _openLiveCamera() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => BoundingBoxsCameraPages()),
    );
  }

  @override
  void dispose() {
    _typeInterpreter?.close();
    _stageInterpreter?.close();
    _qualityInterpreter?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFFFBE6),
      body: Column(
        children: [
          // Header Section with back button
          Container(
            padding: EdgeInsets.only(top: MediaQuery.of(context).padding.top),
            decoration: const BoxDecoration(
              color: Color(0xFF347928),
              borderRadius: BorderRadius.only(
                bottomLeft: Radius.circular(20),
                bottomRight: Radius.circular(20),
              ),
            ),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8.0,
                    vertical: 8.0,
                  ),
                  child: Row(
                    children: [
                      IconButton(
                        icon: const Icon(
                          Icons.arrow_back,
                          color: Color(0xFFFCCD2A),
                        ),
                        onPressed: () => Navigator.pop(context),
                      ),
                      const SizedBox(width: 4),
                      Image.asset("assets/logo2.png", height: 35),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Text(
                          "Banana Classifier",
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFFFCCD2A),
                          ),
                        ),
                      ),
                      if (_capturedImage != null)
                        IconButton(
                          icon: const Icon(
                            Icons.clear,
                            color: Color(0xFFFCCD2A),
                          ),
                          onPressed:
                              () => setState(() {
                                _capturedImage = null;
                                _result = "";
                              }),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          // Body Content
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                children: [
                  // Image Preview Container
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.1),
                          spreadRadius: 2,
                          blurRadius: 8,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child:
                          _capturedImage != null
                              ? Image.file(
                                File(_capturedImage!.path),
                                height: 300,
                                width: double.infinity,
                                fit: BoxFit.cover,
                              )
                              : Container(
                                height: 300,
                                width: double.infinity,
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  border: Border.all(
                                    color: const Color(0xFF347928),
                                    width: 2,
                                  ),
                                  borderRadius: BorderRadius.circular(16),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withOpacity(0.1),
                                      spreadRadius: 2,
                                      blurRadius: 8,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
                                ),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      Icons.image_outlined,
                                      size: 80,
                                      color: const Color(
                                        0xFF347928,
                                      ).withOpacity(0.5),
                                    ),
                                    const SizedBox(height: 16),
                                    const Text(
                                      "No image selected",
                                      style: TextStyle(
                                        fontSize: 16,
                                        color: Color(0xFF347928),
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      "Choose an option below",
                                      style: TextStyle(
                                        fontSize: 14,
                                        color: Colors.grey[600],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  // Action Buttons with modern design
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _buildActionButton(
                        context,
                        icon: Icons.photo_library,
                        label: 'Gallery',
                        onPressed:
                            _isProcessing
                                ? null
                                : () => _pickImage(ImageSource.gallery),
                      ),
                      _buildActionButton(
                        context,
                        icon: Icons.camera_alt,
                        label: 'Camera',
                        onPressed:
                            _isProcessing
                                ? null
                                : () => _pickImage(ImageSource.camera),
                      ),
                      _buildActionButton(
                        context,
                        icon: Icons.videocam,
                        label: 'Live',
                        onPressed: _isProcessing ? null : _openLiveCamera,
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  if (_capturedImage != null &&
                      _result.isNotEmpty &&
                      !_isProcessing)
                    _buildResultSection(_result),
                  const SizedBox(height: 24),
                  if (_capturedImage != null &&
                      _result.isNotEmpty &&
                      !_isProcessing)
                    Container(
                      width: double.infinity,
                      height: 56,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF347928), Color(0xFF2d6622)],
                        ),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: const Color(0xFFFCCD2A),
                          width: 2,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF347928).withOpacity(0.4),
                            spreadRadius: 1,
                            blurRadius: 8,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: ElevatedButton.icon(
                        icon: const Icon(Icons.save, color: Color(0xFFFCCD2A)),
                        label: const Text(
                          'Save Results',
                          style: TextStyle(
                            color: Color(0xFFFCCD2A),
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.transparent,
                          shadowColor: Colors.transparent,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        onPressed: () async {
                          // Parse type, stage, and quality from result string
                          String typeLabel = '';
                          String stageLabel = '';
                          String qualityLabel = '';
                          
                          if (_result == "Not Banana") {
                            typeLabel = "Not Banana";
                          } else if (_result.contains('Type:')) {
                            // Format: "Type: Saba\nLevel: Post-Harvest\nQuality: Good"
                            // Check for Type FIRST since Post-Harvest/Ready to Eat also contains 'Level:'
                            final lines = _result.split('\n');
                            for (var line in lines) {
                              if (line.contains('Type:')) {
                                typeLabel = line.split(':')[1].trim();
                              } else if (line.contains('Level:')) {
                                stageLabel = line.split(':')[1].trim();
                              } else if (line.contains('Quality:')) {
                                qualityLabel = line.split(':')[1].trim();
                              }
                            }
                          } else if (_result.contains('Level:')) {
                            // Format: "Level: Pre-Harvest\nQuality: Good"
                            final lines = _result.split('\n');
                            for (var line in lines) {
                              if (line.contains('Level:')) {
                                stageLabel = line.split(':')[1].trim();
                              } else if (line.contains('Quality:')) {
                                qualityLabel = line.split(':')[1].trim();
                              }
                            }
                            typeLabel = "Banana"; // Generic type for Pre-Harvest/Harvest
                          }
                          
                          int percentage = 100;
                          String description = _description;
                          
                          await uploadBananaResult(
                            File(_capturedImage!.path),
                            treeId: widget.treeId,
                            batchId: widget.batchId,
                            treeName: widget.treeName,
                            farmId: widget.farmId,
                            typeLabel: typeLabel,
                            stageLabel: stageLabel,
                            percentage: percentage,
                            description: description,
                            qualityLabel: qualityLabel,
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButton(
    BuildContext context, {
    required IconData icon,
    required String label,
    required VoidCallback? onPressed,
  }) {
    final isEnabled = onPressed != null;
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4.0),
        child: Container(
          height: 100,
          decoration: BoxDecoration(
            gradient:
                isEnabled
                    ? const LinearGradient(
                      colors: [Color(0xFF347928), Color(0xFF2d6622)],
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                    )
                    : LinearGradient(
                      colors: [Colors.grey[400]!, Colors.grey[500]!],
                    ),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isEnabled ? const Color(0xFFFCCD2A) : Colors.grey[600]!,
              width: 2,
            ),
            boxShadow:
                isEnabled
                    ? [
                      BoxShadow(
                        color: const Color(0xFF347928).withOpacity(0.4),
                        spreadRadius: 1,
                        blurRadius: 8,
                        offset: const Offset(0, 4),
                      ),
                    ]
                    : [],
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onPressed,
              borderRadius: BorderRadius.circular(16),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    icon,
                    size: 36,
                    color:
                        isEnabled ? const Color(0xFFFCCD2A) : Colors.grey[300],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    label,
                    style: TextStyle(
                      color:
                          isEnabled
                              ? const Color(0xFFFCCD2A)
                              : Colors.grey[300],
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildResultSection(String result) {
    String typeLabel = '';
    String stageLabel = '';
    String qualityLabel = '';
    String qualityDescription = '';

    // Parse the new format
    if (result == "Not Banana") {
      typeLabel = "Not Banana";
    } else if (result.contains('Type:')) {
      // Format: "Type: Saba\nLevel: Post-Harvest\nQuality: Good"
      // Check for Type FIRST since Post-Harvest/Ready to Eat also contains 'Level:'
      final lines = result.split('\n');
      for (var line in lines) {
        if (line.contains('Type:')) {
          typeLabel = line.split(':')[1].trim();
        } else if (line.contains('Level:')) {
          stageLabel = line.split(':')[1].trim();
        } else if (line.contains('Quality:')) {
          qualityLabel = line.split(':')[1].trim();
        }
      }
    } else if (result.contains('Level:')) {
      // Format: "Level: Pre-Harvest\nQuality: Good"
      final lines = result.split('\n');
      for (var line in lines) {
        if (line.contains('Level:')) {
          stageLabel = line.split(':')[1].trim();
        } else if (line.contains('Quality:')) {
          qualityLabel = line.split(':')[1].trim();
        }
      }
    }

    if (qualityLabel.isNotEmpty) {
      qualityDescription = BananaStageDescription.getQualityDescription(
        qualityLabel,
      );
    }

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 8),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Show Type if available
            if (typeLabel.isNotEmpty && typeLabel != "Not Banana")
              Text(
                'Type: $typeLabel',
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
            if (typeLabel == "Not Banana")
              Text(
                typeLabel,
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
            // Show Level
            if (stageLabel.isNotEmpty) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  const Text('Level: ', style: TextStyle(fontSize: 18)),
                  Text(
                    stageLabel,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: _stageColor ?? Colors.black,
                    ),
                  ),
                ],
              ),
            ],
            // Show Quality
            if (qualityLabel.isNotEmpty) ...[
              const SizedBox(height: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Quality: $qualityLabel',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.blue,
                    ),
                  ),
                  if (qualityDescription.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 2.0),
                      child: Text(
                        qualityDescription,
                        style: const TextStyle(
                          fontSize: 15,
                          color: Colors.black54,
                        ),
                      ),
                    ),
                ],
              ),
            ],
            // Show Description
            if (_description.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8.0),
                child: Text(
                  _description,
                  style: const TextStyle(fontSize: 15, color: Colors.black54),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
