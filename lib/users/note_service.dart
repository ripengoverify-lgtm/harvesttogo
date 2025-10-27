import 'dart:convert';
import 'package:http/http.dart' as http;

class NoteService {
  final String apiUrl;
  NoteService(this.apiUrl);

  Future<List<Map<String, dynamic>>> getNotes({required String treeId, required int ipId}) async {
    final response = await http.get(Uri.parse('$apiUrl/get/get_notes.php?tree_id=$treeId&ip_id=$ipId'));
    if (response.statusCode == 200) {
      final decoded = json.decode(response.body);
      if (decoded['success'] == true && decoded['notes'] is List) {
        return List<Map<String, dynamic>>.from(decoded['notes']);
      }
    }
    return [];
  }

  Future<Map<String, dynamic>?> addNote({required String treeId, required int ipId, required String noteText}) async {
    final response = await http.post(
      Uri.parse('$apiUrl/add/add_note.php'),
      body: {
        'tree_id': treeId,
        'ip_id': ipId.toString(),
        'note_text': noteText,
      },
    );
    if (response.statusCode == 200) {
      final decoded = json.decode(response.body);
      if (decoded['success'] == true) {
        return decoded;
      }
    }
    return null;
  }

  Future<bool> editNote({required int noteId, required String noteText}) async {
    final response = await http.post(
      Uri.parse('$apiUrl/edit/edit_note.php'),
      body: {
        'note_id': noteId.toString(),
        'note_text': noteText,
      },
    );
    if (response.statusCode == 200) {
      final decoded = json.decode(response.body);
      return decoded['success'] == true;
    }
    return false;
  }

  Future<bool> deleteNote({required int noteId}) async {
    final response = await http.post(
      Uri.parse('$apiUrl/delete/delete_note.php'),
      body: {
        'note_id': noteId.toString(),
      },
    );
    if (response.statusCode == 200) {
      final decoded = json.decode(response.body);
      return decoded['success'] == true;
    }
    return false;
  }
}
