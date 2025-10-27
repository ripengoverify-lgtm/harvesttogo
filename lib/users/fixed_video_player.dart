import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

// Fixed implementations for video handling components
// Use these classes in your main file by importing this file

// Export the classes for use in other files
export 'fixed_video_player.dart' show VideoThumbnail, FullscreenVideoPlayer;

class VideoThumbnail extends StatelessWidget {
  final String videoUrl;
  
  const VideoThumbnail({Key? key, required this.videoUrl}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        // Dimmed background
        Container(color: Colors.black.withOpacity(0.7)),
        
        // Video icon
        const Center(
          child: Icon(
            Icons.play_circle_filled,
            color: Colors.white,
            size: 40,
          ),
        ),
        
        // Video label at bottom
        Positioned(
          bottom: 0,
          left: 0,
          right: 0,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 4),
            color: Colors.black.withOpacity(0.5),
            child: const Text(
              'VIDEO',
              style: TextStyle(color: Colors.white, fontSize: 10),
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ],
    );
  }
}

class FullscreenVideoPlayer extends StatefulWidget {
  final String videoUrl;
  
  const FullscreenVideoPlayer({Key? key, required this.videoUrl}) : super(key: key);
  
  @override
  FullscreenVideoPlayerState createState() => FullscreenVideoPlayerState();
}

class FullscreenVideoPlayerState extends State<FullscreenVideoPlayer> {
  late VideoPlayerController _controller;
  bool _isInitialized = false;
  bool _showControls = true;
  bool _hasError = false;
  String _errorMessage = '';
  
  @override
  void initState() {
    super.initState();
    initVideoPlayer();
  }
  
  void initVideoPlayer() {
    String videoUrl = widget.videoUrl;
    
    // Check if URL ends with a recognized video format, otherwise try to append a common format
    if (!videoUrl.toLowerCase().endsWith('.mp4') && 
        !videoUrl.toLowerCase().endsWith('.mov') &&
        !videoUrl.toLowerCase().endsWith('.avi') &&
        !videoUrl.toLowerCase().endsWith('.webm')) {
      debugPrint('URL does not have a recognized video extension, might cause issues: $videoUrl');
    }
    
    debugPrint('Initializing video player with URL: $videoUrl');
    
    _controller = VideoPlayerController.network(videoUrl)
      ..initialize().then((_) {
        if (mounted) {
          debugPrint('Video initialized successfully. Duration: ${_controller.value.duration}');
          setState(() {
            _isInitialized = true;
            _controller.play(); // Auto-play when ready
          });
          // Auto-hide controls after 3 seconds
          Future.delayed(const Duration(seconds: 3), () {
            if (mounted) setState(() => _showControls = false);
          });
        }
      }).catchError((error) {
        debugPrint('Error initializing video: $error');
        if (mounted) {
          setState(() {
            _hasError = true;
            _errorMessage = 'Failed to load video: $error';
          });
        }
      });
  }
  
  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }
  
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        iconTheme: const IconThemeData(color: Colors.white),
        elevation: 0,
      ),
      body: GestureDetector(
        onTap: () {
          if (_isInitialized && !_hasError) {
            setState(() => _showControls = !_showControls);
            if (_showControls) {
              // Auto-hide controls after 3 seconds
              Future.delayed(const Duration(seconds: 3), () {
                if (mounted) setState(() => _showControls = false);
              });
            }
          }
        },
        child: Stack(
          fit: StackFit.expand,
          children: [
            Center(
              child: _hasError
                ? Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        _errorMessage,
                        style: const TextStyle(color: Colors.white),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 16),
                      ElevatedButton(
                        onPressed: () {
                          setState(() {
                            _hasError = false;
                            _errorMessage = '';
                            _isInitialized = false;
                          });
                          initVideoPlayer();
                        },
                        child: const Text('Retry'),
                      ),
                    ],
                  )
                : _isInitialized
                    ? AspectRatio(
                        aspectRatio: _controller.value.aspectRatio,
                        child: VideoPlayer(_controller),
                      )
                    : Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: const [
                          CircularProgressIndicator(color: Colors.white),
                          SizedBox(height: 16),
                          Text('Loading video...', style: TextStyle(color: Colors.white)),
                        ],
                      ),
            ),
            // Video controls
            if (_isInitialized && _showControls && !_hasError)
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                child: Container(
                  padding: const EdgeInsets.all(16),
                  color: Colors.black45,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      IconButton(
                        icon: Icon(
                          _controller.value.isPlaying ? Icons.pause : Icons.play_arrow,
                          color: Colors.white,
                          size: 32,
                        ),
                        onPressed: () {
                          setState(() {
                            if (_controller.value.isPlaying) {
                              _controller.pause();
                            } else {
                              _controller.play();
                            }
                          });
                        },
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}