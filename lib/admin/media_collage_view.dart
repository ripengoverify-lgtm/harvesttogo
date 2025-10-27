import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import 'admin_tips.dart';

/// A widget that displays media in a grid layout.
/// Media items are tappable to show them in full screen mode.
class MediaCollageView extends StatefulWidget {
  final List<TipMedia> mediaItems; // List of TipMedia objects
  final String baseUrl; // Base URL for network images
  final Map<String, VideoPlayerController> videoControllers;
  final Map<String, bool> videoInitializedStates;

  const MediaCollageView({
    Key? key,
    required this.mediaItems,
    required this.baseUrl,
    required this.videoControllers,
    required this.videoInitializedStates,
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
          crossAxisCount: 2,
          childAspectRatio: 1.0, // 1:1 aspect ratio for better display
          crossAxisSpacing: 10,
          mainAxisSpacing: 10,
        ),
        itemCount: widget.mediaItems.length,
        itemBuilder: (context, index) {
          final media = widget.mediaItems[index];
          final fileUrl = '${widget.baseUrl}/back/assets/${media.filePath}';
          
          return GestureDetector(
            onTap: () => _openGalleryView(index),
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.grey[300]!),
              ),
              clipBehavior: Clip.antiAlias,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  // Media content
                  media.fileType == 'video'
                    ? _buildVideoThumbnail(fileUrl)
                    : Image.network(
                        fileUrl,
                        fit: BoxFit.cover,
                        width: double.infinity,
                        height: double.infinity,
                        loadingBuilder: (context, child, loadingProgress) {
                          if (loadingProgress == null) return child;
                          return Center(
                            child: CircularProgressIndicator(
                              value: loadingProgress.expectedTotalBytes != null
                                  ? loadingProgress.cumulativeBytesLoaded / loadingProgress.expectedTotalBytes!
                                  : null,
                            ),
                          );
                        },
                        errorBuilder: (context, error, stackTrace) {
                          return Container(
                            color: Colors.grey[300],
                            child: const Icon(Icons.broken_image, size: 40),
                          );
                        },
                      ),
                      
                  // Video indicator
                  if (media.fileType == 'video')
                    Positioned(
                      bottom: 5,
                      left: 5,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.black.withOpacity(0.6),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.videocam, color: Colors.white, size: 16),
                            SizedBox(width: 4),
                            Text('Video', style: TextStyle(color: Colors.white, fontSize: 12)),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildVideoThumbnail(String fileUrl) {
    return widget.videoInitializedStates[fileUrl] == true &&
            widget.videoControllers[fileUrl] != null
        ? Stack(
            fit: StackFit.expand,
            children: [
              VideoPlayer(widget.videoControllers[fileUrl]!),
              Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.center,
                    colors: [
                      Colors.black.withOpacity(0.7),
                      Colors.transparent
                    ],
                  ),
                ),
              ),
              Center(
                child: Icon(
                  Icons.play_circle_outline,
                  size: 40,
                  color: Colors.white.withOpacity(0.8),
                ),
              ),
            ],
          )
        : Container(
            color: Colors.black,
            child: Center(
              child: CircularProgressIndicator(
                color: Colors.white.withOpacity(0.8),
              ),
            ),
          );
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
    _pageController = PageController(initialPage: widget.initialIndex);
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
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text(
          '${_currentIndex + 1}/${widget.mediaItems.length}',
          style: const TextStyle(color: Colors.white),
        ),
      ),
      body: PageView.builder(
        controller: _pageController,
        itemCount: widget.mediaItems.length,
        onPageChanged: (index) {
          setState(() => _currentIndex = index);
        },
        itemBuilder: (context, index) {
          final media = widget.mediaItems[index];
          final fileUrl = '${widget.baseUrl}/back/assets/${media.filePath}';

          if (media.fileType == 'image') {
            return InteractiveViewer(
              minScale: 0.5,
              maxScale: 4.0,
              child: Center(
                child: Image.network(
                  fileUrl,
                  fit: BoxFit.contain,
                  loadingBuilder: (context, child, loadingProgress) {
                    if (loadingProgress == null) return child;
                    return Center(
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        value: loadingProgress.expectedTotalBytes != null
                            ? loadingProgress.cumulativeBytesLoaded /
                                loadingProgress.expectedTotalBytes!
                            : null,
                      ),
                    );
                  },
                  errorBuilder: (context, error, stackTrace) {
                    return const Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.broken_image, size: 64, color: Colors.white),
                          SizedBox(height: 16),
                          Text(
                            'Failed to load image',
                            style: TextStyle(color: Colors.white, fontSize: 16),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            );
          } else if (media.fileType == 'video') {
            if (widget.videoInitializedStates[fileUrl] == true &&
                widget.videoControllers[fileUrl] != null) {
              return GestureDetector(
                onTap: () {
                  final controller = widget.videoControllers[fileUrl]!;
                  if (controller.value.isPlaying) {
                    controller.pause();
                  } else {
                    controller.play();
                  }
                  setState(() {});
                },
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    VideoPlayer(widget.videoControllers[fileUrl]!),
                    if (!widget.videoControllers[fileUrl]!.value.isPlaying)
                      Container(
                        decoration: BoxDecoration(
                          color: Colors.black.withOpacity(0.5),
                          shape: BoxShape.circle,
                        ),
                        padding: const EdgeInsets.all(12),
                        child: const Icon(
                          Icons.play_arrow,
                          size: 64,
                          color: Colors.white,
                        ),
                      ),
                  ],
                ),
              );
            } else {
              return const Center(
                child: CircularProgressIndicator(color: Colors.white),
              );
            }
          } else {
            return const Center(
              child: Text(
                'Unsupported media type',
                style: TextStyle(color: Colors.white, fontSize: 18),
              ),
            );
          }
        },
      ),
    );
  }
}