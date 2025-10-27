import 'package:flutter/material.dart';
import 'dart:io';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'dart:convert';
import 'dart:async';
import 'package:video_player/video_player.dart';
import 'admin_tips.dart';
import 'media_collage_view.dart';
import '../mysql_auth_service.dart'; // Import for session management

class TipDetailsScreen extends StatefulWidget {
  final Tip tip;
  final VoidCallback onTipUpdated;

  const TipDetailsScreen({
    Key? key,
    required this.tip,
    required this.onTipUpdated,
  }) : super(key: key);

  @override
  // ignore: library_private_types_in_public_api
  _TipDetailsScreenState createState() => _TipDetailsScreenState();
}

class _TipDetailsScreenState extends State<TipDetailsScreen> {
  late TextEditingController _titleController;
  late TextEditingController _descriptionController;
  late TextEditingController _authorController;
  late TextEditingController _linkController;

  bool _isEditing = false;
  final List<File> _selectedMediaFiles = []; // Support multiple media files
  final Set<int> _pendingDeletions = {};
  final Map<String, VideoPlayerController> _videoControllers = {};
  final Map<String, bool> _videoInitializedStates = {};

  // Environment settings
  final String baseUrl = 'https://harvesttogo.is-great.org/back';

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.tip.title);
    _descriptionController = TextEditingController(
      text: widget.tip.description,
    );
    _authorController = TextEditingController(text: widget.tip.authorName);
    _linkController = TextEditingController(text: widget.tip.link ?? '');

    // Initialize video controllers for any videos
    if (widget.tip.allMedia != null) {
      for (var media in widget.tip.allMedia!) {
        if (media.fileType == 'video') {
          _initializeVideo(media.filePath);
        }
      }
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _authorController.dispose();
    _linkController.dispose();

    // Clean up video controllers
    for (final controller in _videoControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  // Initialize a video controller for a video path
  Future<void> _initializeVideo(String videoPath) async {
    // Construct the full video URL
    final fullVideoUrl = '$baseUrl/back/assets/$videoPath';

    if (_videoControllers.containsKey(fullVideoUrl)) {
      debugPrint('Video controller already exists for: $fullVideoUrl');
      return;
    }

    try {
      debugPrint('Initializing video controller for: $fullVideoUrl');
      final videoController = VideoPlayerController.network(fullVideoUrl);
      _videoControllers[fullVideoUrl] = videoController;
      _videoInitializedStates[fullVideoUrl] = false;

      await videoController.initialize();
      // Set initialized state to true once video is ready
      _videoInitializedStates[fullVideoUrl] = true;
      debugPrint('Successfully initialized video: $fullVideoUrl');
      if (mounted) {
        setState(() {});
      }
    } catch (e) {
      debugPrint('Error initializing video: $e');
      _videoInitializedStates[fullVideoUrl] = false;
      if (mounted) {
        setState(() {});
      }
    }
  }

  // Refresh tip data from server
  Future<void> _refreshTipData() async {
    try {
      final url = Uri.parse('$baseUrl/back/api/tips/${widget.tip.id}');
      final response = await http.get(
        url,
        headers: {
          'Accept': 'application/json',
          if (MySQLAuthService.sessionCookie != null)
            'Cookie': MySQLAuthService.sessionCookie!,
        },
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        debugPrint('Refresh tip data response: ${response.body}');

        if (data['success'] == true && data['data'] != null) {
          final tipData = data['data'];

          if (mounted) {
            setState(() {
              widget.tip.title = tipData['title'] ?? '';
              widget.tip.description = tipData['description'] ?? '';
              // Note: authorName is a final field, so we can't update it
              widget.tip.link = tipData['link'];

              // Update media list
              if (tipData['media'] != null) {
                List<dynamic> mediaList = tipData['media'];
                widget.tip.allMedia =
                    mediaList.map((m) => TipMedia.fromJson(m)).toList();

                debugPrint(
                  'Refreshed ${widget.tip.allMedia!.length} media items from server',
                );

                // Clean up any video controllers for media that's no longer there
                final newMediaUrls =
                    widget.tip.allMedia!
                        .where((media) => media.fileType == 'video')
                        .map(
                          (media) => '$baseUrl/back/assets/${media.filePath}',
                        )
                        .toSet();

                _videoControllers.removeWhere((url, controller) {
                  if (!newMediaUrls.contains(url)) {
                    controller.dispose();
                    return true;
                  }
                  return false;
                });

                _videoInitializedStates.removeWhere(
                  (url, _) => !newMediaUrls.contains(url),
                );

                // Initialize video controllers for any new videos
                for (var media in widget.tip.allMedia!) {
                  if (media.fileType == 'video') {
                    final videoUrl = '$baseUrl/back/assets/${media.filePath}';
                    if (!_videoControllers.containsKey(videoUrl)) {
                      debugPrint(
                        'Initializing video controller for: ${media.filePath}',
                      );
                      _initializeVideo(media.filePath);
                    }
                  }
                }
              }

              // Update controllers with new values
              _titleController.text = widget.tip.title;
              _descriptionController.text = widget.tip.description;
              _authorController.text = widget.tip.authorName;
              _linkController.text = widget.tip.link ?? '';
            });
          }

          widget.onTipUpdated();
        }
      }
    } catch (e) {
      debugPrint('Error refreshing tip data: $e');
    }
  }

  // Save changes to the tip
  Future<void> _saveTip() async {
    try {
      // Show loading indicator
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (BuildContext context) {
          return const Dialog(
            child: Padding(
              padding: EdgeInsets.all(20.0),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(width: 20),
                  Text("Saving changes..."),
                ],
              ),
            ),
          );
        },
      );

      // Step 1: Update tip text content using edit_tips.php with combined media handling
      final updateUrl = Uri.parse('$baseUrl/back/edit/edit_tips.php');
      var updateRequest = http.MultipartRequest('POST', updateUrl);

      // Add session cookie
      if (MySQLAuthService.sessionCookie != null) {
        updateRequest.headers['Cookie'] = MySQLAuthService.sessionCookie!;
      }

      // Add tip fields
      updateRequest.fields['tip_id'] = widget.tip.id.toString();
      updateRequest.fields['title'] = _titleController.text;
      updateRequest.fields['description'] = _descriptionController.text;
      updateRequest.fields['link'] = _linkController.text.trim();

      // Add categories as comma-separated string
      if (widget.tip.categories.isNotEmpty) {
        updateRequest.fields['categories'] = widget.tip.categories.join(',');
      }

      // Add media deletions if any - send each as separate field with array notation
      if (_pendingDeletions.isNotEmpty) {
        int index = 0;
        for (var mediaId in _pendingDeletions) {
          updateRequest.fields['delete_media[$index]'] = mediaId.toString();
          index++;
        }
        debugPrint('Deleting media IDs: ${_pendingDeletions.toList()}');
      }

      // Add all selected media files - they will be ADDED to existing media
      bool hasNewMedia = false;
      if (_selectedMediaFiles.isNotEmpty) {
        for (var mediaFile in _selectedMediaFiles) {
          final isVideo =
              mediaFile.path.toLowerCase().endsWith('.mp4') ||
              mediaFile.path.toLowerCase().endsWith('.mov') ||
              mediaFile.path.toLowerCase().endsWith('.avi') ||
              mediaFile.path.toLowerCase().endsWith('.mkv');

          final file = await http.MultipartFile.fromPath(
            'media[]', // Use array notation for multiple files
            mediaFile.path,
            contentType:
                isVideo
                    ? MediaType('video', 'mp4')
                    : MediaType('image', 'jpeg'),
          );
          updateRequest.files.add(file);
          hasNewMedia = true;
          debugPrint(
            'Adding new ${isVideo ? 'video' : 'image'}: ${mediaFile.path}',
          );
        }
      }

      final updateStreamedResponse = await updateRequest.send();
      final updateResponse = await http.Response.fromStream(
        updateStreamedResponse,
      );

      debugPrint('Update tip response: ${updateResponse.body}');
      debugPrint('Response status code: ${updateResponse.statusCode}');

      if (updateResponse.statusCode != 200) {
        throw Exception(
          'Failed to update tip: HTTP ${updateResponse.statusCode}',
        );
      }

      final updateData = jsonDecode(updateResponse.body);
      debugPrint('Parsed update data: $updateData');

      // Check if the response indicates success
      if (updateData['status'] != 'success') {
        throw Exception(updateData['message'] ?? 'Failed to update tip');
      }

      bool mediaChanged = hasNewMedia || _pendingDeletions.isNotEmpty;

      // Always refresh from server after media changes to ensure we have complete data
      // Do this BEFORE closing the dialog so the UI updates properly
      if (mediaChanged) {
        debugPrint(
          'Refreshing tip data from server to get complete media info',
        );
        await _refreshTipData();
      }

      // Close loading dialog
      if (mounted) {
        Navigator.of(context).pop();
      }

      // Update local state immediately
      if (mounted) {
        setState(() {
          // Clear pending deletions
          _pendingDeletions.clear();

          // Update tip text fields if not refreshed from server
          if (!mediaChanged) {
            widget.tip.title = _titleController.text;
            widget.tip.description = _descriptionController.text;
            widget.tip.link =
                _linkController.text.trim().isEmpty
                    ? null
                    : _linkController.text;
            widget.tip.updatedAt = DateTime.now();
          }

          // Exit edit mode and clear selections
          _isEditing = false;
          _selectedMediaFiles.clear();
        });
      }

      // Call the callback to update parent widget (tips list)
      widget.onTipUpdated();

      // Show success message
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              mediaChanged
                  ? 'Tip and media updated successfully!'
                  : 'Tip updated successfully!',
            ),
            backgroundColor: const Color(0xFF347928),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      // Close loading dialog on exception
      if (mounted) {
        Navigator.of(context).pop();
        debugPrint('Error saving tip: $e');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error saving tip: $e'),
            backgroundColor: Colors.red[700],
          ),
        );
      }
    }
  }

  String _formatDate(DateTime date) {
    final months = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    return '${months[date.month - 1]} ${date.day}, ${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    final tip = widget.tip;

    // Filter out deleted media
    var visibleMedia =
        widget.tip.allMedia != null && widget.tip.allMedia!.isNotEmpty
            ? widget.tip.allMedia!
                .where((media) => !_pendingDeletions.contains(media.id))
                .toList()
            : [];

    // Initialize video controllers for any videos that don't have controllers yet
    for (var media in visibleMedia) {
      if (media.fileType == 'video') {
        final fileUrl = '$baseUrl/back/assets/${media.filePath}';
        if (!_videoControllers.containsKey(fileUrl)) {
          _initializeVideo(media.filePath);
        }
      }
    }
    return Scaffold(
      backgroundColor: const Color(0xFFFFFBE6),
      appBar: AppBar(
        backgroundColor: const Color(0xFF347928),
        iconTheme: const IconThemeData(color: Color(0xFFFCCD2A)),
        elevation: 0,
        actions: [
          if (!_isEditing) ...[
            // Direct edit action
            TextButton(
              child: const Text(
                'EDIT',
                style: TextStyle(
                  color: Color(0xFFFCCD2A),
                  fontWeight: FontWeight.bold,
                ),
              ),
              onPressed: () {
                setState(() {
                  _isEditing = true;
                  _titleController.text = tip.title;
                  _descriptionController.text = tip.description;
                  _authorController.text = tip.authorName;
                  _linkController.text = tip.link ?? '';
                });
              },
            ),
            // Delete action
            TextButton(
              child: const Text(
                'DELETE',
                style: TextStyle(
                  color: Color(0xFFFCCD2A),
                  fontWeight: FontWeight.bold,
                ),
              ),
              onPressed: () {
                showDialog(
                  context: context,
                  builder: (BuildContext context) {
                    return AlertDialog(
                      title: const Text("Delete Tip"),
                      content: const Text(
                        "Are you sure you want to delete this tip?",
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.of(context).pop(),
                          child: const Text("Cancel"),
                        ),
                        TextButton(
                          onPressed: () {
                            Navigator.of(context).pop();
                            Navigator.pop(context, {
                              'action': 'delete',
                              'tipId': widget.tip.id,
                            });
                          },
                          child: const Text(
                            "Delete",
                            style: TextStyle(color: Colors.red),
                          ),
                        ),
                      ],
                    );
                  },
                );
              },
            ),
          ] else ...[
            TextButton(
              child: const Text(
                'SAVE',
                style: TextStyle(
                  color: Color(0xFFFCCD2A),
                  fontWeight: FontWeight.bold,
                ),
              ),
              onPressed: _saveTip,
            ),
            TextButton(
              child: const Text(
                'CLOSE',
                style: TextStyle(
                  color: Color(0xFFFCCD2A),
                  fontWeight: FontWeight.bold,
                ),
              ),
              onPressed: () {
                setState(() {
                  _isEditing = false;
                  _selectedMediaFiles.clear();
                  _pendingDeletions.clear();
                });
              },
            ),
          ],
        ],
      ),
      body: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // === HEADER SECTION (Title + Author + Categories) ===
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
              decoration: const BoxDecoration(
                color: Color(0xFF347928),
                borderRadius: BorderRadius.only(
                  bottomLeft: Radius.circular(15),
                  bottomRight: Radius.circular(15),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Title and author
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _isEditing
                                ? Container(
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(12),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withOpacity(0.2),
                                        spreadRadius: 1,
                                        blurRadius: 4,
                                        offset: const Offset(0, 2),
                                      ),
                                    ],
                                  ),
                                  child: TextFormField(
                                    controller: _titleController,
                                    style: const TextStyle(
                                      fontSize: 30,
                                      fontWeight: FontWeight.bold,
                                      color: Color(0xFFFCCD2A),
                                    ),
                                    decoration: const InputDecoration(
                                      filled: true,
                                      fillColor: Colors.white,
                                      border: OutlineInputBorder(
                                        borderSide: BorderSide(
                                          color: Color(0xFF347928),
                                          width: 2,
                                        ),
                                        borderRadius: BorderRadius.all(
                                          Radius.circular(12),
                                        ),
                                      ),
                                      enabledBorder: OutlineInputBorder(
                                        borderSide: BorderSide(
                                          color: Color(0xFF347928),
                                          width: 2,
                                        ),
                                        borderRadius: BorderRadius.all(
                                          Radius.circular(12),
                                        ),
                                      ),
                                      focusedBorder: OutlineInputBorder(
                                        borderSide: BorderSide(
                                          color: Color(0xFF347928),
                                          width: 2,
                                        ),
                                        borderRadius: BorderRadius.all(
                                          Radius.circular(12),
                                        ),
                                      ),
                                      hintText: 'Title',
                                      contentPadding: EdgeInsets.all(16),
                                    ),
                                  ),
                                )
                                : Text(
                                  tip.title,
                                  style: const TextStyle(
                                    fontSize: 30,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFFFCCD2A),
                                    fontFamily: 'Roboto_Condensed',
                                  ),
                                ),
                            const SizedBox(height: 8),
                            Text(
                              'By ${tip.authorName}',
                              style: const TextStyle(
                                fontSize: 14,
                                color: Color(
                                  0xFFE6C029,
                                ), // Slightly darker yellow
                                fontWeight: FontWeight.w500,
                                fontFamily: 'Roboto_Condensed',
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // === MAIN CONTENT SECTION ===
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Description
                  const Text(
                    'Description',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  _isEditing
                      ? Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.grey.withOpacity(0.3),
                              spreadRadius: 1,
                              blurRadius: 4,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: TextFormField(
                          controller: _descriptionController,
                          maxLines: 8,
                          decoration: const InputDecoration(
                            filled: true,
                            fillColor: Colors.white,
                            border: OutlineInputBorder(
                              borderSide: BorderSide(color: Color(0xFF347928)),
                              borderRadius: BorderRadius.all(
                                Radius.circular(12),
                              ),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderSide: BorderSide(color: Color(0xFF347928)),
                              borderRadius: BorderRadius.all(
                                Radius.circular(12),
                              ),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderSide: BorderSide(
                                color: Color(0xFF347928),
                                width: 2,
                              ),
                              borderRadius: BorderRadius.all(
                                Radius.circular(12),
                              ),
                            ),
                            hintText: 'Description',
                            contentPadding: EdgeInsets.all(16),
                          ),
                        ),
                      )
                      : Container(
                        padding: const EdgeInsets.all(16),
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          border: Border.all(color: const Color(0xFF347928)),
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.grey.withOpacity(0.3),
                              spreadRadius: 1,
                              blurRadius: 4,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Text(
                          tip.description,
                          style: const TextStyle(fontSize: 16),
                          textAlign: TextAlign.justify,
                        ),
                      ),
                  const SizedBox(height: 24),

                  // === MEDIA SECTION ===
                  if (_isEditing) ...[
                    const Text(
                      'Media',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton.icon(
                            icon: const Icon(Icons.photo),
                            label: const Text('Add Images'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF347928),
                            ),
                            onPressed: () async {
                              final pickedFiles = await ImagePicker()
                                  .pickMultiImage(
                                    maxWidth: 1200,
                                    maxHeight: 1200,
                                    imageQuality: 90,
                                  );

                              if (pickedFiles.isNotEmpty) {
                                setState(() {
                                  for (var file in pickedFiles) {
                                    _selectedMediaFiles.add(File(file.path));
                                  }
                                });
                              }
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: ElevatedButton.icon(
                            icon: const Icon(Icons.video_library),
                            label: const Text('Add Videos'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF347928),
                            ),
                            onPressed: () async {
                              final pickedFile = await ImagePicker().pickVideo(
                                source: ImageSource.gallery,
                              );

                              if (pickedFile != null) {
                                setState(() {
                                  _selectedMediaFiles.add(
                                    File(pickedFile.path),
                                  );
                                });
                              }
                            },
                          ),
                        ),
                      ],
                    ),
                  ],

                  // Show selected media files preview
                  if (_selectedMediaFiles.isNotEmpty)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 16),
                        Text(
                          'New Media to Add (${_selectedMediaFiles.length} file${_selectedMediaFiles.length > 1 ? 's' : ''})',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF347928),
                          ),
                        ),
                        const SizedBox(height: 8),
                        GridView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 2,
                                childAspectRatio: 1.0,
                                crossAxisSpacing: 10,
                                mainAxisSpacing: 10,
                              ),
                          itemCount: _selectedMediaFiles.length,
                          itemBuilder: (context, index) {
                            final file = _selectedMediaFiles[index];
                            final isVideo =
                                file.path.toLowerCase().endsWith('.mp4') ||
                                file.path.toLowerCase().endsWith('.mov') ||
                                file.path.toLowerCase().endsWith('.avi');

                            return Stack(
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child:
                                      isVideo
                                          ? Container(
                                            color: Colors.grey[300],
                                            child: const Center(
                                              child: Icon(
                                                Icons.videocam,
                                                size: 50,
                                              ),
                                            ),
                                          )
                                          : Image.file(
                                            file,
                                            width: double.infinity,
                                            height: double.infinity,
                                            fit: BoxFit.cover,
                                          ),
                                ),
                                Positioned(
                                  top: 5,
                                  right: 5,
                                  child: Container(
                                    decoration: BoxDecoration(
                                      color: Colors.black.withOpacity(0.6),
                                      shape: BoxShape.circle,
                                    ),
                                    child: IconButton(
                                      icon: const Icon(
                                        Icons.close,
                                        color: Colors.white,
                                        size: 20,
                                      ),
                                      padding: EdgeInsets.zero,
                                      onPressed: () {
                                        setState(() {
                                          _selectedMediaFiles.removeAt(index);
                                        });
                                      },
                                    ),
                                  ),
                                ),
                                if (isVideo)
                                  Positioned(
                                    bottom: 5,
                                    left: 5,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.black.withOpacity(0.6),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: const Text(
                                        'Video',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 10,
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            );
                          },
                        ),
                      ],
                    ),

                  // Display existing media in editing mode - ALWAYS show if there's existing media
                  if (tip.allMedia != null &&
                      tip.allMedia!.isNotEmpty &&
                      _isEditing)
                    Padding(
                      padding: const EdgeInsets.only(top: 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _selectedMediaFiles.isNotEmpty
                                ? 'Current Media (${_selectedMediaFiles.length} new file${_selectedMediaFiles.length > 1 ? 's' : ''} will be added below)'
                                : 'Current Media',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF347928),
                            ),
                          ),
                          const SizedBox(height: 8),
                          // Grid of media items with deletion controls
                          GridView.builder(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            gridDelegate:
                                const SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: 2,
                                  childAspectRatio:
                                      1.0, // 1:1 aspect ratio for better display
                                  crossAxisSpacing: 10,
                                  mainAxisSpacing: 10,
                                ),
                            itemCount:
                                tip.allMedia!
                                    .where(
                                      (media) =>
                                          !_pendingDeletions.contains(media.id),
                                    )
                                    .length,
                            itemBuilder: (context, index) {
                              final media =
                                  tip.allMedia!
                                      .where(
                                        (media) =>
                                            !_pendingDeletions.contains(
                                              media.id,
                                            ),
                                      )
                                      .toList()[index];
                              final fileUrl =
                                  '$baseUrl/back/assets/${media.filePath}';

                              return Stack(
                                children: [
                                  // Media content (image or video) - made tappable
                                  GestureDetector(
                                    onTap: () {
                                      // Show full screen view when tapped
                                      if (media.fileType == 'video') {
                                        _showVideoZoom(media.filePath);
                                      } else {
                                        _showImageZoom(fileUrl);
                                      }
                                    },
                                    child: Container(
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(
                                          color: Colors.grey[300]!,
                                        ),
                                      ),
                                      clipBehavior: Clip.antiAlias,
                                      child:
                                          media.fileType == 'video'
                                              ? _buildVideoThumbnail(fileUrl)
                                              : Image.network(
                                                fileUrl,
                                                fit: BoxFit.cover,
                                                width: double.infinity,
                                                loadingBuilder: (
                                                  context,
                                                  child,
                                                  loadingProgress,
                                                ) {
                                                  if (loadingProgress == null)
                                                    return child;
                                                  return Center(
                                                    child: CircularProgressIndicator(
                                                      value:
                                                          loadingProgress
                                                                      .expectedTotalBytes !=
                                                                  null
                                                              ? loadingProgress
                                                                      .cumulativeBytesLoaded /
                                                                  loadingProgress
                                                                      .expectedTotalBytes!
                                                              : null,
                                                    ),
                                                  );
                                                },
                                                errorBuilder: (
                                                  context,
                                                  error,
                                                  stackTrace,
                                                ) {
                                                  return Container(
                                                    color: Colors.grey[200],
                                                    child: const Icon(
                                                      Icons.broken_image,
                                                      size: 40,
                                                    ),
                                                  );
                                                },
                                              ),
                                    ),
                                  ),

                                  // Delete button overlay
                                  Positioned(
                                    top: 5,
                                    right: 5,
                                    child: Container(
                                      width: 36,
                                      height: 36,
                                      decoration: BoxDecoration(
                                        color: Colors.black.withOpacity(0.6),
                                        shape: BoxShape.circle,
                                      ),
                                      child: IconButton(
                                        icon: Icon(
                                          _pendingDeletions.contains(media.id)
                                              ? Icons.restore_from_trash
                                              : Icons.delete,
                                          color: Colors.white,
                                          size: 20,
                                        ),
                                        padding: EdgeInsets.zero,
                                        onPressed:
                                            () =>
                                                _markMediaForDeletion(media.id),
                                        tooltip:
                                            _pendingDeletions.contains(media.id)
                                                ? 'Restore media'
                                                : 'Mark for deletion',
                                      ),
                                    ),
                                  ),

                                  // Video indicator if it's a video
                                  if (media.fileType == 'video')
                                    Positioned(
                                      bottom: 5,
                                      left: 5,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.black.withOpacity(0.6),
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                        ),
                                        child: const Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              Icons.videocam,
                                              color: Colors.white,
                                              size: 16,
                                            ),
                                            SizedBox(width: 4),
                                            Text(
                                              'Video',
                                              style: TextStyle(
                                                color: Colors.white,
                                                fontSize: 12,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                ],
                              );
                            },
                          ),

                          // Show deleted items section if there are any marked for deletion
                          if (_pendingDeletions.isNotEmpty) ...[
                            const SizedBox(height: 16),
                            const Text(
                              'Marked for Deletion',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: Colors.red,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children:
                                  tip.allMedia!
                                      .where(
                                        (media) => _pendingDeletions.contains(
                                          media.id,
                                        ),
                                      )
                                      .map((media) {
                                        return ActionChip(
                                          backgroundColor: Colors.red[100],
                                          avatar: Icon(
                                            media.fileType == 'video'
                                                ? Icons.videocam
                                                : Icons.image,
                                            color: Colors.red[700],
                                            size: 16,
                                          ),
                                          label: Text(
                                            media.fileType == 'video'
                                                ? 'Video'
                                                : 'Image',
                                            style: TextStyle(
                                              color: Colors.red[700],
                                            ),
                                          ),
                                          onPressed:
                                              () => _markMediaForDeletion(
                                                media.id,
                                              ),
                                        );
                                      })
                                      .toList(),
                            ),
                            const Padding(
                              padding: EdgeInsets.only(top: 8),
                              child: Text(
                                'Note: Deletion will only occur when you click SAVE',
                                style: TextStyle(
                                  fontStyle: FontStyle.italic,
                                  fontSize: 12,
                                  color: Colors.grey,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),

                  // Display media gallery in view mode
                  if (tip.allMedia != null &&
                      tip.allMedia!.isNotEmpty &&
                      !_isEditing) ...[
                    const Text(
                      'Media Gallery',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    // Using the new MediaCollageView for display
                    MediaCollageView(
                      mediaItems: tip.allMedia!,
                      baseUrl: baseUrl,
                      videoControllers: _videoControllers,
                      videoInitializedStates: _videoInitializedStates,
                    ),
                  ],

                  if (_isEditing ||
                      (tip.link != null && tip.link!.trim().isNotEmpty)) ...[
                    const SizedBox(height: 24),
                    const Text(
                      'External Link',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    _isEditing
                        ? Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.grey.withOpacity(0.3),
                                spreadRadius: 1,
                                blurRadius: 4,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: TextFormField(
                            controller: _linkController,
                            decoration: const InputDecoration(
                              filled: true,
                              fillColor: Colors.white,
                              border: OutlineInputBorder(
                                borderSide: BorderSide(
                                  color: Color(0xFF347928),
                                ),
                                borderRadius: BorderRadius.all(
                                  Radius.circular(12),
                                ),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderSide: BorderSide(
                                  color: Color(0xFF347928),
                                ),
                                borderRadius: BorderRadius.all(
                                  Radius.circular(12),
                                ),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderSide: BorderSide(
                                  color: Color(0xFF347928),
                                  width: 2,
                                ),
                                borderRadius: BorderRadius.all(
                                  Radius.circular(12),
                                ),
                              ),
                              hintText: 'Link URL (optional)',
                              contentPadding: EdgeInsets.all(16),
                            ),
                          ),
                        )
                        : (tip.link != null && tip.link!.trim().isNotEmpty)
                        ? Container(
                          padding: const EdgeInsets.all(16),
                          width: double.infinity,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            border: Border.all(color: const Color(0xFF347928)),
                            borderRadius: BorderRadius.circular(12),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.grey.withOpacity(0.3),
                                spreadRadius: 1,
                                blurRadius: 4,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: InkWell(
                            onTap: () async {
                              // Ensure the URL starts with a valid scheme
                              String urlString = tip.link!;
                              if (!urlString.startsWith('http://') &&
                                  !urlString.startsWith('https://')) {
                                urlString = 'https://$urlString';
                              }

                              try {
                                final url = Uri.parse(urlString);
                                final launchMode =
                                    Platform.isAndroid || Platform.isIOS
                                        ? LaunchMode.externalApplication
                                        : LaunchMode.platformDefault;

                                final launched = await launchUrl(
                                  url,
                                  mode: launchMode,
                                );
                                if (!launched && mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        'Could not open link: $urlString',
                                      ),
                                    ),
                                  );
                                }
                              } catch (e) {
                                if (mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text('Invalid URL: $urlString'),
                                    ),
                                  );
                                }
                              }
                            },
                            child: Text(
                              tip.link!,
                              style: const TextStyle(
                                color: Colors.blue,
                                decoration: TextDecoration.underline,
                                fontSize: 16,
                              ),
                            ),
                          ),
                        )
                        : const SizedBox.shrink(),
                  ],

                  // Add upload and edit dates at the bottom with a divider
                  const SizedBox(height: 40),
                  Divider(height: 1, thickness: 1, color: Colors.grey[400]),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Uploaded on: ${_formatDate(tip.createdAt)}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF347928),
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                      Text(
                        'Last edited: ${_formatDate(tip.updatedAt)}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF347928),
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Show image zoom popup
  // ignore: unused_element
  void _showImageZoom(String imageUrl) {
    showDialog(
      context: context,
      builder:
          (context) => Dialog.fullscreen(
            backgroundColor: Colors.black87,
            child: Stack(
              children: [
                // Zoomable image
                Center(
                  child: InteractiveViewer(
                    panEnabled: true,
                    minScale: 0.5,
                    maxScale: 4.0,
                    child: Image.network(
                      imageUrl,
                      fit: BoxFit.contain,
                      loadingBuilder: (context, child, loadingProgress) {
                        if (loadingProgress == null) return child;
                        return Center(
                          child: CircularProgressIndicator(
                            value:
                                loadingProgress.expectedTotalBytes != null
                                    ? loadingProgress.cumulativeBytesLoaded /
                                        loadingProgress.expectedTotalBytes!
                                    : null,
                            color: const Color(0xFF347928),
                          ),
                        );
                      },
                      errorBuilder: (context, error, stackTrace) {
                        return const Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.broken_image,
                                size: 64,
                                color: Colors.white,
                              ),
                              SizedBox(height: 16),
                              Text(
                                'Failed to load image',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 16,
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ),
                // Close button
                Positioned(
                  top: 40,
                  right: 20,
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.7),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: IconButton(
                      icon: const Icon(
                        Icons.close,
                        color: Colors.white,
                        size: 30,
                      ),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ),
                ),
              ],
            ),
          ),
    );
  }

  // Show video zoom popup
  // ignore: unused_element
  void _showVideoZoom(String videoPath) {
    // We pass the video path here, not the full URL
    // The VideoZoomDialog will construct the full URL internally
    showDialog(
      context: context,
      builder:
          (context) => _VideoZoomDialog(
            videoUrl: videoPath, // This is just the path, not the full URL
            baseUrl: baseUrl,
          ),
    );
  }

  // Mark media item for deletion (will be deleted on save)
  // Build a video thumbnail widget
  Widget _buildVideoThumbnail(String videoUrl) {
    if (_videoControllers.containsKey(videoUrl) &&
        _videoInitializedStates[videoUrl] == true) {
      return Stack(
        alignment: Alignment.center,
        children: [
          // VideoPlayer shows the first frame as thumbnail when not playing
          VideoPlayer(_videoControllers[videoUrl]!),
          // Play icon overlay
          Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              color: Colors.black.withOpacity(0.5),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.play_arrow, color: Colors.white, size: 30),
          ),
        ],
      );
    } else {
      return Container(
        color: Colors.black,
        child: const Center(
          child: CircularProgressIndicator(color: Colors.white),
        ),
      );
    }
  }

  void _markMediaForDeletion(int mediaId) {
    setState(() {
      // Toggle deletion state - if already marked for deletion, unmark it
      if (_pendingDeletions.contains(mediaId)) {
        _pendingDeletions.remove(mediaId);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Media restored and will not be deleted'),
          ),
        );
      } else {
        // Mark for deletion
        _pendingDeletions.add(mediaId);

        // Show confirmation
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text(
              'Media marked for deletion. Click SAVE to apply changes.',
            ),
            action: SnackBarAction(
              label: 'Undo',
              onPressed: () {
                setState(() {
                  _pendingDeletions.remove(mediaId);
                });
              },
            ),
          ),
        );
      }
    });
  }

  // Actually delete media items that were marked for deletion
  // ignore: unused_element
  Future<void> _processMediaDeletions() async {
    if (_pendingDeletions.isEmpty) {
      return;
    }

    try {
      final url = Uri.parse(
        '$baseUrl/back/api/tips/${widget.tip.id}/delete-media',
      );
      final response = await http.post(
        url,
        headers: {
          'Content-Type': 'application/x-www-form-urlencoded',
          if (MySQLAuthService.sessionCookie != null)
            'Cookie': MySQLAuthService.sessionCookie!,
        },
        body: {
          'media_ids': _pendingDeletions.join(','),
          'delete_only_specific_media':
              'true', // Flag to only delete specific media
        },
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        debugPrint('Delete media response: ${response.body}');
        if (data['success'] == true) {
          debugPrint(
            'Successfully deleted media items: ${_pendingDeletions.join(', ')}',
          );
          _pendingDeletions.clear();
          _refreshTipData();
        } else {
          debugPrint('Failed to delete media: ${data['message']}');
        }
      } else {
        debugPrint('Error deleting media: HTTP ${response.statusCode}');
      }
    } catch (e) {
      debugPrint('Exception deleting media: $e');
    }
  }
}

