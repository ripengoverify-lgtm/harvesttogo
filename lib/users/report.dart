import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'dart:convert';
import '../mysql_auth_service.dart';
import '../header_section_no_logo.dart';
import 'package:path/path.dart' as path;
import 'package:http_parser/http_parser.dart';

class ReportPage extends StatefulWidget {
  const ReportPage({super.key});

  @override
  ReportPageState createState() => ReportPageState();
}

class ReportPageState extends State<ReportPage> {
  final _formKey = GlobalKey<FormState>();
  String _selectedCategory = 'Tree/Farm Quarantine';
  String _description = '';
  final List<File> _mediaFiles = [];
  bool _showLinkField = false;
  final TextEditingController _linkController = TextEditingController();
  bool _isSubmitting = false;

  String _barangay = ''; // <-- Add this
  String _fullAddress = ''; // new full address field
  final TextEditingController _fullAddressController = TextEditingController();
  bool _addressHasBarangay = false;
  final FocusNode _fullAddressFocusNode = FocusNode();
  bool _fullAddressFocused = false;

  Future<void> _pickMedia(ImageSource source, bool isVideo) async {
    final picker = ImagePicker();
    try {
      if (isVideo) {
        if (source == ImageSource.gallery) {
          // Pick video from gallery
          final XFile? pickedFile = await picker.pickVideo(
            source: source,
            maxDuration: const Duration(minutes: 2), // Limit video length to reduce file size
          );
          if (pickedFile != null) {
            setState(() {
              if (_mediaFiles.length < 5) {
                _mediaFiles.add(File(pickedFile.path));
                debugPrint('Added video file: ${pickedFile.path}');
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Maximum 5 files allowed'))
                );
              }
            });
          }
        } else {
          // Record video with camera
          final XFile? pickedFile = await picker.pickVideo(
            source: source,
            maxDuration: const Duration(minutes: 1), // Shorter for recording
            preferredCameraDevice: CameraDevice.rear,
          );
          if (pickedFile != null) {
            setState(() {
              if (_mediaFiles.length < 5) {
                _mediaFiles.add(File(pickedFile.path));
                debugPrint('Added video recording: ${pickedFile.path}');
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Maximum 5 files allowed'))
                );
              }
            });
          }
        }
      } else {
        // allow multiple selection from gallery
        if (source == ImageSource.gallery) {
          // pick multiple images, request smaller size to reduce memory
          final List<XFile>? picked = await picker.pickMultiImage(imageQuality: 70, maxWidth: 1024);
          if (picked != null && picked.isNotEmpty) {
            setState(() {
              for (var p in picked) {
                if (_mediaFiles.length >= 5) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Maximum 5 files allowed'))
                  );
                  break;
                }
                _mediaFiles.add(File(p.path));
                debugPrint('Added image file: ${p.path}');
              }
            });
          }
        } else {
          // camera capture - request a reduced-size image
          final XFile? pickedFile = await picker.pickImage(source: source, imageQuality: 70, maxWidth: 1024);
          if (pickedFile != null) {
            setState(() {
              if (_mediaFiles.length < 5) {
                _mediaFiles.add(File(pickedFile.path));
                debugPrint('Added camera image: ${pickedFile.path}');
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Maximum 5 files allowed'))
                );
              }
            });
          }
        }
      }
    } catch (e) {
      debugPrint('Error picking media: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error selecting media: ${e.toString()}'))
      );
    }
  }

  final List<String> _categories = [
    'Tree/Farm Quarantine',
    'System Bugs',
    'Camera Issues',
  ];

  @override
  void initState() {
    super.initState();
    debugPrint('Current user state:');
    debugPrint('UserID: ${MySQLAuthService.userData?['user_id']}');
    _loadUserInfo(); // <-- Fetch barangay on init
    _fullAddressFocusNode.addListener(() {
      setState(() {
        _fullAddressFocused = _fullAddressFocusNode.hasFocus;
      });
    });
  }

  @override
  void dispose() {
    _fullAddressController.dispose();
  _fullAddressFocusNode.dispose();
  _linkController.dispose();
    super.dispose();
  }

  bool _containsBarangay(String address) {
    if (_barangay.isEmpty) return false;
    final normAddr = address.toLowerCase();
    final normBrgy = _barangay.toLowerCase();
    return normAddr.contains(normBrgy);
  }
  
  // Build an appropriate preview widget based on the file type
  Widget _buildMediaPreview(File file) {
    final mediaType = _getMediaType(file.path);
    final filename = path.basename(file.path);
    
    switch (mediaType) {
      case 'video':
        return Container(
          decoration: BoxDecoration(
            color: Colors.black87,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              const Icon(
                Icons.videocam,
                size: 30,
                color: Colors.white54,
              ),
              Positioned(
                bottom: 5,
                child: Text(
                  filename.length > 15 ? '${filename.substring(0, 12)}...' : filename,
                  style: const TextStyle(color: Colors.white, fontSize: 10),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const Icon(
                Icons.play_circle_fill,
                color: Colors.white,
                size: 40,
              ),
            ],
          ),
        );
        
      case 'image':
        return ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: Image.file(
            file,
            fit: BoxFit.cover,
            errorBuilder: (context, error, stack) => Container(
              decoration: BoxDecoration(
                color: Colors.grey.shade200,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.broken_image, color: Colors.grey),
            ),
          ),
        );
        
      case 'document':
        Color bgColor;
        IconData icon;
        
        final extension = path.extension(file.path).toLowerCase();
        if (extension == '.pdf') {
          bgColor = Colors.red.shade100;
          icon = Icons.picture_as_pdf;
        } else if (extension == '.doc' || extension == '.docx') {
          bgColor = Colors.blue.shade100;
          icon = Icons.description;
        } else {
          bgColor = Colors.grey.shade100;
          icon = Icons.insert_drive_file;
        }
        
        return Container(
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Icon(icon, size: 40, color: Colors.grey.shade700),
              Positioned(
                bottom: 5,
                child: Text(
                  filename.length > 15 ? '${filename.substring(0, 12)}...' : filename,
                  style: TextStyle(color: Colors.grey.shade800, fontSize: 10),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        );
        
      case 'audio':
        return Container(
          decoration: BoxDecoration(
            color: Colors.purple.shade100,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              const Icon(Icons.audiotrack, size: 40, color: Colors.deepPurple),
              Positioned(
                bottom: 5,
                child: Text(
                  filename.length > 15 ? '${filename.substring(0, 12)}...' : filename,
                  style: const TextStyle(color: Colors.deepPurple, fontSize: 10),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        );
      
      default: // other files
        return Container(
          decoration: BoxDecoration(
            color: Colors.amber.shade100,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              const Icon(Icons.insert_drive_file, size: 40, color: Colors.amber),
              Positioned(
                bottom: 5,
                child: Text(
                  filename.length > 15 ? '${filename.substring(0, 12)}...' : filename,
                  style: TextStyle(color: Colors.amber.shade900, fontSize: 10),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        );
    }
  }

  void _updateAddressHasBarangay() {
    setState(() {
      _addressHasBarangay = _containsBarangay(_fullAddressController.text);
    });
  }

  // Helper method to determine media type from file path
  String _getMediaType(String filePath) {
    final lowercasePath = filePath.toLowerCase();
    final extension = path.extension(lowercasePath).toLowerCase();
    
    // Video formats
    if (extension == '.mp4' || 
        extension == '.mov' || 
        extension == '.avi' ||
        extension == '.3gp' ||
        extension == '.webm' ||
        extension == '.mkv' ||
        extension == '.flv') {
      return 'video';
    }
    // Image formats
    else if (extension == '.jpg' ||
             extension == '.jpeg' ||
             extension == '.png' ||
             extension == '.gif' ||
             extension == '.webp' ||
             extension == '.bmp') {
      return 'image';
    }
    // Document formats
    else if (extension == '.pdf' ||
             extension == '.doc' ||
             extension == '.docx' ||
             extension == '.xls' ||
             extension == '.xlsx' ||
             extension == '.txt') {
      return 'document';
    }
    // Audio formats
    else if (extension == '.mp3' ||
             extension == '.wav' ||
             extension == '.ogg' ||
             extension == '.m4a') {
      return 'audio';
    }
    
    // Default to 'file' for unknown types
    return 'file';
  }
  
  // Get the MIME type for file upload
  MediaType _getMimeType(String filePath) {
    final mediaType = _getMediaType(filePath);
    final extension = path.extension(filePath).toLowerCase().replaceFirst('.', '');
    
    switch (mediaType) {
      case 'image':
        return MediaType('image', extension == 'jpg' ? 'jpeg' : extension);
      case 'video':
        return MediaType('video', extension);
      case 'audio':
        return MediaType('audio', extension);
      case 'document':
        if (extension == 'pdf') return MediaType('application', 'pdf');
        if (extension == 'doc' || extension == 'docx') return MediaType('application', 'msword');
        if (extension == 'xls' || extension == 'xlsx') return MediaType('application', 'vnd.ms-excel');
        return MediaType('text', 'plain');
      default:
        return MediaType('application', 'octet-stream');
    }
  }

  // Show options for gallery selection
  void _showGalleryOptions() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Select Media'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.photo),
                title: const Text('Photos'),
                onTap: () {
                  Navigator.pop(context);
                  _pickMedia(ImageSource.gallery, false);
                },
              ),
              ListTile(
                leading: const Icon(Icons.videocam),
                title: const Text('Videos'),
                onTap: () {
                  Navigator.pop(context);
                  _pickMedia(ImageSource.gallery, true);
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
          ],
        );
      },
    );
  }

  // Method to pick any file - using image_picker for both images and videos
  Future<void> _pickFile() async {
    try {
      // Show user a choice between picking an image or video
      showDialog(
        context: context,
        builder: (BuildContext context) {
          return AlertDialog(
            title: const Text('Select Media Type'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  leading: const Icon(Icons.photo),
                  title: const Text('Images'),
                  onTap: () {
                    Navigator.pop(context);
                    _pickMedia(ImageSource.gallery, false);
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.videocam),
                  title: const Text('Videos'),
                  onTap: () {
                    Navigator.pop(context);
                    _pickMedia(ImageSource.gallery, true);
                  },
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
            ],
          );
        },
      );
    } catch (e) {
      debugPrint('Error picking file: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error selecting file: ${e.toString()}'))
      );
    }
  }

  Future<void> _loadUserInfo() async {
    final userId = MySQLAuthService.userData?['user_id'];
    if (userId != null) {
      final userInfo = await _fetchUserInfo(userId);
      setState(() {
        _barangay = userInfo?['barangay']?.toString() ?? '';
      });
    }
  }

  Future<Map<String, dynamic>?> _fetchUserInfo(int userId) async {
    try {
      final response = await http.get(
        Uri.parse('https://harvesttogo.is-great.org/back/get/get_users.php?user_id=$userId'),
      );
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true) {
          return data['user'];
        }
      }
    } catch (e) {
      debugPrint('Error fetching user info: $e');
    }
    return null;
  }

  Future<void> _submitReport() async {
    if (!_formKey.currentState!.validate()) return;

    final userId = MySQLAuthService.userData?['user_id'];
    if (userId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please log in to submit a report')),
      );
      return;
    }
    
    // Show confirmation dialog (no extra background, no double container)
    final bool? confirm = await showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (BuildContext context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          title: Column(
            children: [
              const Text(
                'Confirm Submission',
                style: TextStyle(
                  color: Color(0xFF347928),
                  fontWeight: FontWeight.bold,
                  fontSize: 20,
                ),
              ),
              const SizedBox(height: 4),
              Container(
                height: 2,
                color: const Color(0xFF347928),
              ),
            ],
          ),
          content: const Text(
            'Are you sure you want to submit the report? Once submitted, this action cannot be undone and will be sent to the Department of Agriculture Office.',
            style: TextStyle(fontSize: 16),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text(
                'Close',
                style: TextStyle(color: Colors.grey),
              ),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(context).pop(true),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF347928),
                side: const BorderSide(
                  color: Color(0xFFFCCD2A),
                  width: 2,
                ),
              ),
              child: const Text(
                'Yes',
                style: TextStyle(
                  color: Color(0xFFFCCD2A),
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        );
      },
    );

    if (confirm != true) return;
    
    // Get link URL if shown (for future use)
    // ignore: unused_local_variable
    final linkUrl = _showLinkField ? _linkController.text.trim() : "";

    // Optionally refresh barangay before submitting
    await _loadUserInfo();

    debugPrint('Submitting report with:');
    debugPrint('Category: $_selectedCategory');
    debugPrint('Description: $_description');
    debugPrint('UserID: $userId');
    debugPrint('Barangay: $_barangay');

  if (_barangay.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Your account is missing a barangay. Please update your profile.')),
        );
      }
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      // First: send report data (without files) to get report_id
  final reportPayload = {
        'description': _description,
        'user_id': userId.toString(),
        'type_id': (() {
          int typeId = 1;
          if (_selectedCategory == 'System Bugs') typeId = 2;
          if (_selectedCategory == 'Camera Issues') typeId = 3;
          return typeId.toString();
        })(),
        'barangay': _barangay,
        'link_url': _showLinkField ? _linkController.text.trim() : "",
        'is_irreversible': 'true',  // Mark the report as irreversible
        'submitted_to_da': 'true',   // Mark as sent to Department of Agriculture
        'full_address': (() {
          String addressToSend = _fullAddress.trim();
          if (_selectedCategory == 'Tree/Farm Quarantine') {
            if (addressToSend.isEmpty) {
              addressToSend = _barangay;
            } else {
              final normalizedAddress = addressToSend.toLowerCase();
              final normalizedBarangay = _barangay.toLowerCase();
              if (normalizedBarangay.isNotEmpty && !normalizedAddress.contains(normalizedBarangay)) {
                addressToSend = '$addressToSend, ${_barangay}';
              }
            }
          }
          return addressToSend;
        })(),
      };

      debugPrint('Sending report payload...');
      final reportResp = await http.post(
        Uri.parse('https://harvesttogo.is-great.org/back/report/report.php'),
        body: reportPayload,
      );

      debugPrint('Report response status: ${reportResp.statusCode}');
      debugPrint('Report response body: ${reportResp.body}');

      if (reportResp.statusCode != 200) {
        throw Exception('Failed to submit report: HTTP ${reportResp.statusCode}');
      }

      final reportData = json.decode(reportResp.body);
      if (reportData['success'] != true) {
        throw Exception('Failed to submit report: ${reportData['message'] ?? 'unknown'}');
      }

      final int reportId = reportData['report_id'] != null ? int.parse(reportData['report_id'].toString()) : (reportData['report'] != null && reportData['report']['report_id'] != null ? int.parse(reportData['report']['report_id'].toString()) : 0);
      if (reportId == 0) {
        throw Exception('Report created but report_id not returned');
      }

      // Now upload media files one by one
      for (int i = 0; i < _mediaFiles.length; i++) {
        final file = _mediaFiles[i];
        try {
          // Detect the media type
          final mediaType = _getMediaType(file.path);
          debugPrint('Uploading media ${i + 1}: ${file.path} (detected as $mediaType)');
          
          // Create multipart request
          var req = http.MultipartRequest(
            'POST', 
            Uri.parse('https://harvesttogo.is-great.org/back/report/report_media.php')
          );
          
          // Add report ID and media type
          req.fields['report_id'] = reportId.toString();
          req.fields['media_type'] = mediaType;
          
          // Create a proper content type based on the file
          final filename = path.basename(file.path);
          final extension = path.extension(file.path).toLowerCase().replaceFirst('.', '');
          MediaType contentType;
          
          // Set the appropriate content type based on file type
          if (mediaType == 'video') {
            contentType = MediaType('video', extension);
          } else if (mediaType == 'image') {
            contentType = MediaType('image', extension == 'jpg' ? 'jpeg' : extension);
          } else if (mediaType == 'document' && extension == 'pdf') {
            contentType = MediaType('application', 'pdf');
          } else if (mediaType == 'audio') {
            contentType = MediaType('audio', extension);
          } else {
            contentType = MediaType('application', 'octet-stream');
          }
          
          // Add the file with proper content type
          req.files.add(
            http.MultipartFile(
              'media_file',
              file.readAsBytes().asStream(),
              file.lengthSync(),
              filename: filename,
              contentType: contentType
            )
          );
          
          final streamed = await req.send();
          final resp = await http.Response.fromStream(streamed);
          debugPrint('Uploaded media ${i + 1} response: ${resp.statusCode} ${resp.body}');
          
          if (resp.statusCode != 200) {
            debugPrint('HTTP Error uploading file: ${resp.statusCode}');
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Error uploading ${path.basename(file.path)}'))
            );
          }
        } catch (e) {
          debugPrint('Failed uploading media file ${file.path}: $e');
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed to upload ${path.basename(file.path)}'))
          );
        }
      }

      // If user added a single link, upload it
      final singleLink = _linkController.text.trim();
      if (singleLink.isNotEmpty) {
        try {
          final resp = await http.post(
            Uri.parse('https://harvesttogo.is-great.org/back/report/report_media.php'),
            body: {
              'report_id': reportId.toString(),
              'media_type': 'link',
              'media_url': singleLink,
            },
          );
          debugPrint('Uploaded link response: ${resp.statusCode} ${resp.body}');
        } catch (e) {
          debugPrint('Failed uploading media link $singleLink: $e');
        }
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Report submitted successfully')),
      );
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Error submitting report: $e')));
    } finally {
      setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Use _barangay instead of MySQLAuthService.userData
    debugPrint('Barangay in Flutter: $_barangay');

    return Scaffold(
      backgroundColor: const Color(0xFFFFFBE6),
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(0),
        child: AppBar(
          automaticallyImplyLeading: false,
          backgroundColor: const Color(0xFF347928),
          centerTitle: true,
          elevation: 0,
        ),
      ),
      body: Stack(
        children: [
          SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Stack(
                  children: [
                    HeaderSectionNoLogo(
                      title: "Submit Report",
                    ),
                    Positioned(
                      left: 0,
                      top: 2,
                      child: IconButton(
                        icon: const Icon(Icons.arrow_back, color: Color(0xFFFCCD2A)),
                        onPressed: () {
                          Navigator.of(context).pop();
                        },
                      ),
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Select Report Category',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF347928),
                          ),
                        ),
                        const SizedBox(height: 8),
                        DropdownButtonFormField<String>(
                          initialValue: _selectedCategory,
                          decoration: const InputDecoration(
                            border: OutlineInputBorder(),
                            filled: true,
                            fillColor: Colors.white,
                          ),
                          items:
                              _categories.map((category) {
                                return DropdownMenuItem(
                                  value: category,
                                  child: Text(category),
                                );
                              }).toList(),
                          onChanged: (value) {
                            setState(() => _selectedCategory = value!);
                          },
                        ),
                        const SizedBox(height: 16),
                        // Conditional full address field for Tree/Farm Quarantine
                        if (_selectedCategory == 'Tree/Farm Quarantine') ...[
                          const Text(
                            'Fill out full address for inspection',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF347928),
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextFormField(
                            controller: _fullAddressController,
                            focusNode: _fullAddressFocusNode,
                            decoration: const InputDecoration(
                              hintText: 'House/Street, Barangay, City/Town, Province',
                              border: OutlineInputBorder(),
                              filled: true,
                              fillColor: Colors.white,
                            ),
                            validator: (value) {
                              if (_selectedCategory == 'Tree/Farm Quarantine') {
                                if (value == null || value.trim().isEmpty) {
                                  return 'Please provide full address for inspection';
                                }
                              }
                              return null;
                            },
                            onChanged: (value) {
                              _fullAddress = value;
                              _updateAddressHasBarangay();
                            },
                          ),
                          const SizedBox(height: 8),
                          // Live indicator whether barangay is present in the entered address
                          if (_barangay.isNotEmpty && _fullAddressFocused) ...[
                            Row(
                              children: [
                                Icon(
                                  _addressHasBarangay ? Icons.check_circle : Icons.info_outline,
                                  color: _addressHasBarangay ? Colors.green : Colors.orange,
                                  size: 18,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                  _addressHasBarangay
                    ? 'Detected barangay "$_barangay" in address.'
                    : 'Your barangay "$_barangay" was not found in the address.',
                                    style: TextStyle(
                                      color: _addressHasBarangay ? Colors.green : Colors.orange[800],
                                    ),
                                  ),
                                ),
                                if (!_addressHasBarangay)
                                  TextButton(
                                    onPressed: () {
                                      final current = _fullAddressController.text.trim();
                                      final appended = current.isEmpty ? _barangay : '$current, $_barangay';
                                      _fullAddressController.text = appended;
                                      _fullAddress = appended;
                                      _updateAddressHasBarangay();
                                    },
                                    child: const Text('Append barangay'),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 8),
                          ],
                          const SizedBox(height: 16),
                        ],

                        
                        const Text(
                          'Description',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF347928),
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextFormField(
                          maxLines: 5,
                          decoration: const InputDecoration(
                            hintText:
                                'Please provide detailed information about the issue',
                            border: OutlineInputBorder(),
                            filled: true,
                            fillColor: Colors.white,
                          ),
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return 'Please enter a description';
                            }
                            return null;
                          },
                          onChanged: (value) => _description = value,
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          'Attach Media',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF347928),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            Expanded(
                              child: ElevatedButton.icon(
                                onPressed: () => _pickMedia(ImageSource.camera, false),
                                icon: const Icon(Icons.camera_alt),
                                label: const Text('Photo'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFFFCCD2A),
                                  foregroundColor: const Color(0xFF347928),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: ElevatedButton.icon(
                                onPressed: _showGalleryOptions,
                                icon: const Icon(Icons.folder_open),
                                label: const Text('Files'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFFFCCD2A),
                                  foregroundColor: const Color(0xFF347928),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: ElevatedButton.icon(
                                onPressed: () => _pickMedia(ImageSource.camera, true),
                                icon: const Icon(Icons.videocam),
                                label: const Text('Video'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFFFCCD2A),
                                  foregroundColor: const Color(0xFF347928),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        // Link toggle and input
                        Row(
                          children: [
                            Expanded(
                              child: ElevatedButton.icon(
                                onPressed: () {
                                  setState(() {
                                    _showLinkField = !_showLinkField;
                                    if (!_showLinkField) _linkController.clear();
                                  });
                                },
                                icon: Icon(
                                  _showLinkField ? Icons.link_off : Icons.link,
                                  color: const Color(0xFF347928),
                                ),
                                label: Text(_showLinkField ? 'Cancel Link' : 'Add Link', style: const TextStyle(color: Color(0xFF347928))),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFFFCCD2A),
                                  foregroundColor: const Color(0xFF347928),
                                ),
                              ),
                            ),
                          ],
                        ),

                        if (_showLinkField) ...[
                          const SizedBox(height: 8),
                          TextFormField(
                            controller: _linkController,
                            decoration: const InputDecoration(
                              hintText: 'Paste image or video link',
                              border: OutlineInputBorder(),
                              filled: true,
                              fillColor: Colors.white,
                            ),
                            validator: (v) {
                              if (_showLinkField && (v == null || v.trim().isEmpty)) {
                                return 'Enter a link or cancel';
                              }
                              return null;
                            },
                          ),
                        ],
                        if (_mediaFiles.isNotEmpty) ...[
                          const SizedBox(height: 16),
                          const Text(
                            'Attached Files:',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF347928),
                            ),
                          ),
                          SizedBox(
                            height: 120,
                            child: ListView.builder(
                              scrollDirection: Axis.horizontal,
                              itemCount: _mediaFiles.length,
                              itemBuilder: (context, index) {
                                final file = _mediaFiles[index];
                                
                                return Stack(
                                  children: [
                                    Container(
                                      margin: const EdgeInsets.all(8.0),
                                      width: 120,
                                      height: 100,
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(color: Colors.grey.shade300),
                                      ),
                                      clipBehavior: Clip.antiAlias,
                                      child: _buildMediaPreview(file),
                                    ),
                                    Positioned(
                                      right: 0,
                                      top: 0,
                                      child: Container(
                                        decoration: BoxDecoration(
                                          color: Colors.black54,
                                          shape: BoxShape.circle,
                                        ),
                                        child: IconButton(
                                          iconSize: 18,
                                          icon: const Icon(
                                            Icons.close,
                                            color: Colors.white,
                                          ),
                                          onPressed: () {
                                            setState(() {
                                              _mediaFiles.removeAt(index);
                                            });
                                          },
                                        ),
                                      ),
                                    ),
                                  ],
                                );
                              },
                            ),
                          ),
                        ],
                        const SizedBox(height: 8),
                        if (_barangay.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 8.0, bottom: 8.0),
                            child: Text(
                              'Your Barangay: $_barangay',
                              style: const TextStyle(
                                color: Color(0xFF347928),
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        const SizedBox(height: 24),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: _isSubmitting ? null : _submitReport,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF347928),
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              disabledBackgroundColor: Colors.grey,
                            ),
                            child:
                                _isSubmitting
                                    ? const SizedBox(
                                      height: 20,
                                      width: 20,
                                      child: CircularProgressIndicator(
                                        valueColor: AlwaysStoppedAnimation<Color>(
                                          Color(0xFFFCCD2A),
                                        ),
                                      ),
                                    )
                                    : const Text(
                                      'Submit Report',
                                      style: TextStyle(
                                        color: Color(0xFFFCCD2A),
                                        fontSize: 18,
                                      ),
                                    ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
