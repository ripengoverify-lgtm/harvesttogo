import 'package:flutter/material.dart';
import '../admin/admin_tips.dart';
import 'package:video_player/video_player.dart';

class TipCard extends StatefulWidget {
  final Tip tip;
  final VoidCallback onTap;
  final String baseUrl;

  const TipCard({
    Key? key,
    required this.tip,
    required this.onTap,
    required this.baseUrl,
  }) : super(key: key);

  @override
  // ignore: library_private_types_in_public_api
  _TipCardState createState() => _TipCardState();
}

class _TipCardState extends State<TipCard> {
  VideoPlayerController? _videoController;
  bool _videoInitialized = false;

  @override
  void initState() {
    super.initState();
    _initializeVideoIfNeeded();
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

  @override
  void dispose() {
    _videoController?.dispose();
    super.dispose();
  }

  void _initializeVideoIfNeeded() {
    final primaryMedia = widget.tip.primaryMedia;
    if (primaryMedia != null && primaryMedia.fileType == 'video') {
      final fileUrl = '${widget.baseUrl}/back/assets/${primaryMedia.filePath}';
      final encodedUrl = Uri.encodeFull(fileUrl);
      
      _videoController = VideoPlayerController.network(encodedUrl);
      _videoController!.initialize().then((_) {
        // Ensure the first frame is shown after the video is initialized
        if (mounted) {
          setState(() {
            _videoInitialized = true;
          });
        }
      }).catchError((error) {
        debugPrint('Error initializing video: $error');
        // Handle error if video fails to initialize
      });
    }
  }

  Widget _buildMediaPreview() {
    final primaryMedia = widget.tip.primaryMedia;
    
    if (primaryMedia == null) {
      // If no media, show a placeholder
      return Container(
        color: Colors.grey[200],
        child: const Center(
          child: Icon(Icons.tips_and_updates, size: 40, color: Colors.grey),
        ),
      );
    }
    
    if (primaryMedia.fileType == 'image') {
      // Show image
      final fileUrl = '${widget.baseUrl}/back/assets/${primaryMedia.filePath}';
      final encodedUrl = Uri.encodeFull(fileUrl);
      return Image.network(
        encodedUrl,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) {
          debugPrint('Error loading image: $error');
          return Container(
            color: Colors.grey[200],
            child: const Center(
              child: Icon(Icons.broken_image, size: 40, color: Colors.grey),
            ),
          );
        },
      );
    } else if (primaryMedia.fileType == 'video') {
      // Show video thumbnail with play button
      return Stack(
        alignment: Alignment.center,
        children: [
          if (_videoInitialized)
            VideoPlayer(_videoController!)
          else
            Container(
              color: Colors.black,
              child: const Center(
                child: CircularProgressIndicator(color: Colors.white),
              ),
            ),
          Container(
            color: Colors.black26,
            child: const Icon(
              Icons.play_circle_outline,
              color: Colors.white,
              size: 50,
            ),
          ),
        ],
      );
    } else {
      // For other types or unknown
      return Container(
        color: Colors.grey[200],
        child: const Center(
          child: Icon(Icons.help_outline, size: 40, color: Colors.grey),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final categories = widget.tip.categories;
    return Card(
      clipBehavior: Clip.antiAlias,
      margin: const EdgeInsets.all(8),
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: InkWell(
        onTap: widget.onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            // Media Preview Section
            AspectRatio(
              aspectRatio: _videoInitialized && _videoController != null 
                ? _constrainAspectRatio(_videoController!.value.aspectRatio)
                : 16 / 9,
              child: _buildMediaPreview(),
            ),
            // Content Section
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.tip.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF347928),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    widget.tip.description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.grey[800],
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (categories.isNotEmpty)
                    Wrap(
                      spacing: 4,
                      runSpacing: 4,
                      children: categories.map((category) {
                        return Chip(
                          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          padding: EdgeInsets.zero,
                          labelPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: -4),
                          label: Text(category, style: const TextStyle(fontSize: 10)),
                          backgroundColor: Colors.green[100],
                        );
                      }).toList(),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}