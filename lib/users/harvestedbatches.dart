import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import '../mysql_auth_service.dart';
import 'trees.dart';
import '../header_section_no_logo.dart';

class HarvestedBatchesPage extends StatefulWidget {
  final String fruitName;
  final String? farmId;

  const HarvestedBatchesPage({super.key, required this.fruitName, this.farmId});

  @override
  State<HarvestedBatchesPage> createState() => _HarvestedBatchesPageState();
}

class _HarvestedBatchesPageState extends State<HarvestedBatchesPage> {
  final String apiUrl = 'https://harvesttogo.is-great.org/back';
  List<dynamic> harvested = [];
  bool loading = true;
  String error = '';

  @override
  void initState() {
    super.initState();
    _loadHarvestedBatches();
  }

  Future<void> _loadHarvestedBatches() async {
    setState(() { loading = true; error = ''; harvested = []; });
    try {
      final fruitInt = fruitNameToInt(widget.fruitName);
      final userId = MySQLAuthService.userData?['user_id'];
      if (userId == null) {
        setState(() { error = 'User not signed in'; loading = false; });
        return;
      }
      String url = '$apiUrl/get/get_batch.php?fruit=$fruitInt&user_id=$userId';
      if (widget.farmId != null) url += '&farm_id=${widget.farmId}';

      final resp = await http.get(Uri.parse(url));
      if (resp.statusCode != 200) {
        setState(() { error = 'Failed to load (status ${resp.statusCode})'; loading = false; });
        return;
      }
      final data = json.decode(resp.body);
      if (data is Map && data['success'] == true && data['batches'] is List) {
        final list = (data['batches'] as List).where((b) {
          final val = b['is_harvested'];
          return val == 1 || val == true || val.toString() == '1';
        }).toList();
        setState(() { harvested = list; loading = false; });
      } else {
        setState(() { error = 'Unexpected response'; loading = false; });
      }
    } catch (e) {
      setState(() { error = e.toString(); loading = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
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
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Stack(
            children: [
              HeaderSectionNoLogo(title: '${widget.fruitName} Harvested'),
              Positioned(
                left: 0,
                top: 2,
                child: IconButton(
                  icon: const Icon(Icons.arrow_back, color: Color(0xFFFCCD2A)),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ),
              // Help icon at top-right (reuse same style)
              Positioned(
                right: 8,
                top: 8,
                child: GestureDetector(
                  onTap: _showHelpModal,
                  child: Container(
                    width: 35,
                    height: 35,
                    decoration: BoxDecoration(
                      color: const Color(0xFF347928),
                      shape: BoxShape.circle,
                      border: Border.all(color: const Color(0xFFFCCD2A), width: 2.5),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.12),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: const Center(
                      child: Text('?', style: TextStyle(color: Color(0xFFFCCD2A), fontWeight: FontWeight.bold, fontSize: 20)),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Expanded(
            child: loading
                ? const Center(child: CircularProgressIndicator())
                : error.isNotEmpty
                    ? Center(child: Text(error))
                    : harvested.isEmpty
                        ? const Center(child: Text('No harvested batches yet'))
                        : ListView.builder(
                            itemCount: harvested.length,
                            itemBuilder: (context, index) {
                              final batch = harvested[index];
                              final batchId = batch['batch_id'].toString();
                              final monthNames = [
                                '',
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
                              String formattedDate = '';
                              try {
                                DateTime? date;
                                if (batch['created_at'] != null) {
                                  date = DateTime.tryParse(batch['created_at'].toString());
                                }
                                if (date == null && batch['date'] != null) {
                                  date = DateTime.tryParse(batch['date'].toString());
                                }
                                if (date != null) {
                                  formattedDate = '${monthNames[date.month]} ${date.day}, ${date.year}';
                                } else {
                                  final dt = DateTime(
                                    int.tryParse(batch['year']?.toString() ?? '') ?? DateTime.now().year,
                                    int.tryParse(batch['month']?.toString() ?? '') ?? DateTime.now().month,
                                    batch['day'] != null ? int.tryParse(batch['day'].toString()) ?? DateTime.now().day : DateTime.now().day,
                                  );
                                  formattedDate = '${monthNames[dt.month]} ${dt.day}, ${dt.year}';
                                }
                              } catch (_) {
                                formattedDate = '${batch['month']?.toString() ?? ''}/${batch['year']?.toString() ?? ''}';
                              }
                              final batchName = 'Batch: ${batch['name']} - Date $formattedDate';

                              return Card(
                                elevation: 4,
                                margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                child: ListTile(
                                  title: Text(
                                    batchName,
                                    style: const TextStyle(color: Color(0xFF347928), fontWeight: FontWeight.bold, fontSize: 18),
                                    overflow: TextOverflow.ellipsis,
                                    maxLines: 1,
                                  ),
                                  trailing: const Icon(Icons.chevron_right, color: Color(0xFF347928)),
                                  onTap: () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (context) => TreeListPage(
                                          batchId: batchId,
                                          batchName: batch['name'].toString(),
                                          fruitId: fruitNameToInt(widget.fruitName),
                                          farmId: widget.farmId ?? '',
                                          embedded: false,
                                          isLocked: true,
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
    );
  }

  void _showHelpModal() {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        insetPadding: const EdgeInsets.symmetric(horizontal: 32, vertical: 32),
        titlePadding: const EdgeInsets.fromLTRB(28, 24, 28, 0),
        contentPadding: const EdgeInsets.fromLTRB(28, 18, 28, 8),
        actionsPadding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: const [
            SizedBox(height: 8),
            Text(
              'About this page',
              style: TextStyle(
                color: Color(0xFF347928),
                fontWeight: FontWeight.bold,
                fontSize: 22,
              ),
            ),
            SizedBox(height: 6),
            Divider(
              color: Color(0xFF347928),
              thickness: 1.5,
              height: 1,
            ),
            SizedBox(height: 8),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: const [
              Text(
                'This page shows all harvested (locked) batches for the selected fruit and farm. Tap a batch to view its trees.',
                style: TextStyle(
                  color: Color(0xFF347928),
                  fontSize: 16,
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            style: TextButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: const Color(0xFF347928),
              side: const BorderSide(color: Color(0xFF347928), width: 1.5),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            ),
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0xFFFFEB3B), width: 1.5),
              color: const Color(0xFF347928),
            ),
            child: TextButton(
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              ),
              onPressed: () => Navigator.of(context).pop(),
              child: const Text(
                'Got it',
                style: TextStyle(
                  color: Color(0xFFFFEB3B),
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// Reuse helper from batches.dart; keep consistent with other files
int fruitNameToInt(String fruitName) {
  final name = fruitName.trim().toLowerCase();
  if (name == 'banana') return 1;
  if (name == '') return 2;
  if (name == 'papaya') return 3;
  if (name.contains('banana')) return 1;
  if (name.contains('papaya')) return 3;
  if (name.contains('')) return 2;
  return 0;
}
