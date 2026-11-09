import 'dart:convert';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import '../../services/firebase/admin_api_service.dart';

class MemberExcelService {
  static Future<({String name, Uint8List bytes})?> pick() async {
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: ['xlsx', 'csv'],
    );
    if (file == null) return null;
    final size = await file.length();
    if (size == null || size == 0 || size > 5 * 1024 * 1024) {
      throw const AdminApiException('invalid_file');
    }
    final bytes = await file.readAsBytes();
    if (bytes.length > 5 * 1024 * 1024) {
      throw const AdminApiException('invalid_file');
    }
    return (name: file.name, bytes: bytes);
  }

  static String csvCell(Object? value) {
    var text = value?.toString() ?? '';
    // Neutralize spreadsheet formulas even when preceded by spaces/control characters.
    if (RegExp(r'^[\s\x00-\x1f]*[=+@-]').hasMatch(text)) text = "'$text";
    return '"${text.replaceAll('"', '""')}"';
  }

  static Future<bool> export(
    String name,
    List<String> columns,
    List<Map<String, dynamic>> rows,
  ) async {
    final lines = <String>[columns.map(csvCell).join(',')];
    for (final row in rows) {
      lines.add(
        columns
            .map(
              (key) => csvCell(
                row[key] is List ? (row[key] as List).join('; ') : row[key],
              ),
            )
            .join(','),
      );
    }
    final uri = await FilePicker.saveFile(
      fileName: name,
      bytes: Uint8List.fromList(utf8.encode('\uFEFF${lines.join('\r\n')}')),
      mimeType: 'text/csv',
      type: FileType.custom,
      allowedExtensions: ['csv'],
    );
    return uri != null;
  }
}
