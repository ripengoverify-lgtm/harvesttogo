import 'package:flutter/material.dart';
import '../header_section.dart';
import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'tip_details.dart';
import '../admin/admin_tips.dart';

class TipsPage extends StatefulWidget {
  const TipsPage({super.key});

  @override
  TipsPageState createState() => TipsPageState();
}

class TipsPageState extends State<TipsPage> {
  final TextEditingController _searchController = TextEditingController();
  List<Map<String, dynamic>> tips = [];
  bool isLoading = true;

  List<String> selectedCategories = [];

  final Map<String, Color> categoryColors = {
    'Banana': Colors.yellow,
    'Papaya': Colors.deepOrange,
    'Ripe': Colors.orangeAccent,
    'Unripe': Colors.green,
    'Rotten': Colors.brown,
    'Overripe': Colors.amber,
    'Nurture': Colors.green[700]!,
    'Tree': Colors.brown[700]!,
    'Fertilizer': Colors.orange[300]!,
    'Insecticide': Colors.red,
    'Propagation': Colors.lightGreen,
    'Soil': Colors.brown[300]!,
    'Watering': Colors.blue,
    'Pest Control': Colors.red[900]!,
    'Pruning': Colors.teal,
    'Pollination': Colors.yellow[800]!,
    'Harvesting': Colors.pinkAccent,
    'Storage': Colors.indigo,
    'Planting': Colors.lime,
    'Quality': Colors.blueAccent,
  };

  @override
  void initState() {
    super.initState();
    _fetchTips();
  }

  String get baseUrl {
    return 'https://harvesttogo.is-great.org';
  }

  Future<void> _fetchTips() async {
    setState(() => isLoading = true);
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/back/get/get_tips.php'),
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['status'] == 'success') {
          // First get all tips
          var tipsList = List<Map<String, dynamic>>.from(data['tips']);
          
          // Then fetch media for each tip
          for (var tip in tipsList) {
            try {
              final mediaResponse = await http.post(
                Uri.parse('$baseUrl/back/tip_media.php'),
                body: {'tip_id': tip['id'].toString()},
              );
              
              if (mediaResponse.statusCode == 200) {
                final mediaData = json.decode(mediaResponse.body);
                if (mediaData['status'] == 'success') {
                  // Use all_media property like in admin tip details
                  tip['media'] = mediaData['all_media'];
                  debugPrint('Fetched media for tip ${tip['id']}: ${mediaData['all_media']}');
                }
              }
            } catch (e) {
              debugPrint('Error fetching media for tip ${tip['id']}: $e');
            }
          }

          setState(() {
            tips = tipsList;
            isLoading = false;
          });
        }
      }
    } catch (e) {
      debugPrint('Error fetching tips: $e');
      setState(() => isLoading = false);
    }
  }

  List<Map<String, dynamic>> get filteredTips {
    return tips.where((tip) {
      // First filter out drafts
      if (tip['status'] == 'draft') return false;

      // Then apply search filter
      final matchesSearch = tip['title'].toString().toLowerCase().contains(
        _searchController.text.toLowerCase(),
      );

      // Then apply category filter
      final tipCategories =
          tip['categories'] is List
              ? List<String>.from(tip['categories'])
              : (tip['categories'] as String).split(',');

      final matchesCategory =
          selectedCategories.isEmpty ||
          tipCategories.any(
            (category) => selectedCategories.contains(category.trim()),
          );

      return matchesSearch && matchesCategory;
    }).toList();
  }

  @override
