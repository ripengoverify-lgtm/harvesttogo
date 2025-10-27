import 'dart:io';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import 'package:url_launcher/url_launcher.dart';
import '../admin/admin_tips.dart';
import '../media_collage_view.dart';

class TipDetailsPage extends StatefulWidget {
  final Tip tip;

  const TipDetailsPage({Key? key, required this.tip}) : super(key: key);

  @override
  State<TipDetailsPage> createState() => _TipDetailsPageState();
}

class _TipDetailsPageState extends State<TipDetailsPage> {
  final Map<String, VideoPlayerController> _videoControllers = {};
  final Map<String, bool> _videoInitializedStates = {};

  // Get baseUrl for the current platform
  String get baseUrl {
    return 'https://harvesttogo.is-great.org';
  }

  @override
  void initState() {
    super.initState();
    _initializeVideos();
  }

  void _initializeVideos() {
    if (widget.tip.allMedia != null) {
      for (var media in widget.tip.allMedia!) {
        if (media.fileType == 'video') {
          _initializeVideoController(media.filePath);
        }
      }
    }
  }

  Future<void> _initializeVideoController(String filePath) async {
    final fileUrl = '$baseUrl/back/assets/$filePath';
    final encodedUrl = Uri.encodeFull(fileUrl);
    
    if (_videoControllers.containsKey(encodedUrl)) {
      return; // Already initialized
    }

    try {
      final controller = VideoPlayerController.network(encodedUrl);
      _videoControllers[encodedUrl] = controller;
      _videoInitializedStates[encodedUrl] = false;

      await controller.initialize();
      
      if (mounted) {
        setState(() {
          _videoInitializedStates[encodedUrl] = true;
        });
      }
    } catch (e) {
      debugPrint('Error initializing video $filePath: $e');
    }
  }

  // Ensure aspect ratio is within reasonable bounds
  double _constrainAspectRatio(double aspectRatio) {
    // For portrait videos (height > width), we get values < 1.0
    // For landscape videos (width > height), we get values > 1.0
    
    // If it's an extreme value, default to 16:9
    if (aspectRatio.isNaN || aspectRatio <= 0.1 || aspectRatio > 10.0) {
      return 16.0 / 9.0; // Default to standard 16:9
    }
    
    // For portrait videos, use portrait aspect ratio
    if (aspectRatio < 0.5) {
      return 9.0 / 16.0; // Portrait orientation
    }
    
    return aspectRatio;
  }
  
  // Get color based on category name - using lighter colors for better readability on green background
  Color _getCategoryColor(String category) {
    final Map<String, Color> categoryColors = {
      'Banana': Colors.yellow[300]!,
      'Mango': Colors.amber[200]!,
      'Papaya': Colors.orange[200]!,
      'Ripe': Colors.yellow[200]!,
      'Unripe': Colors.lightGreen[200]!,
      'Rotten': Colors.orange[100]!,
      'Overripe': Colors.amber[100]!,
      'Nurture': Colors.lightGreen[200]!,
      'Tree': Colors.amber[100]!,
      'Fertilizer': Colors.yellow[200]!,
      'Insecticide': Colors.red[200]!,
      'Propagation': Colors.lightGreen[200]!,
      'Soil': Colors.orange[100]!,
      'Watering': Colors.lightBlue[200]!,
      'Pest Control': Colors.red[100]!,
      'Pruning': Colors.cyan[100]!,
      'Pollination': Colors.yellow[100]!,
      'Harvesting': Colors.pink[100]!,
      'Storage': Colors.purple[100]!,
      'Planting': Colors.lime[100]!,
      'Quality': Colors.lightBlue[100]!,
    };
    
    return categoryColors[category] ?? Colors.white;
  }

