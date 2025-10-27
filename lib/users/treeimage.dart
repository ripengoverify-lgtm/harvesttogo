import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:flutter/services.dart';
import 'dart:convert';

import 'note_service.dart';
import 'treepicdetail.dart';
import 'fruits/banana.dart';
import 'fruits/papaya.dart';

const String apiUrl = 'https://harvesttogo.is-great.org/back';

class TreeImagePage extends StatefulWidget {
  final String treeId;
  final String treeName;
  final String? treeCreatedDate;
  final String batchId;
  final String farmId;
  final int fruitId; // 1 = Banana, 3 = Papaya
  final bool isLocked; // <-- Add this

  const TreeImagePage({
    super.key,
    required this.treeId,
    required this.treeName,
    required this.fruitId,
    required this.batchId,
    required this.farmId,
    this.treeCreatedDate,
    this.isLocked = false, // <-- Default
  });

  @override
  State<TreeImagePage> createState() => _TreeImagePageState();
}

class _TreeImagePageState extends State<TreeImagePage> {
  bool isLoading = false;
  List<dynamic> images = [];
  DateTime? filterDate;

  // ip_id -> { note_id, note_text }
  Map<int, Map<String, dynamic>> imageNotes = {};
  final NoteService noteService = NoteService(apiUrl);

  @override
  void initState() {
    super.initState();
    _loadImages();
  }

