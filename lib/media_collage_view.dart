import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import 'admin/admin_tips.dart';

/// A widget that displays media in a grid layout.
/// Media items are tappable to show them in full screen mode.
class MediaCollageView extends StatefulWidget {
  final List<TipMedia> mediaItems; // List of TipMedia objects
  final String baseUrl; // Base URL for network images
  final Map<String, VideoPlayerController> videoControllers;
  final Map<String, bool> videoInitializedStates;
  final Function(String)? onImageTap; // Callback for image tap with file path
  final Function(String)? onVideoTap; // Callback for video tap with file path

  const MediaCollageView({
    Key? key,
    required this.mediaItems,
    required this.baseUrl,
    required this.videoControllers,
    required this.videoInitializedStates,
    this.onImageTap,
    this.onVideoTap,
  }) : super(key: key);

  @override
  State<MediaCollageView> createState() => _MediaCollageViewState();
}

class _MediaCollageViewState extends State<MediaCollageView> {
  @override
  Widget build(BuildContext context) {
    if (widget.mediaItems.isEmpty) {
      return const SizedBox.shrink();
    }

    // Use a grid layout for all media items
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3,
          crossAxisSpacing: 8,
          mainAxisSpacing: 8,
        ),
        itemCount: widget.mediaItems.length,
        itemBuilder: (context, index) {
          final media = widget.mediaItems[index];
          final filePath = media.filePath;
          final fileUrl = '${widget.baseUrl}/back/assets/$filePath';
          final encodedUrl = Uri.encodeFull(fileUrl);

          // Handle video files
          if (media.fileType == 'video') {
            return GestureDetector(
              onTap: () {
                if (widget.onVideoTap != null) {
                  widget.onVideoTap!(media.filePath);
                } else {
                  _openGalleryView(index);
                }
              },
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.black,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: _buildVideoThumbnail(encodedUrl),
                  ),
                  // Video indicator overlay
                  Positioned(
                    top: 8,
                    right: 8,
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: Colors.black54,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: const Icon(
                        Icons.play_arrow,
                        color: Colors.white,
                        size: 16,
                      ),
                    ),
                  ),
                ],
              ),
            );
          }

          // Handle image files
          return GestureDetector(
            onTap: () {
              if (widget.onImageTap != null) {
                widget.onImageTap!(media.filePath);
              } else {
                _openGalleryView(index);
              }
            },
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.network(
                Uri.encodeFull(fileUrl),
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) {
                  return Container(
                    color: Colors.grey[300],
                    child: const Center(
                      child: Icon(
                        Icons.error_outline,
                        color: Colors.red,
                      ),
                    ),
                  );
                },
                loadingBuilder: (context, child, loadingProgress) {
                  if (loadingProgress == null) return child;
                  return Container(
                    color: Colors.grey[200],
                    child: Center(
                      child: CircularProgressIndicator(
                        value: loadingProgress.expectedTotalBytes != null
                            ? loadingProgress.cumulativeBytesLoaded /
                                loadingProgress.expectedTotalBytes!
                            : null,
                      ),
                    ),
                  );
                },
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildVideoThumbnail(String fileUrl) {
    final encodedUrl = Uri.encodeFull(fileUrl);
    return widget.videoInitializedStates[encodedUrl] == true &&
            widget.videoControllers[encodedUrl] != null
        ? AspectRatio(
            // Use the actual video aspect ratio but constrain to reasonable values
            aspectRatio: _constrainAspectRatio(widget.videoControllers[encodedUrl]!.value.aspectRatio),
            child: VideoPlayer(widget.videoControllers[encodedUrl]!),
          )
        : Container(
            color: Colors.grey[300],
            child: const Center(
              child: CircularProgressIndicator(),
            ),
          );
  }

  // Ensure aspect ratio is within reasonable bounds
  double _constrainAspectRatio(double aspectRatio) {
    // For portrait videos (height > width), we get values < 1.0
    // For landscape videos (width > height), we get values > 1.0
    
    // If it's an extreme value, default to 16:9
    if (aspectRatio.isNaN || aspectRatio <= 0.1 || aspectRatio > 10.0) {
      return 16.0 / 9.0; // Default to standard 16:9
    }
    
    // For portrait videos, use inverse to maintain correct display
    if (aspectRatio < 0.5) {
      return 9.0 / 16.0; // Portrait orientation
    }
    
    return aspectRatio;
  }

  void _openGalleryView(int initialIndex) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => FullscreenMediaGallery(
          mediaItems: widget.mediaItems,
          baseUrl: widget.baseUrl,
          initialIndex: initialIndex,
          videoControllers: widget.videoControllers,
          videoInitializedStates: widget.videoInitializedStates,
        ),
      ),
    );
  }
}

