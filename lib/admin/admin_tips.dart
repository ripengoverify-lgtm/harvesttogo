import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:convert';
import 'dart:async';
import 'dart:developer';
import '../header_section.dart';
import 'admin_tip_details.dart'; // This import is needed for TipDetailsScreen
import '../mysql_auth_service.dart';

class TipMedia {
  final int id;
  final String filePath;
  final String fileType;
  final DateTime createdAt;
  final DateTime updatedAt;

  TipMedia({
    required this.id,
    required this.filePath,
    required this.fileType,
    required this.createdAt,
    required this.updatedAt,
  });

  factory TipMedia.fromJson(Map<String, dynamic> json) {
    return TipMedia(
      id: json['id'] is int ? json['id'] : int.parse(json['id'].toString()),
      filePath: json['file_path']?.toString() ?? '',
      fileType: json['file_type']?.toString() ?? 'image',
      createdAt:
          json['created_at'] != null
              ? DateTime.parse(json['created_at'].toString())
              : DateTime.now(),
      updatedAt:
          json['updated_at'] != null
              ? DateTime.parse(json['updated_at'].toString())
              : DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'file_path': filePath,
      'file_type': fileType,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }
}

class Tip {
  final int id;
  String title;
  TipMedia? primaryMedia; // Primary media (first one from the list)
  List<TipMedia>? allMedia; // All media items
  List<String> categories;
  String description;
  final DateTime createdAt;
  DateTime updatedAt;
  String? link;
  String status;
  final String authorName;
  final int postedBy;
  List<XFile> pendingMedia = [];

  Tip({
    required this.id,
    required this.title,
    required this.categories,
    required this.description,
    required this.createdAt,
    required this.updatedAt,
    this.link,
    required this.status,
    required this.authorName,
    required this.postedBy,
    this.primaryMedia,
    this.allMedia,
  });

  // Create from JSON
  factory Tip.fromJson(Map<String, dynamic> json) {
    List<String> parseCategories(dynamic categories) {
      if (categories is List) {
        return categories
            .map((c) => c.toString().trim())
            .where((c) => c.isNotEmpty)
            .toList();
      } else if (categories is String) {
        if (categories.isEmpty) return [];
        return categories
            .split(',')
            .map((c) => c.trim())
            .where((c) => c.isNotEmpty)
            .toList();
      }
      return [];
    }

    return Tip(
      id: json['id'] is int ? json['id'] : int.parse(json['id'].toString()),
      title: json['title']?.toString() ?? '',
      categories: parseCategories(json['categories']),
      description: json['description']?.toString() ?? '',
      createdAt: DateTime.parse(
        json['created_at']?.toString() ?? DateTime.now().toIso8601String(),
      ),
      updatedAt: DateTime.parse(
        json['updated_at']?.toString() ?? DateTime.now().toIso8601String(),
      ),
      link: json['link']?.toString(),
      status: json['status']?.toString() ?? 'draft',
      authorName: json['author_name']?.toString() ?? '',
      postedBy:
          json['posted_by'] is int
              ? json['posted_by']
              : int.parse(json['posted_by']?.toString() ?? '0'),
      allMedia:
          json['media'] != null
              ? (json['media'] as List<dynamic>)
                  .map((m) => TipMedia.fromJson(m as Map<String, dynamic>))
                  .toList()
              : null,
      primaryMedia:
          json['media'] != null && (json['media'] as List).isNotEmpty
              ? TipMedia.fromJson((json['media'] as List).first)
              : null,
    );
  }

  // Convert to JSON
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'categories': categories,
      'description': description,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
      'link': link,
      'status': status,
      'posted_by': postedBy,
      'media': allMedia?.map((m) => m.toJson()).toList(),
    };
  }
}

class AdminTipsPage extends StatefulWidget {
  const AdminTipsPage({super.key});

  @override
  AdminTipsPageState createState() => AdminTipsPageState();
}

class AdminTipsPageState extends State<AdminTipsPage> {
  final _formKey = GlobalKey<FormState>();
  final ImagePicker _picker = ImagePicker();
  Timer? _refreshTimer;
  Timer? _searchDebouncer;
  late final int userId;

  @override
  void initState() {
    super.initState();
    _initializeUser();
    // Set up periodic refresh every minute
    _refreshTimer = Timer.periodic(const Duration(minutes: 1), (timer) {
      if (mounted && !_isEditing) {
        // Only refresh if not editing
        _fetchTips();
      }
    });

    // Add listener to search controller with debouncing
    _searchController.addListener(() {
      if (_searchDebouncer?.isActive ?? false) _searchDebouncer!.cancel();
      _searchDebouncer = Timer(const Duration(milliseconds: 500), () {
        if (mounted) {
          setState(() => _searchQuery = _searchController.text);
        }
      });
    });
  }