  Future<void> _loadImages() async {
    setState(() => isLoading = true);
    try {
      final res = await http.get(
        Uri.parse('$apiUrl/get/get_results.php?tree_id=${widget.treeId}'),
      );
      if (res.statusCode == 200) {
        final decoded = json.decode(res.body);
        final imgs = (decoded is Map && decoded['data'] is List) ? decoded['data'] : [];
        setState(() => images = imgs);
        await _loadAllNotes(imgs);
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  Future<void> _loadAllNotes(List<dynamic> imgs) async {
    final notesMap = <int, Map<String, dynamic>>{};
    for (final img in imgs) {
      final ipId = int.tryParse(img['ip_id'].toString()) ?? 0;
      if (ipId > 0) {
        final notes = await noteService.getNotes(treeId: widget.treeId, ipId: ipId);
        if (notes.isNotEmpty) notesMap[ipId] = notes.first;
      }
    }
    setState(() => imageNotes = notesMap);
  }

  List<dynamic> _filteredImages() {
    if (filterDate == null) return images;
    return images.where((img) {
      final raw = (img['shot_date'] ?? '').toString();
      final dateStr = raw.contains(' ') ? raw.split(' ').first : raw;
      final d = DateTime.tryParse(dateStr);
      return d != null && !d.isBefore(filterDate!);
    }).toList();
  }

  Map<String, List<dynamic>> _groupByDate(List<dynamic> src) {
    final grouped = <String, List<dynamic>>{};
    for (var img in src) {
      final raw = (img['shot_date'] ?? '').toString();
      final key = raw.isEmpty ? 'Unknown' : (raw.contains(' ') ? raw.split(' ').first : raw);
      grouped.putIfAbsent(key, () => []).add(img);
    }
    final sorted = grouped.keys.toList()..sort((a, b) => b.compareTo(a));
    return {for (final k in sorted) k: grouped[k]!};
  }

  Future<void> _pickFilterDate() async {
    final dates = images
        .map((img) => DateTime.tryParse((img['shot_date'] ?? '').toString().split(' ').first))
        .whereType<DateTime>()
        .toList();
    if (dates.isEmpty) return;
    dates.sort();
    final picked = await showDatePicker(
      context: context,
      initialDate: filterDate ?? dates.last,
      firstDate: dates.first,
      lastDate: dates.last,
    );
    if (picked != null) setState(() => filterDate = picked);
  }

  void _showImageDetails(dynamic img) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => TreeImageDetailPage(
          imageUrl: '$apiUrl/${img['image_path']}',
          imageData: img,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredImages();
    final grouped = _groupByDate(filtered);

    return Scaffold(
      backgroundColor: const Color(0xFFFFFBE6),
      appBar: AppBar(
        title: Text('Images for ${widget.treeName}'),
        backgroundColor: const Color(0xFF347928),
        foregroundColor: const Color(0xFFFCCD2A),
        actions: [
          IconButton(icon: const Icon(Icons.filter_alt), onPressed: _pickFilterDate),
          if (filterDate != null)
            IconButton(icon: const Icon(Icons.clear), onPressed: () => setState(() => filterDate = null)),
        ],
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : grouped.isEmpty
              ? const Center(child: Text('No images found.'))
              : ListView(
                  children: grouped.entries.map((e) {
                    final imgs = e.value;
                    final date = DateTime.tryParse(e.key);
                    final title = date != null
                        ? "${_monthName(date.month)} ${date.day}, ${date.year}"
                        : e.key;

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.all(12),
                          child: Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                        ),
                        GridView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 3,
                            crossAxisSpacing: 8,
                            mainAxisSpacing: 8,
                          ),
                          itemCount: imgs.length,
                          itemBuilder: (_, i) {
                            final img = imgs[i];
                            final ipId = int.tryParse(img['ip_id'].toString()) ?? 0;
                            final note = imageNotes[ipId];

                            return Stack(
                              children: [
                                GestureDetector(
                                  onTap: () => _showImageDetails(img),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(10),
                                    child: Image.network(
                                      '$apiUrl/${img['image_path']}',
                                      width: double.infinity,
                                      height: double.infinity,
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, __, ___) => const Icon(Icons.broken_image),
                                    ),
                                  ),
                                ),
                                if (note != null && (note['note_text'] as String).isNotEmpty)
                                  Positioned(
                                    top: 6,
                                    left: 6,
                                    child: GestureDetector(
                                      onTap: () async {
                                        final controller = TextEditingController(text: note['note_text']);
                                        bool isEditing = false;
                                        String? error;
                                        final result = await showDialog<String>(
                                          context: context,
                                          builder: (context) => StatefulBuilder(
                                            builder: (context, setState) => AlertDialog(
                                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                                              backgroundColor: Colors.white,
                                              insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
                                              titlePadding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
                                              contentPadding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
                                              actionsPadding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
                                              title: Text(
                                                'Note',
                                                style: TextStyle(
                                                  color: Color(0xFF347928),
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 22,
                                                ),
                                              ),
                                              content: Column(
                                                mainAxisSize: MainAxisSize.min,
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                  if (isEditing)
                                                    Column(
                                                      mainAxisSize: MainAxisSize.min,
                                                      crossAxisAlignment: CrossAxisAlignment.start,
                                                      children: [
                                                        TextField(
                                                          controller: controller,
                                                          maxLength: 25,
                                                          autofocus: true,
                                                          maxLines: 1,
                                                          inputFormatters: [LengthLimitingTextInputFormatter(25)],
                                                          decoration: InputDecoration(
                                                            hintText: 'Edit note (max 25 chars)',
                                                            filled: true,
                                                            fillColor: Colors.grey[100],
                                                            enabledBorder: OutlineInputBorder(
                                                              borderRadius: BorderRadius.circular(10),
                                                              borderSide: const BorderSide(color: Color(0xFF347928), width: 1.5),
                                                            ),
                                                            focusedBorder: OutlineInputBorder(
                                                              borderRadius: BorderRadius.circular(10),
                                                              borderSide: const BorderSide(color: Color(0xFF347928), width: 2),
                                                            ),
                                                            contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
                                                            errorText: error,
                                                            counterText: '',
                                                          ),
                                                          style: const TextStyle(fontSize: 16),
                                                          onChanged: (val) {
                                                            if (val.length > 25) {
                                                              controller.text = val.substring(0, 25);
                                                              controller.selection = TextSelection.fromPosition(TextPosition(offset: 25));
                                                            }
                                                            if (error != null && val.length <= 25) {
                                                              setState(() => error = null);
                                                            }
                                                            setState(() {});
                                                          },
                                                        ),
                                                        Padding(
                                                          padding: const EdgeInsets.only(left: 8, top: 2, bottom: 2),
                                                          child: Text(
                                                            '${controller.text.length}/25',
                                                            style: const TextStyle(fontSize: 13, color: Colors.grey),
                                                          ),
                                                        ),
                                                      ],
                                                    )
                                                  else
                                                    TextField(
                                                      controller: controller,
                                                      enabled: false,
                                                      readOnly: true,
                                                      maxLines: 1,
                                                      decoration: InputDecoration(
                                                        filled: true,
                                                        fillColor: Colors.grey[100],
                                                        disabledBorder: OutlineInputBorder(
                                                          borderRadius: BorderRadius.circular(10),
                                                          borderSide: const BorderSide(color: Color(0xFF347928), width: 1.5),
                                                        ),
                                                        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
                                                      ),
                                                      style: const TextStyle(fontSize: 16, color: Colors.black87),
                                                    ),
                                                ],
                                              ),
                                              actions: [
                                                Row(
                                                  mainAxisAlignment: MainAxisAlignment.end,
                                                  children: [
                                                    ElevatedButton(
                                                      onPressed: () => Navigator.pop(context),
                                                      style: ElevatedButton.styleFrom(
                                                        backgroundColor: Colors.white,
                                                        foregroundColor: Color(0xFF347928),
                                                        side: const BorderSide(color: Color(0xFF347928), width: 1.5),
                                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                                        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
                                                        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
                                                      ),
                                                      child: const Text('Close'),
                                                    ),
                                                    const SizedBox(width: 10),
                                                    ElevatedButton(
                                                      onPressed: () async {
                                                        final ok = await noteService.deleteNote(
                                                          noteId: note['note_id'] is int ? note['note_id'] : int.tryParse(note['note_id'].toString()) ?? 0,
                                                        );
                                                        if (ok) {
                                                          Navigator.pop(context, 'deleted');
                                                        }
                                                      },
                                                      style: ElevatedButton.styleFrom(
                                                        backgroundColor: Colors.red[600],
                                                        foregroundColor: Color(0xFFFFEB3B),
                                                        side: const BorderSide(color: Color(0xFFFFEB3B), width: 1.5),
                                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                                        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
                                                        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
                                                      ),
                                                      child: const Text('Delete'),
                                                    ),
                                                    const SizedBox(width: 10),
                                                    if (!isEditing)
                                                      ElevatedButton(
                                                        onPressed: () => setState(() => isEditing = true),
                                                        style: ElevatedButton.styleFrom(
                                                          backgroundColor: Color(0xFF347928),
                                                          foregroundColor: Color(0xFFFFEB3B),
                                                          side: const BorderSide(color: Color(0xFFFFEB3B), width: 1.5),
                                                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                                          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
                                                          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
                                                        ),
                                                        child: const Text('Edit'),
                                                      ),
                                                    if (isEditing)
                                                      ElevatedButton(
                                                        onPressed: () async {
                                                          final text = controller.text.trim();
                                                          if (text.isEmpty) {
                                                            setState(() => error = 'Note cannot be empty');
                                                            return;
                                                          }
                                                          if (text.length > 25) {
                                                            setState(() => error = 'Max 25 characters');
                                                            return;
                                                          }
                                                          final ok = await noteService.editNote(
                                                            noteId: note['note_id'] is int ? note['note_id'] : int.tryParse(note['note_id'].toString()) ?? 0,
                                                            noteText: text,
                                                          );
                                                          if (ok) {
                                                            Navigator.pop(context, 'edited:$text');
                                                          }
                                                        },
                                                        style: ElevatedButton.styleFrom(
                                                          backgroundColor: Color(0xFF347928),
                                                          foregroundColor: Color(0xFFFFEB3B),
                                                          side: const BorderSide(color: Color(0xFFFFEB3B), width: 1.5),
                                                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                                          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
                                                          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
                                                        ),
                                                        child: const Text('Save'),
                                                      ),
                                                  ],
                                                ),
                                              ],
                                            ),
                                          ),
                                        );
                                        if (result != null) {
                                          if (result.startsWith('edited:')) {
                                            setState(() {
                                              imageNotes[ipId] = {
                                                'note_id': note['note_id'],
                                                'note_text': result.substring(7),
                                              };
                                            });
                                          } else if (result == 'deleted') {
                                            setState(() {
                                              imageNotes.remove(ipId);
                                            });
                                          }
                                        }
                                      },
                                      child: _noteBubble(note['note_text']),
                                    ),
                                  ),
                                Positioned(
                                  top: 6,
                                  right: 6,
                                  child: GestureDetector(
                                    onTap: () async {
                                      if (note == null) {
                                        final controller = TextEditingController();
                                        String? error;
                                        final result = await showDialog<String>(
                                          context: context,
                                          builder: (context) => StatefulBuilder(
                                            builder: (context, setState) => AlertDialog(
                                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                                              backgroundColor: Colors.white,
                                              insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
                                              titlePadding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
                                              contentPadding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
                                              actionsPadding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
                                              title: Text(
                                                'Add Note',
                                                style: TextStyle(
                                                  color: Color(0xFF347928),
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 22,
                                                ),
                                              ),
                                              content: Column(
                                                mainAxisSize: MainAxisSize.min,
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                  TextField(
                                                    controller: controller,
                                                    maxLength: 25,
                                                    autofocus: true,
                                                    maxLines: 1,
                                                    inputFormatters: [LengthLimitingTextInputFormatter(25)],
                                                    decoration: InputDecoration(
                                                      hintText: 'Enter note (max 25 chars)',
                                                      filled: true,
                                                      fillColor: Colors.grey[100],
                                                      enabledBorder: OutlineInputBorder(
                                                        borderRadius: BorderRadius.circular(10),
                                                        borderSide: const BorderSide(color: Color(0xFF347928), width: 1.5),
                                                      ),
                                                      focusedBorder: OutlineInputBorder(
                                                        borderRadius: BorderRadius.circular(10),
                                                        borderSide: const BorderSide(color: Color(0xFF347928), width: 2),
                                                      ),
                                                      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
                                                      errorText: error,
                                                      counterText: '',
                                                    ),
                                                    style: const TextStyle(fontSize: 16),
                                                    onChanged: (val) {
                                                      if (val.length > 25) {
                                                        controller.text = val.substring(0, 25);
                                                        controller.selection = TextSelection.fromPosition(TextPosition(offset: 25));
                                                      }
                                                      if (error != null && val.length <= 25) {
                                                        setState(() => error = null);
                                                      }
                                                      setState(() {});
                                                    },
                                                  ),
                                                  Padding(
                                                    padding: const EdgeInsets.only(left: 8, top: 2, bottom: 2),
                                                    child: Text(
                                                      '${controller.text.length}/25',
                                                      style: const TextStyle(fontSize: 13, color: Colors.grey),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                              actions: [
                                                Row(
                                                  mainAxisAlignment: MainAxisAlignment.end,
                                                  children: [
                                                    ElevatedButton(
                                                      onPressed: () => Navigator.pop(context),
                                                      style: ElevatedButton.styleFrom(
                                                        backgroundColor: Colors.white,
                                                        foregroundColor: Color(0xFF347928),
                                                        side: const BorderSide(color: Color(0xFF347928), width: 1.5),
                                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                                        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
                                                        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
                                                      ),
                                                      child: const Text('Close'),
                                                    ),
                                                    const SizedBox(width: 10),
                                                    ElevatedButton(
                                                      onPressed: () async {
                                                        final text = controller.text.trim();
                                                        if (text.isEmpty) {
                                                          setState(() => error = 'Note cannot be empty');
                                                          return;
                                                        }
                                                        if (text.length > 25) {
                                                          setState(() => error = 'Max 25 characters');
                                                          return;
                                                        }
                                                        Navigator.pop(context, text);
                                                      },
                                                      style: ElevatedButton.styleFrom(
                                                        backgroundColor: Color(0xFF347928),
                                                        foregroundColor: Color(0xFFFFEB3B),
                                                        side: const BorderSide(color: Color(0xFFFFEB3B), width: 1.5),
                                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                                        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
                                                        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
                                                      ),
                                                      child: const Text('Save'),
                                                    ),
                                                  ],
                                                ),
                                              ],
                                            ),
                                          ),
                                        );
                                        if (result != null && result.isNotEmpty) {
                                          final res = await noteService.addNote(
                                            treeId: widget.treeId,
                                            ipId: ipId,
                                            noteText: result,
                                          );
                                          if (res != null) {
                                            setState(() {
                                              imageNotes[ipId] = {
                                                'note_id': res['note_id'],
                                                'note_text': result,
                                              };
                                            });
                                          }
                                        }
                                      }
                                    },
                                    child: _addBtn(),
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                        const SizedBox(height: 12),
                      ],
                    );
                  }).toList(),
                ),
      floatingActionButton: widget.isLocked
          ? null
          : FloatingActionButton(
              heroTag: 'add_tree_image',
              backgroundColor: const Color(0xFF347928),
              tooltip: 'Add Image',
              child: const Icon(Icons.add_a_photo),
              onPressed: () async {
                Widget? page;
                if (widget.fruitId == 1) {
                  page = BananaPage(
                    treeId: widget.treeId,
                    batchId: widget.batchId,
                    treeName: widget.treeName,
                    farmId: widget.farmId,
                  );
                } else if (widget.fruitId == 3) {
                  page = PapayaPage(
                    treeId: widget.treeId,
                    batchId: widget.batchId,
                    treeName: widget.treeName,
                    farmId: widget.farmId,
                  );
                }
                if (page != null) {
                  // Wait for the scanning page to close
                  await Navigator.push(context, MaterialPageRoute(builder: (_) => page!));
                  // Refresh images after returning from scanning
                  await _loadImages();
                }
              },
            ),
    );
  }

  Widget _noteBubble(String text) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFFCCD2A), width: 2),
        ),
        constraints: const BoxConstraints(maxWidth: 120),
        child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13)),
      );

  Widget _addBtn() => Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          color: const Color(0xFF347928),
          shape: BoxShape.circle,
          border: Border.all(color: const Color(0xFFFCCD2A), width: 3),
        ),
        child: const Icon(Icons.add, color: Color(0xFFFCCD2A), size: 20),
      );

  String _monthName(int m) =>
      ['','January','February','March','April','May','June','July','August','September','October','November','December'][m];
}