class FullscreenMediaGallery extends StatefulWidget {
  final List<TipMedia> mediaItems;
  final String baseUrl;
  final int initialIndex;
  final Map<String, VideoPlayerController> videoControllers;
  final Map<String, bool> videoInitializedStates;

  const FullscreenMediaGallery({
    Key? key,
    required this.mediaItems,
    required this.baseUrl,
    required this.initialIndex,
    required this.videoControllers,
    required this.videoInitializedStates,
  }) : super(key: key);

  @override
  State<FullscreenMediaGallery> createState() => _FullscreenMediaGalleryState();
}

class _FullscreenMediaGalleryState extends State<FullscreenMediaGallery> {
  late PageController _pageController;
  late int _currentIndex;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _pageController = PageController(initialPage: _currentIndex);
  }
  
  // Ensure aspect ratio is within reasonable bounds
  double _constrainAspectRatio(double aspectRatio) {
    // For portrait videos (height > width), we get values < 1.0
    // For landscape videos (width > height), we get values > 1.0
    
    // If it's an extreme value, default to 16:9
    if (aspectRatio.isNaN || aspectRatio <= 0.1 || aspectRatio > 10.0) {
      return 16.0 / 9.0; // Default to standard 16:9
    }
    
    // For portrait videos, use inverse to maintain correct display
    if (aspectRatio < 0.5) {
      return 9.0 / 16.0; // Portrait orientation
    }
    
    return aspectRatio;
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text(
          '${_currentIndex + 1} / ${widget.mediaItems.length}',
          style: const TextStyle(color: Colors.white),
        ),
      ),
      body: PageView.builder(
        controller: _pageController,
        onPageChanged: (index) {
          setState(() {
            _currentIndex = index;
          });
        },
        itemCount: widget.mediaItems.length,
        itemBuilder: (context, index) {
          final media = widget.mediaItems[index];
          final filePath = media.filePath;
          final fileUrl = '${widget.baseUrl}/back/assets/$filePath';
          final encodedUrl = Uri.encodeFull(fileUrl);

          if (media.fileType == 'video') {
            // Video display
            if (widget.videoInitializedStates[encodedUrl] == true &&
                widget.videoControllers[encodedUrl] != null) {
              return Center(
                child: AspectRatio(
                  aspectRatio: _constrainAspectRatio(widget.videoControllers[encodedUrl]!.value.aspectRatio),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      VideoPlayer(widget.videoControllers[encodedUrl]!),
                      GestureDetector(
                        onTap: () {
                          if (widget.videoControllers[encodedUrl]!.value.isPlaying) {
                            widget.videoControllers[encodedUrl]!.pause();
                          } else {
                            widget.videoControllers[encodedUrl]!.play();
                          }
                          setState(() {});
                        },
                        child: Container(
                          color: Colors.transparent,
                          child: Center(
                            child: Icon(
                              widget.videoControllers[encodedUrl]!.value.isPlaying
                                  ? Icons.pause_circle_outline
                                  : Icons.play_circle_outline,
                              size: 80,
                              color: Colors.white.withOpacity(0.7),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            } else {
              return const Center(child: CircularProgressIndicator(color: Colors.white));
            }
          } else {
            // Image display with zoom
            return InteractiveViewer(
              panEnabled: true,
              boundaryMargin: const EdgeInsets.all(80),
              minScale: 0.5,
              maxScale: 4,
              child: Center(
                child: Image.network(
                  encodedUrl,
                  fit: BoxFit.contain,
                  errorBuilder: (context, error, stackTrace) {
                    return Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.error_outline, color: Colors.red, size: 60),
                        const SizedBox(height: 16),
                        Text('Error loading image: $error', style: const TextStyle(color: Colors.white)),
                      ],
                    );
                  },
                  loadingBuilder: (context, child, loadingProgress) {
                    if (loadingProgress == null) return child;
                    return Center(
                      child: CircularProgressIndicator(
                        value: loadingProgress.expectedTotalBytes != null
                            ? loadingProgress.cumulativeBytesLoaded /
                                loadingProgress.expectedTotalBytes!
                            : null,
                        color: Colors.white,
                      ),
                    );
                  },
                ),
              ),
            );
          }
        },
      ),
    );
  }
}