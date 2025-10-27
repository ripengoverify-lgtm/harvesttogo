import 'package:flutter/material.dart';

class NoteDialog extends StatefulWidget {
  final String? initialText;
  final void Function(String) onSave;

  const NoteDialog({super.key, this.initialText, required this.onSave});

  @override
  State<NoteDialog> createState() => _NoteDialogState();
}

class _NoteDialogState extends State<NoteDialog> {
  late TextEditingController _controller;
  String? _error;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialText ?? '');
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Add Note',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _controller,
              maxLength: 25,
              decoration: InputDecoration(
                hintText: 'Enter note (max 25 chars)',
                errorText: _error,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                counterText: '',
              ),
              autofocus: true,
              onChanged: (val) {
                if (_error != null && val.length <= 25) {
                  setState(() => _error = null);
                }
              },
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF347928),
                  ),
                  onPressed: () {
                    final text = _controller.text.trim();
                    if (text.isEmpty) {
                      setState(() => _error = 'Note cannot be empty');
                      return;
                    }
                    if (text.length > 25) {
                      setState(() => _error = 'Max 25 characters');
                      return;
                    }
                    widget.onSave(text);
                    Navigator.pop(context);
                  },
                  child: const Text('Save'),
                ),
              ],
            )
          ],
        ),
      ),
    );
  }
}