  void _onImageTap(String filePath) {
    // Handle image tap - could open a full-screen view
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => FullscreenMediaGallery(
          mediaItems: widget.tip.allMedia ?? [],
          baseUrl: baseUrl,
          initialIndex: widget.tip.allMedia?.indexWhere((m) => m.filePath == filePath) ?? 0,
          videoControllers: _videoControllers,
          videoInitializedStates: _videoInitializedStates,
        ),
      ),
    );
  }

  void _onVideoTap(String filePath) {
    final fileUrl = '$baseUrl/back/assets/$filePath';
    final encodedUrl = Uri.encodeFull(fileUrl);
    
    if (_videoInitializedStates[encodedUrl] == true && _videoControllers[encodedUrl] != null) {
      if (_videoControllers[encodedUrl]!.value.isPlaying) {
        _videoControllers[encodedUrl]!.pause();
      } else {
        _videoControllers[encodedUrl]!.play();
      }
      setState(() {});
    }
    
    // Also open full screen view
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => FullscreenMediaGallery(
          mediaItems: widget.tip.allMedia ?? [],
          baseUrl: baseUrl,
          initialIndex: widget.tip.allMedia?.indexWhere((m) => m.filePath == filePath) ?? 0,
          videoControllers: _videoControllers,
          videoInitializedStates: _videoInitializedStates,
        ),
      ),
    );
  }

  @override
  void dispose() {
    // Dispose all video controllers
    for (final controller in _videoControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tip = widget.tip;
    
    // Filter out deleted media
    var visibleMedia = widget.tip.allMedia ?? [];
        
    return Scaffold(
      backgroundColor: const Color(0xFFFFFBE6),
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(0),
        child: AppBar(
          backgroundColor: const Color(0xFF347928),
          elevation: 0,
        ),
      ),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Custom Header section with back button in same row as title
            Container(
              padding: const EdgeInsets.symmetric(vertical: 18.0, horizontal: 16.0),
              decoration: const BoxDecoration(
                color: Color(0xFF347928),
                borderRadius: BorderRadius.zero,
              ),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(
                      Icons.arrow_back,
                      color: Color(0xFFFCCD2A),
                    ),
                    onPressed: () => Navigator.pop(context),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Tip Details',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFFFCCD2A),
                        shadows: [
                          Shadow(
                            offset: Offset(0, 2),
                            blurRadius: 3,
                            color: Colors.black54,
                          ),
                        ],
                      ),
                      textAlign: TextAlign.left,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
            
            // Title and Author section
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
              decoration: const BoxDecoration(
                color: Color(0xFF347928),
                // No rounded edges - use BorderRadius.zero for clean edges
                borderRadius: BorderRadius.zero,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Title - yellow and bold with proper font size
                  Text(
                    tip.title,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFFFCCD2A),
                      height: 1.2,
                    ),
                  ),
                  const SizedBox(height: 6),
                  
                  // Author name - yellow but not bold, smaller font
                  Text(
                    'By: ${tip.authorName}',
                    style: const TextStyle(
                      fontSize: 14,
                      color: Color(0xFFFCCD2A),
                      height: 1.2,
                    ),
                  ),
                  
                  const SizedBox(height: 15),
                  
                  // Categories row with custom colors based on category
                  if (tip.categories.isNotEmpty)
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: tip.categories.map((category) {
                        // Get color based on category name or default to white
                        Color tagColor = _getCategoryColor(category.trim());
                        
                        return Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.9),
                            border: Border.all(color: tagColor, width: 1),
                            borderRadius: BorderRadius.circular(15),
                          ),
                          child: Text(
                            category.trim(),
                            style: TextStyle(
                              color: Colors.black87,
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                ],
              ),
            ),
            
            // Description container with styled background
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 15.0),
              child: Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(15),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF347928).withOpacity(0.2),
                      spreadRadius: 2,
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Description',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF347928),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      tip.description,
                      textAlign: TextAlign.justify,
                      style: const TextStyle(
                        fontSize: 16,
                        height: 1.5,
                        color: Colors.black87,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            
            // Media section with no container
            if (widget.tip.allMedia != null && widget.tip.allMedia!.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 10.0),
                child: MediaCollageView(
                  mediaItems: widget.tip.allMedia!,
                  baseUrl: baseUrl,
                  videoControllers: _videoControllers,
                  videoInitializedStates: _videoInitializedStates,
                  onImageTap: _onImageTap,
                  onVideoTap: _onVideoTap,
                ),
              ),
            
            // External link if available - with no container
            if (tip.link != null && tip.link!.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(left: 20.0, right: 20.0, top: 15.0, bottom: 5.0),
                child: GestureDetector(
                  onTap: () async {
                    try {
                      final url = Uri.parse(tip.link!);
                      if (await canLaunchUrl(url)) {
                        await launchUrl(url, mode: LaunchMode.externalApplication);
                      } else {
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Could not launch the link')),
                          );
                        }
                      }
                    } catch (e) {
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Error: $e')),
                        );
                      }
                    }
                  },
                  child: Row(
                    children: [
                      const Icon(Icons.link, color: Color(0xFF2E7D32)),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          tip.link!,
                          style: const TextStyle(
                            color: Color(0xFF2E7D32),
                            decoration: TextDecoration.underline,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const Icon(Icons.open_in_new, color: Color(0xFF2E7D32), size: 16),
                    ],
                  ),
                ),
              ),
            
            // Date information with just underline - responsive to screen size
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 15.0),
              child: Container(
                padding: const EdgeInsets.only(top: 10),
                decoration: const BoxDecoration(
                  border: Border(
                    top: BorderSide(color: Color(0xFF347928), width: 1),
                  ),
                ),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    // Determine if we need to stack the date info vertically based on width
                    final bool isNarrow = constraints.maxWidth < 350;
                    
                    if (isNarrow) {
                      // Stack vertically if screen is narrow
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.calendar_today, size: 12, color: Color(0xFF347928)),
                              const SizedBox(width: 4),
                              const Text(
                                'Created: ',
                                style: TextStyle(
                                  fontSize: 10,
                                  color: Color(0xFF347928),
                                ),
                              ),
                              Text(
                                _formatDate(tip.createdAt),
                                style: const TextStyle(
                                  fontSize: 10,
                                  color: Color(0xFF347928),
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 5),
                          Row(
                            children: [
                              const Icon(Icons.update, size: 12, color: Color(0xFF347928)),
                              const SizedBox(width: 4),
                              const Text(
                                'Updated: ',
                                style: TextStyle(
                                  fontSize: 10,
                                  color: Color(0xFF347928),
                                ),
                              ),
                              Text(
                                _formatDate(tip.updatedAt),
                                style: const TextStyle(
                                  fontSize: 10,
                                  color: Color(0xFF347928),
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ],
                      );
                    } else {
                      // Side by side if screen is wide enough
                      return Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.calendar_today, size: 12, color: Color(0xFF347928)),
                              const SizedBox(width: 4),
                              const Text(
                                'Created: ',
                                style: TextStyle(
                                  fontSize: 10,
                                  color: Color(0xFF347928),
                                ),
                              ),
                              Text(
                                _formatDate(tip.createdAt),
                                style: const TextStyle(
                                  fontSize: 10,
                                  color: Color(0xFF347928),
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                          Row(
                            children: [
                              const Icon(Icons.update, size: 12, color: Color(0xFF347928)),
                              const SizedBox(width: 4),
                              const Text(
                                'Updated: ',
                                style: TextStyle(
                                  fontSize: 10,
                                  color: Color(0xFF347928),
                                ),
                              ),
                              Text(
                                _formatDate(tip.updatedAt),
                                style: const TextStyle(
                                  fontSize: 10,
                                  color: Color(0xFF347928),
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ],
                      );
                    }
                  },
                ),
              ),
            ),
            
            const SizedBox(height: 10),
          ],
        ),
      ),
    );
  }


  String _formatDate(DateTime date) {
    final months = ['January', 'February', 'March', 'April', 'May', 'June', 
      'July', 'August', 'September', 'October', 'November', 'December'];
    return '${months[date.month - 1]} ${date.day}, ${date.year}';
  }
}