  @override
  void dispose() {
    _searchDebouncer?.cancel();
    _refreshTimer?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _initializeUser() async {
    try {
      // Initialize user data from static field
      userId = int.parse(MySQLAuthService.userData?['id']?.toString() ?? '1');
      if (mounted) {
        await _fetchTips();
      }
    } catch (e) {
      debugPrint('Error initializing user: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error initializing: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _fetchTips() async {
    try {
      // Build query parameters - don't filter by status on the server
      final queryParameters = <String, String>{};

      // Only apply category filter on server
      if (_selectedCategories.isNotEmpty) {
        queryParameters['category'] = _selectedCategories.first;
      }

      final response = await http.get(
        Uri.http('harvesttogo.is-great.org', '/back/get/get_tips.php', queryParameters),
      );

      debugPrint('Response status code: ${response.statusCode}');
      debugPrint('Raw response body: ${response.body}');

      if (response.statusCode != 200) {
        throw Exception(
          'Failed to fetch tips: Server error ${response.statusCode}',
        );
      }

      final data = json.decode(response.body);
      if (data['status'] != 'success') {
        throw Exception(data['message'] ?? 'Failed to fetch tips');
      }

      if (!data.containsKey('tips') || data['tips'] == null) {
        setState(() => _tips = []);
        return;
      }

      final tipsList =
          (data['tips'] as List).map((json) => Tip.fromJson(json)).toList();

      // Apply search filter in memory if needed
      if (_searchQuery.isNotEmpty) {
        tipsList.removeWhere((tip) {
          final searchLower = _searchQuery.toLowerCase();
          return !tip.title.toLowerCase().contains(searchLower) &&
              !tip.description.toLowerCase().contains(searchLower) &&
              !tip.categories.any(
                (cat) => cat.toLowerCase().contains(searchLower),
              );
        });
      }

      setState(() {
        _tips = tipsList;
      });
    } catch (e) {
      debugPrint('Error fetching tips: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error fetching tips: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  final Map<String, Color> categoryColors = {
    'Banana': Colors.yellow,
    'Papaya': Colors.orange,
    'default': Colors.grey[300]!,
  };

  String _title = '';
  List<String> _categories = [];
  String _description = '';
  List<XFile> _selectedMedia = [];
  List<Tip> _tips = [];

  // Search and filtering
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  String _sortBy = 'all';
  final List<String> _selectedCategories = [];

  // For editing
  bool _isEditing = false;
  int? _editingTipId;

  Future<void> _saveTip({String? link, bool isDraft = false}) async {
    debugPrint('_saveTip called with isDraft: $isDraft');
    if (_formKey.currentState!.validate()) {
      _formKey.currentState!.save();

      if (_categories.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please select at least one category')),
        );
        return;
      }

      try {
        final url =
            _isEditing && _editingTipId != null
                ? Uri.http('harvesttogo.is-great.org', '/back/edit/edit_tips.php')
                : Uri.http('harvesttogo.is-great.org', '/back/tips.php');

        var request = http.MultipartRequest('POST', url);

        debugPrint('Saving tip with isDraft: $isDraft');
        final Map<String, String> fields = {
          'title': _title,
          'categories': _categories.where((c) => c.trim().isNotEmpty).join(','),
          'description': _description,
          'is_draft': isDraft ? '1' : '0',
          'posted_by': userId.toString(),
        };

        debugPrint('Saving tip with fields: ${json.encode(fields)}');

        if (_isEditing && _editingTipId != null) {
          fields['tip_id'] = _editingTipId.toString();
        }
        if (link != null) {
          fields['link'] = link;
        }

        request.fields.addAll(fields);

        // Handle multiple media files
        request.fields['has_media'] = _selectedMedia.isNotEmpty ? '1' : '0';

        if (_selectedMedia.isNotEmpty) {
          for (var mediaFile in _selectedMedia) {
            final bytes = await mediaFile.readAsBytes();
            final isVideo = mediaFile.name.toLowerCase().endsWith('.mp4');

            final mimeType = isVideo ? 'video/mp4' : 'image/jpeg';
            final file = await http.MultipartFile.fromBytes(
              'media[]',
              bytes,
              filename: mediaFile.name,
              contentType: MediaType.parse(mimeType),
            );
            request.files.add(file);
            debugPrint('Added media file: ${mediaFile.name}');
          }
        }

        final response = await request.send();
        final responseData = await response.stream.bytesToString();
        debugPrint('Raw response data from save: $responseData');
        final result = json.decode(responseData);

        if (response.statusCode == 200 || response.statusCode == 201) {
          if (result['status'] == 'success') {
            setState(() {
              _title = '';
              _categories = [];
              _description = '';
              _selectedMedia.clear();
              _isEditing = false;
              _editingTipId = null;
            });

            await _fetchTips();

            if (mounted) {
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    _isEditing
                        ? 'Tip updated successfully!'
                        : '${isDraft ? 'Saved as draft' : 'Published'} successfully!',
                  ),
                ),
              );
            }
          } else {
            throw Exception(result['message'] ?? 'Unknown error occurred');
          }
        } else {
          throw Exception('Server error: ${response.statusCode}');
        }
      } catch (error) {
        log('Save Tip Error: $error');
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('Error: $error')));
        }
      }
    }
  }

  Future<void> _editTip(Tip tip) async {
    // First fetch the latest media for this tip
    await _fetchTipMedia(tip.id);

    setState(() {
      _isEditing = true;
      _editingTipId = tip.id;
      _title = tip.title;
      _categories = List.from(tip.categories);
      _description = tip.description;
      _selectedMedia.clear();
    });
    _showAddTipModal(); // Reuse the modal for editing
  }

  Future<void> _fetchTipMedia(int tipId) async {
    try {
      final response = await http.post(
        Uri.http('harvesttogo.is-great.org', '/back/tip_media.php'),
        body: {'tip_id': tipId.toString()},
      );

      debugPrint('Media fetch response status: ${response.statusCode}');
      debugPrint('Media fetch raw response: ${response.body}');

      if (response.statusCode != 200) {
        throw Exception(
          'Failed to fetch media: Server error ${response.statusCode}',
        );
      }

      final data = jsonDecode(response.body);
      if (data['status'] != 'success') {
        throw Exception(data['message'] ?? 'Failed to fetch media');
      }

      // Update the tip in state with the new media
      setState(() {
        _tips =
            _tips.map((tip) {
              if (tip.id == tipId) {
                final mediaList =
                    (data['all_media'] as List)
                        .map((m) => TipMedia.fromJson(m))
                        .toList();
                return tip
                  ..allMedia = mediaList
                  ..primaryMedia =
                      mediaList.isNotEmpty ? mediaList.first : null;
              }
              return tip;
            }).toList();
      });
    } catch (e) {
      debugPrint('Error fetching tip media: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error fetching media: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _deleteTip(int tipId) async {
    try {
      final response = await http.post(
        Uri.parse('https://harvesttogo.is-great.org/back/delete/delete_tips.php'),
        body: {'tip_id': tipId.toString()},
      );

      final result = json.decode(response.body);
      log('Delete response: $result'); // Debug print

      if (response.statusCode == 200 && result['status'] == 'success') {
        await _fetchTips(); // Refresh the list
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('Tip deleted successfully')));
        }
      } else {
        throw Exception(result['message'] ?? 'Failed to delete tip');
      }
    } catch (e) {
      log('Delete Tip Error: $e');
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    }
  }

  void _showAddTipModal() {
    final TextEditingController linkController = TextEditingController(
      text:
          _isEditing
              ? _tips.firstWhere((tip) => tip.id == _editingTipId).link
              : null,
    );

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          titlePadding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
          contentPadding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
          actionsPadding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _isEditing ? 'Edit Tip' : 'Add New Tip',
                style: const TextStyle(
                  color: Color(0xFF347928),
                  fontWeight: FontWeight.bold,
                  fontSize: 20,
                ),
              ),
              const SizedBox(height: 8),
              Container(height: 2, color: const Color(0xFF347928)),
            ],
          ),
          content: SizedBox(
            width: MediaQuery.of(context).size.width * 0.8,
            child: SingleChildScrollView(
              child: Form(
                key: _formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 8),
                    // Title field
                    const Text(
                      'Title',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF347928),
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      initialValue: _title,
                      decoration: InputDecoration(
                        hintText: 'Enter tip title',
                        filled: true,
                        fillColor: Colors.white,
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: const BorderSide(
                            color: Color(0xFF347928),
                            width: 1.5,
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: const BorderSide(
                            color: Color(0xFF347928),
                            width: 2,
                          ),
                        ),
                        errorBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: const BorderSide(
                            color: Colors.red,
                            width: 1.5,
                          ),
                        ),
                        focusedErrorBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: const BorderSide(
                            color: Colors.red,
                            width: 2,
                          ),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        prefixIcon: const Icon(
                          Icons.title,
                          color: Color(0xFF347928),
                        ),
                      ),
                      validator:
                          (value) => value!.isEmpty ? 'Enter a title' : null,
                      onSaved: (value) => _title = value!,
                    ),
                    const SizedBox(height: 20),

                    // Categories section
                    const Text(
                      'Categories (select multiple)',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF347928),
                      ),
                    ),
                    const SizedBox(height: 10),
                    StatefulBuilder(
                      builder: (context, setModalState) {
                        // Use StatefulBuilder to update state inside dialog
                        return Container(
                          height: 200,
                          decoration: BoxDecoration(
                            border: Border.all(
                              color: const Color(0xFF347928),
                              width: 1.5,
                            ),
                            borderRadius: BorderRadius.circular(8),
                            color: Colors.white,
                          ),
                          child: ListView.builder(
                            itemCount: categories.length,
                            itemBuilder: (context, index) {
                              final category = categories[index];
                              return CheckboxListTile(
                                dense: true,
                                title: Text(category),
                                value: _categories.contains(category),
                                activeColor: const Color(0xFF347928),
                                checkColor: const Color(0xFFFCCD2A),
                                onChanged: (bool? value) {
                                  setModalState(() {
                                    // Use setModalState instead of setState
                                    if (value == true) {
                                      _categories.add(category);
                                    } else {
                                      _categories.remove(category);
                                    }
                                  });
                                },
                              );
                            },
                          ),
                        );
                      },
                    ),
                    if (_categories.isEmpty)
                      const Padding(
                        padding: EdgeInsets.only(top: 4, left: 4),
                        child: Text(
                          'Please select at least one category',
                          style: TextStyle(color: Colors.red, fontSize: 12),
                        ),
                      ),
                    const SizedBox(height: 20),

                    // Content field
                    const Text(
                      'Content',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF347928),
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      initialValue: _description,
                      decoration: InputDecoration(
                        hintText: 'Enter tip content',
                        filled: true,
                        fillColor: Colors.white,
                        alignLabelWithHint: true,
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: const BorderSide(
                            color: Color(0xFF347928),
                            width: 1.5,
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: const BorderSide(
                            color: Color(0xFF347928),
                            width: 2,
                          ),
                        ),
                        errorBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: const BorderSide(
                            color: Colors.red,
                            width: 1.5,
                          ),
                        ),
                        focusedErrorBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: const BorderSide(
                            color: Colors.red,
                            width: 2,
                          ),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        prefixIcon: const Icon(
                          Icons.description,
                          color: Color(0xFF347928),
                        ),
                      ),
                      maxLines: 5,
                      validator:
                          (value) => value!.isEmpty ? 'Enter content' : null,
                      onSaved: (value) => _description = value!,
                    ),
                    const SizedBox(height: 20),

                    // Media section
                    const Text(
                      'Add Media (Optional)',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF347928),
                      ),
                    ),
                    const SizedBox(height: 10),
                    StatefulBuilder(
                      builder: (context, setMediaState) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                ElevatedButton.icon(
                                  onPressed: () async {
                                    final List<XFile> images =
                                        await _picker.pickMultiImage();
                                    if (images.isNotEmpty) {
                                      setMediaState(() {
                                        _selectedMedia.addAll(images);
                                      });
                                    }
                                  },
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFF2d6622),
                                    foregroundColor: Colors.white,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 12,
                                    ),
                                  ),
                                  icon: const Icon(Icons.image, size: 20),
                                  label: const Text('Add Images'),
                                ),
                                const SizedBox(width: 10),
                                ElevatedButton.icon(
                                  onPressed: () async {
                                    final XFile? video = await _picker
                                        .pickVideo(source: ImageSource.gallery);
                                    if (video != null) {
                                      // Check file size (500MB = 500 * 1024 * 1024 bytes)
                                      final bytes = await video.readAsBytes();
                                      const maxSize =
                                          500 * 1024 * 1024; // 500MB

                                      if (bytes.length > maxSize) {
                                        if (context.mounted) {
                                          ScaffoldMessenger.of(
                                            context,
                                          ).showSnackBar(
                                            const SnackBar(
                                              content: Text(
                                                'Video file size must be less than 500MB',
                                              ),
                                              backgroundColor: Colors.red,
                                            ),
                                          );
                                        }
                                        return;
                                      }

                                      setMediaState(() {
                                        _selectedMedia.add(video);
                                      });
                                    }
                                  },
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFF2d6622),
                                    foregroundColor: Colors.white,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 12,
                                    ),
                                  ),
                                  icon: const Icon(
                                    Icons.video_library,
                                    size: 20,
                                  ),
                                  label: const Text('Add Video'),
                                ),
                              ],
                            ),
                            if (_selectedMedia.isNotEmpty) ...[
                              const SizedBox(height: 10),
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  border: Border.all(
                                    color: const Color(0xFF347928),
                                    width: 1.5,
                                  ),
                                  borderRadius: BorderRadius.circular(8),
                                  color: Colors.white,
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Selected Media:',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w600,
                                        color: Color(0xFF347928),
                                        fontSize: 14,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    ...List.generate(
                                      _selectedMedia.length,
                                      (index) => Container(
                                        margin: const EdgeInsets.only(
                                          bottom: 8,
                                        ),
                                        padding: const EdgeInsets.all(10),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFF5F5F5),
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                          border: Border.all(
                                            color: const Color(0xFFE0E0E0),
                                          ),
                                        ),
                                        child: Row(
                                          children: [
                                            // Media type icon
                                            Container(
                                              padding: const EdgeInsets.all(8),
                                              decoration: BoxDecoration(
                                                color:
                                                    _selectedMedia[index].name
                                                                .toLowerCase()
                                                                .contains(
                                                                  '.mp4',
                                                                ) ||
                                                            _selectedMedia[index]
                                                                .name
                                                                .toLowerCase()
                                                                .contains(
                                                                  '.mov',
                                                                ) ||
                                                            _selectedMedia[index]
                                                                .name
                                                                .toLowerCase()
                                                                .contains(
                                                                  '.avi',
                                                                )
                                                        ? Colors.red[100]
                                                        : Colors.blue[100],
                                                borderRadius:
                                                    BorderRadius.circular(6),
                                              ),
                                              child: Icon(
                                                _selectedMedia[index].name
                                                            .toLowerCase()
                                                            .contains('.mp4') ||
                                                        _selectedMedia[index]
                                                            .name
                                                            .toLowerCase()
                                                            .contains('.mov') ||
                                                        _selectedMedia[index]
                                                            .name
                                                            .toLowerCase()
                                                            .contains('.avi')
                                                    ? Icons.videocam
                                                    : Icons.image,
                                                color:
                                                    _selectedMedia[index].name
                                                                .toLowerCase()
                                                                .contains(
                                                                  '.mp4',
                                                                ) ||
                                                            _selectedMedia[index]
                                                                .name
                                                                .toLowerCase()
                                                                .contains(
                                                                  '.mov',
                                                                ) ||
                                                            _selectedMedia[index]
                                                                .name
                                                                .toLowerCase()
                                                                .contains(
                                                                  '.avi',
                                                                )
                                                        ? Colors.red[700]
                                                        : Colors.blue[700],
                                                size: 20,
                                              ),
                                            ),
                                            const SizedBox(width: 12),
                                            // File info
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    _selectedMedia[index].name,
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: const TextStyle(
                                                      fontWeight:
                                                          FontWeight.w500,
                                                      fontSize: 13,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 2),
                                                  FutureBuilder<int>(
                                                    future:
                                                        _selectedMedia[index]
                                                            .readAsBytes()
                                                            .then(
                                                              (bytes) =>
                                                                  bytes.length,
                                                            ),
                                                    builder: (
                                                      context,
                                                      snapshot,
                                                    ) {
                                                      if (snapshot.hasData) {
                                                        final sizeInMB =
                                                            snapshot.data! /
                                                            (1024 * 1024);
                                                        return Text(
                                                          '${sizeInMB.toStringAsFixed(1)} MB',
                                                          style: TextStyle(
                                                            color:
                                                                Colors
                                                                    .grey[600],
                                                            fontSize: 12,
                                                          ),
                                                        );
                                                      }
                                                      return Text(
                                                        'Calculating size...',
                                                        style: TextStyle(
                                                          color:
                                                              Colors.grey[600],
                                                          fontSize: 12,
                                                        ),
                                                      );
                                                    },
                                                  ),
                                                ],
                                              ),
                                            ),
                                            // Delete button
                                            Container(
                                              decoration: BoxDecoration(
                                                color: Colors.red[50],
                                                borderRadius:
                                                    BorderRadius.circular(6),
                                              ),
                                              child: IconButton(
                                                icon: const Icon(
                                                  Icons.delete,
                                                  color: Colors.red,
                                                ),
                                                iconSize: 20,
                                                padding: const EdgeInsets.all(
                                                  8,
                                                ),
                                                constraints:
                                                    const BoxConstraints(),
                                                onPressed: () {
                                                  setMediaState(() {
                                                    _selectedMedia.removeAt(
                                                      index,
                                                    );
                                                  });
                                                },
                                                tooltip: 'Remove this file',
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
                          ],
                        );
                      },
                    ),

                    const SizedBox(height: 20),

                    // External Link field
                    const Text(
                      'External Link (Optional)',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF347928),
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: linkController,
                      decoration: InputDecoration(
                        hintText: 'https://example.com',
                        filled: true,
                        fillColor: Colors.white,
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: const BorderSide(
                            color: Color(0xFF347928),
                            width: 1.5,
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: const BorderSide(
                            color: Color(0xFF347928),
                            width: 2,
                          ),
                        ),
                        errorBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: const BorderSide(
                            color: Colors.red,
                            width: 1.5,
                          ),
                        ),
                        focusedErrorBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: const BorderSide(
                            color: Colors.red,
                            width: 2,
                          ),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        prefixIcon: const Icon(
                          Icons.link,
                          color: Color(0xFF347928),
                        ),
                      ),
                      validator: (value) {
                        if (value != null && value.isNotEmpty) {
                          if (!value.startsWith('https://')) {
                            return 'URL must start with https:// for security';
                          }
                          bool validUrl =
                              Uri.tryParse(value)?.hasAbsolutePath ?? false;
                          if (!validUrl) return 'Please enter a valid URL';
                        }
                        return null;
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text(
                'Cancel',
                style: TextStyle(
                  color: Color(0xFF347928),
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            ElevatedButton(
              onPressed: () async {
                debugPrint('Save as Draft button pressed');
                if (_formKey.currentState!.validate()) {
                  _formKey.currentState!.save();
                  await _saveTip(
                    isDraft: true,
                    link: linkController.text.trim(),
                  );
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.grey[400],
                foregroundColor: Colors.black87,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
              ),
              child: const Text('Save as Draft'),
            ),
            Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFFCCD2A), width: 1.5),
                color: const Color(0xFF347928),
              ),
              child: TextButton(
                onPressed: () async {
                  debugPrint('Publish button pressed');
                  if (_formKey.currentState!.validate()) {
                    _formKey.currentState!.save();
                    await _saveTip(
                      isDraft: false,
                      link: linkController.text.trim(),
                    );
                  }
                },
                style: TextButton.styleFrom(
                  foregroundColor: const Color(0xFFFCCD2A),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                ),
                child: const Text(
                  'Publish',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  final List<String> categories = [
    "Banana",
    "Papaya",
    "Ripe",
    "Unripe",
    "Rotten",
    "Overripe",
    "Nurture",
    "Tree",
    "Fertilizer",
    "Insecticide",
    "Propagation",
    "Soil",
    "Watering",
    "Pestcontrol",
    "Pruning",
    "Pollination",
    "Climate",
    "Harvesting",
    "Storage",
    "Planting",
    "Quality",
  ];

  void _showFilterDialog() {
    showDialog(
      context: context,
      builder:
          (context) => StatefulBuilder(
            builder:
                (context, setDialogState) => AlertDialog(
                  titlePadding: EdgeInsets.only(
                    left: 24,
                    right: 16,
                    top: 24,
                    bottom: 5,
                  ),
                  title: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text("Filter Categories"),
                      TextButton(
                        onPressed: () {
                          setDialogState(() {
                            _selectedCategories.clear();
                          });
                        },
                        child: Text(
                          "Clear All",
                          style: TextStyle(color: Color(0xFF347928)),
                        ),
                      ),
                    ],
                  ),
                  contentPadding: EdgeInsets.fromLTRB(24, 5, 24, 24),
                  content: SizedBox(
                    width: double.maxFinite,
                    child: SingleChildScrollView(
                      child: Wrap(
                        spacing: 6.0,
                        runSpacing: 6.0,
                        children:
                            categories.map((category) {
                              bool isSelected = _selectedCategories.contains(
                                category,
                              );
                              return FilterChip(
                                label: Text(
                                  category,
                                  style: TextStyle(
                                    color:
                                        isSelected
                                            ? Colors.white
                                            : Colors.grey[700],
                                    fontSize: 12,
                                  ),
                                ),
                                selected: isSelected,
                                onSelected: (bool selected) {
                                  setDialogState(() {
                                    if (selected) {
                                      _selectedCategories.add(category);
                                    } else {
                                      _selectedCategories.remove(category);
                                    }
                                  });
                                },
                                backgroundColor: Colors.grey[200],
                                selectedColor: categoryColors[category],
                                side: BorderSide(
                                  color:
                                      isSelected
                                          ? categoryColors[category] ??
                                              Colors.grey
                                          : Colors.grey[400]!,
                                  width: 1.5,
                                ),
                                showCheckmark: false,
                                padding: EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                materialTapTargetSize:
                                    MaterialTapTargetSize.shrinkWrap,
                                visualDensity: VisualDensity.compact,
                              );
                            }).toList(),
                      ),
                    ),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () {
                        Navigator.pop(context); // Close modal without applying
                      },
                      child: Text(
                        "Cancel",
                        style: TextStyle(color: Color(0xFF347928)),
                      ),
                    ),
                    TextButton(
                      onPressed: () {
                        Navigator.pop(context);
                        _fetchTips(); // Fetch fresh data when applying filters
                      },
                      child: Text(
                        "Apply",
                        style: TextStyle(color: Color(0xFF347928)),
                      ),
                    ),
                  ],
                ),
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Filter and sort tips
    List<Tip> filteredTips =
        _tips.where((tip) {
          // Apply search filter
          final matchesSearch =
              tip.title.toLowerCase().contains(_searchQuery.toLowerCase()) ||
              tip.description.toLowerCase().contains(
                _searchQuery.toLowerCase(),
              );

          // Apply category filter
          final matchesCategory =
              _selectedCategories.isEmpty ||
              _selectedCategories.any(
                (category) => tip.categories.contains(category),
              );

          // Apply status filter
          switch (_sortBy) {
            case 'draft':
              return matchesSearch && matchesCategory && tip.status == 'draft';
            case 'published':
              return matchesSearch &&
                  matchesCategory &&
                  tip.status == 'published';
            default:
              return matchesSearch && matchesCategory;
          }
        }).toList();

    // Apply time-based sorting after filtering
    if (_sortBy == 'newest') {
      filteredTips.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    } else if (_sortBy == 'oldest') {
      filteredTips.sort((a, b) => a.updatedAt.compareTo(b.updatedAt));
    }

    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: const Color(0xFFFFFBE6),
        appBar: PreferredSize(
          preferredSize: Size.fromHeight(0),
          child: AppBar(
            automaticallyImplyLeading: false,
            backgroundColor: const Color(0xFF347928),
            centerTitle: true,
            elevation: 0,
          ),
        ),
        body: Column(
          children: [
            HeaderSection(title: "Manage Tips"),

            Expanded(
              child: SingleChildScrollView(
                padding: EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(height: 16),

                    // Search bar
                    SizedBox(
                      height: 45,
                      child: TextField(
                        controller: _searchController,
                        decoration: InputDecoration(
                          hintText: 'Search tips...',
                          filled: true,
                          fillColor: Colors.white,
                          prefixIcon: Icon(
                            Icons.search,
                            size: 20,
                            color: Color(0xFF347928).withOpacity(0.7),
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: BorderSide(
                              color: Color(0xFF347928).withOpacity(0.5),
                              width: 1.5,
                            ),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: BorderSide(
                              color: Color(0xFF347928).withOpacity(0.5),
                              width: 1.5,
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: BorderSide(
                              color: Color(0xFF347928).withOpacity(0.7),
                              width: 2,
                            ),
                          ),
                          contentPadding: EdgeInsets.symmetric(
                            vertical: 0,
                            horizontal: 16,
                          ),
                        ),
                        onChanged:
                            (value) => setState(() => _searchQuery = value),
                      ),
                    ),

                    SizedBox(height: 10),

                    // Filtering options
                    Container(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: Row(
                        children: [
                          Expanded(
                            child: SizedBox(
                              height: 45,
                              child: OutlinedButton(
                                style: OutlinedButton.styleFrom(
                                  backgroundColor: Colors.white,
                                  foregroundColor: Color(0xFF347928),
                                  side: BorderSide(
                                    color: Color(0xFF347928).withOpacity(0.5),
                                    width: 1.5,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                                onPressed: _showFilterDialog,
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      Icons.filter_list,
                                      size: 20,
                                      color: Color(0xFF347928),
                                    ),
                                    SizedBox(width: 8),
                                    Text(
                                      _selectedCategories.isEmpty
                                          ? 'All Categories'
                                          : '${_selectedCategories.length} Selected',
                                      style: TextStyle(
                                        fontSize: 14,
                                        color: Color(0xFF347928),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          SizedBox(width: 12),
                          Expanded(
                            child: Container(
                              height: 45,
                              decoration: BoxDecoration(
                                color: Colors.white,
                                border: Border.all(
                                  color: Color(0xFF347928).withOpacity(0.5),
                                  width: 1.5,
                                ),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: DropdownButtonHideUnderline(
                                child: DropdownButton<String>(
                                  value: _sortBy,
                                  icon: Icon(
                                    Icons.sort,
                                    size: 20,
                                    color: Color(0xFF347928),
                                  ),
                                  isExpanded: true,
                                  padding: EdgeInsets.symmetric(horizontal: 12),
                                  dropdownColor: Colors.white,
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: Color(0xFF347928),
                                  ),
                                  items: [
                                    DropdownMenuItem(
                                      value: 'all',
                                      child: Text(
                                        'All Tips',
                                        style: TextStyle(
                                          fontSize: 14,
                                          color: Color(0xFF347928),
                                        ),
                                      ),
                                    ),
                                    DropdownMenuItem(
                                      value: 'published',
                                      child: Text(
                                        'Published',
                                        style: TextStyle(
                                          fontSize: 14,
                                          color: Color(0xFF347928),
                                        ),
                                      ),
                                    ),
                                    DropdownMenuItem(
                                      value: 'draft',
                                      child: Text(
                                        'Drafts',
                                        style: TextStyle(
                                          fontSize: 14,
                                          color: Color(0xFF347928),
                                        ),
                                      ),
                                    ),
                                    DropdownMenuItem(
                                      value: 'newest',
                                      child: Text(
                                        'Newest First',
                                        style: TextStyle(
                                          fontSize: 14,
                                          color: Color(0xFF347928),
                                        ),
                                      ),
                                    ),
                                    DropdownMenuItem(
                                      value: 'oldest',
                                      child: Text(
                                        'Oldest First',
                                        style: TextStyle(
                                          fontSize: 14,
                                          color: Color(0xFF347928),
                                        ),
                                      ),
                                    ),
                                  ],
                                  onChanged: (value) {
                                    setState(() {
                                      _sortBy = value!;
                                    });
                                    _fetchTips(); // Refresh the data when filter changes
                                  },
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Chips (if any)
                    if (_selectedCategories.isNotEmpty)
                      Container(
                        height: 35,
                        margin: EdgeInsets.only(top: 8),
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          shrinkWrap: true,
                          children:
                              _selectedCategories.map((category) {
                                final color =
                                    categoryColors[category] ?? Colors.grey;
                                return Padding(
                                  padding: EdgeInsets.only(right: 8),
                                  child: Chip(
                                    label: Text(
                                      category,
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w500,
                                        fontSize: 12,
                                      ),
                                    ),
                                    backgroundColor: color,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    deleteIcon: Icon(
                                      Icons.close,
                                      color: Colors.white,
                                      size: 14,
                                    ),
                                    onDeleted: () {
                                      setState(() {
                                        _selectedCategories.remove(category);
                                      });
                                    },
                                  ),
                                );
                              }).toList(),
                        ),
                      ),

                    SizedBox(height: 10),

                    // List of tips (render as column with map instead of nested ListView)
                    ...filteredTips.map((tip) {
                      return Card(
                        margin: EdgeInsets.symmetric(vertical: 8),
                        child: InkWell(
                          onTap: () async {
                            final result = await Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder:
                                    (context) => TipDetailsScreen(
                                      tip: tip,
                                      onTipUpdated: () => _fetchTips(),
                                    ),
                              ),
                            );
                            if (result is Map &&
                                result['action'] == 'edit' &&
                                result['tip'] != null) {
                              _editTip(result['tip']);
                            } else if (result is Map &&
                                result['action'] == 'delete' &&
                                result['tipId'] != null) {
                              _deleteTip(result['tipId']);
                            }
                          },
                          child: Padding(
                            padding: EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        tip.title,
                                        style: TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.normal,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                SizedBox(height: 5),
                                Wrap(
                                  spacing: 4,
                                  runSpacing: 4,
                                  children:
                                      tip.categories.map((category) {
                                        return Container(
                                          padding: EdgeInsets.symmetric(
                                            horizontal: 6,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: Colors.white,
                                            border: Border.all(
                                              color:
                                                  categoryColors[category] ??
                                                  Colors.grey,
                                              width: 1,
                                            ),
                                            borderRadius: BorderRadius.circular(
                                              12,
                                            ),
                                          ),
                                          child: Text(
                                            category,
                                            style: TextStyle(
                                              fontSize: 11,
                                              color:
                                                  categoryColors[category] ??
                                                  Colors.grey,
                                              fontWeight: FontWeight.w400,
                                            ),
                                          ),
                                        );
                                      }).toList(),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }),

                    SizedBox(height: 20),
                  ],
                ),
              ),
            ),
          ],
        ),

        floatingActionButton: FloatingActionButton(
          onPressed: () {
            setState(() {
              _isEditing = false;
              _title = '';
              _categories = [];
              _description = '';
              _selectedMedia.clear();
            });
            _showAddTipModal();
          },
          backgroundColor: const Color(0xFF347928), // Circle color
          child: const Icon(
            Icons.add,
            color: Color(0xFFFCCD2A), // Icon color
          ),
        ),
      ),
    );
  }
}