Widget build(BuildContext context) {
  return PopScope(
    canPop: false,
    child: Scaffold(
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
      body: Column(
        children: [
          HeaderSection(title: "Tips"),

          const SizedBox(height: 20),

          // Search Bar & Filter
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    decoration: InputDecoration(
                      hintText: 'Search tips...',
                      prefixIcon: const Icon(Icons.search),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      filled: true,
                      fillColor: Colors.white,
                    ),
                    onChanged: (value) => setState(() {}),
                  ),
                ),
                const SizedBox(width: 10),
                Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFF347928),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: const Color(0xFFFCCD2A),
                      width: 2,
                    ),
                  ),
                  child: IconButton(
                    icon: const Icon(
                      Icons.filter_alt,
                      color: Color(0xFFFCCD2A),
                    ),
                    tooltip: 'Filter Categories',
                    onPressed: _showFilterDialog,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 8),

          // Selected Category Chips
          if (selectedCategories.isNotEmpty)
            Container(
              height: 35,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              alignment: Alignment.centerLeft,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: selectedCategories.map((category) {
                    final color = categoryColors[category] ?? Colors.grey;
                    return Container(
                      margin: const EdgeInsets.only(right: 8),
                      child: Chip(
                        label: Text(
                          category,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        backgroundColor: color,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                        deleteIcon: const Icon(
                          Icons.close,
                          color: Colors.white,
                          size: 14,
                        ),
                        onDeleted: () {
                          setState(() {
                            selectedCategories.remove(category);
                          });
                        },
                      ),
                    );
                  }).toList(),
                ),
              ),
            ),

          const SizedBox(height: 10),

          // Tips List or Loading Indicator
          Expanded(
            child: isLoading
                ? const Center(child: CircularProgressIndicator())
                : filteredTips.isEmpty
                    ? const Center(
                        child: Text(
                          'No tips found.',
                          style: TextStyle(color: Colors.black54, fontSize: 16),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        itemCount: filteredTips.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          final tip = filteredTips[index];
                          final tipCategories = tip['categories'] is List
                              ? List<String>.from(tip['categories'])
                              : (tip['categories'] as String).split(',');

                          return Card(
                            elevation: 2,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: ListTile(
                              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                              title: Padding(
                                padding: const EdgeInsets.only(bottom: 5),
                                child: Text(
                                  tip['title'],
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.black87,
                                  ),
                                ),
                              ),
                              subtitle: Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: tipCategories.map((category) {
                                  final trimmedCategory = category.trim();
                                  final catColor = categoryColors[trimmedCategory] ?? Colors.grey;
                                  return Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      border: Border.all(color: catColor, width: 1),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Text(
                                      trimmedCategory,
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: catColor,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  );
                                }).toList(),
                              ),
                              onTap: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) => TipDetailsPage(
                                      tip: Tip(
                                        id: tip['id'] is String ? int.parse(tip['id']) : tip['id'],
                                        title: tip['title'],
                                        categories: tip['categories'] is List
                                            ? List<String>.from(tip['categories'])
                                            : (tip['categories'] as String).split(','),
                                        description: tip['description'],
                                        createdAt: DateTime.parse(tip['created_at']),
                                        updatedAt: DateTime.parse(tip['updated_at']),
                                        link: tip['link'],
                                        status: tip['status'] ?? 'published',
                                        authorName: tip['author_name'] ?? 'Unknown',
                                        postedBy: tip['posted_by'] is String 
                                            ? int.parse(tip['posted_by']) 
                                            : tip['posted_by'] ?? 0,
                                        primaryMedia: tip['media'] != null && (tip['media'] as List).isNotEmpty
                                            ? TipMedia.fromJson((tip['media'] as List).first)
                                            : null,
                                        allMedia: tip['media'] != null 
                                            ? (tip['media'] as List).map((m) => TipMedia.fromJson(m)).toList()
                                            : null,
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    ),
  );
}


  void _showFilterDialog() {
    showDialog(
      context: context,
      builder:
          (context) => StatefulBuilder(
            // Use StatefulBuilder to update dialog state
            builder:
                (context, setDialogState) => AlertDialog(
                  title: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            "Filter Categories",
                            style: TextStyle(
                              color: Color(0xFF347928),
                              fontWeight: FontWeight.bold,
                              fontSize: 20,
                            ),
                          ),
                          TextButton(
                            onPressed: () {
                              setDialogState(() {
                                selectedCategories.clear();
                              });
                            },
                            child: const Text(
                              "Clear All",
                              style: TextStyle(
                                color: Colors.red,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Container(
                        height: 2,
                        color: const Color(0xFF347928),
                      ),
                    ],
                  ),
                  content: SizedBox(
                    width: double.maxFinite,
                    child: SingleChildScrollView(
                      child: Wrap(
                        spacing: 6.0,
                        runSpacing: 6.0,
                        children:
                            categoryColors.keys.map((category) {
                              bool isSelected = selectedCategories.contains(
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
                                    fontSize: 13,
                                  ),
                                ),
                                selected: isSelected,
                                onSelected: (bool selected) {
                                  setDialogState(() {
                                    if (selected) {
                                      selectedCategories.add(category);
                                    } else {
                                      selectedCategories.remove(category);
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
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              );
                            }).toList(),
                      ),
                    ),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () {
                        Navigator.pop(context);
                      },
                      child: const Text(
                        "Close",
                        style: TextStyle(
                          color: Color(0xFF347928),
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    ElevatedButton(
                      onPressed: () {
                        Navigator.pop(context);
                        setState(() {}); // Refresh main page
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF347928),
                        foregroundColor: const Color(0xFFFCCD2A),
                        side: const BorderSide(
                          color: Color(0xFFFCCD2A),
                          width: 2,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      child: const Text(
                        "Apply",
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
          ),
    );
  }
}