// Video player dialog
class _VideoZoomDialog extends StatefulWidget {
  final String videoUrl;
  final String baseUrl;

  const _VideoZoomDialog({required this.videoUrl, required this.baseUrl});

  @override
  // ignore: library_private_types_in_public_api
  _VideoZoomDialogState createState() => _VideoZoomDialogState();
}

class _VideoZoomDialogState extends State<_VideoZoomDialog> {
  late VideoPlayerController _controller;
  bool _initialized = false;
  bool _controlsVisible = true;

  @override
  void initState() {
    super.initState();
    // Correctly construct the full video URL with the base URL
    final fullVideoUrl = '${widget.baseUrl}/back/assets/${widget.videoUrl}';
    print('Loading video from: $fullVideoUrl');
    _controller = VideoPlayerController.network(fullVideoUrl);
    _initializeVideo();
  }

  Future<void> _initializeVideo() async {
    try {
      debugPrint(
        'Initializing video dialog controller for: ${_controller.dataSource}',
      );
      await _controller.initialize();
      await _controller.setLooping(true);
      await _controller.play();
      setState(() {
        _initialized = true;
      });
      debugPrint('Video dialog initialized successfully');

      // Auto-hide controls after a delay
      Future.delayed(const Duration(seconds: 3), () {
        if (mounted) {
          setState(() {
            _controlsVisible = false;
          });
        }
      });
    } catch (e) {
      debugPrint('Error initializing video in dialog: $e');
      // Show error to user
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading video: ${e.toString()}')),
        );
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog.fullscreen(
      backgroundColor: Colors.black,
      child: SafeArea(
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Video player centered without stretching
            if (_initialized)
              Center(
                child: AspectRatio(
                  aspectRatio: _controller.value.aspectRatio,
                  child: VideoPlayer(_controller),
                ),
              )
            else
              const Center(
                child: CircularProgressIndicator(color: Colors.white),
              ),

            // Tap area for showing/hiding controls
            Positioned.fill(
              child: GestureDetector(
                onTap: () {
                  setState(() {
                    _controlsVisible = !_controlsVisible;
                    if (_controlsVisible) {
                      // Auto-hide controls after delay
                      Future.delayed(const Duration(seconds: 3), () {
                        if (mounted && _controller.value.isPlaying) {
                          setState(() {
                            _controlsVisible = false;
                          });
                        }
                      });
                    }
                  });
                },
              ),
            ),

            // Play/pause button (always centered)
            if (_initialized && _controlsVisible)
              Center(
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.5),
                    shape: BoxShape.circle,
                  ),
                  child: IconButton(
                    iconSize: 50,
                    icon: Icon(
                      _controller.value.isPlaying
                          ? Icons.pause
                          : Icons.play_arrow,
                      color: Colors.white,
                    ),
                    onPressed: () {
                      setState(() {
                        if (_controller.value.isPlaying) {
                          _controller.pause();
                        } else {
                          _controller.play();
                          // Auto-hide controls when playing starts
                          Future.delayed(const Duration(seconds: 2), () {
                            if (mounted && _controller.value.isPlaying) {
                              setState(() {
                                _controlsVisible = false;
                              });
                            }
                          });
                        }
                      });
                    },
                  ),
                ),
              ),

            // Close button (top-right)
            if (_controlsVisible)
              Positioned(
                top: 16,
                right: 16,
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.5),
                    shape: BoxShape.circle,
                  ),
                  child: IconButton(
                    icon: const Icon(Icons.close, color: Colors.white),
                    onPressed: () {
                      Navigator.of(context).pop();
                    },
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
