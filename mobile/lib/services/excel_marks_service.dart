import 'dart:io';
import 'dart:typed_data';

import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';

import 'api_client.dart';

class ExcelMarksService {
  static Future<void> downloadTemplate(String sheetId) async {
    final bytes = await ApiClient.getBytes('/sheets/$sheetId/excel-template');
    final directory = await getApplicationDocumentsDirectory();
    final file = File('${directory.path}/campus_barta_marks_$sheetId.xlsx');
    await file.writeAsBytes(bytes, flush: true);
    final result = await OpenFilex.open(file.path);
    if (result.type != ResultType.done) {
      throw ApiException('Template saved, but no app could open the Excel file.');
    }
  }

  static Future<Map<String, dynamic>> preview({
    required String sheetId,
    required Uint8List bytes,
    required String filename,
  }) async {
    final response = await ApiClient.postFile(
      '/sheets/$sheetId/excel-preview',
      bytes: bytes,
      filename: filename,
    );
    if (response is! Map) {
      throw ApiException('Could not read the Excel validation response.');
    }
    return Map<String, dynamic>.from(response);
  }

  static Future<void> savePreview(Map<String, dynamic> preview) async {
    final target = preview['target'];
    final entries = preview['entries'];
    if (target is! String || entries is! List) {
      throw ApiException('The Excel preview is incomplete. Please upload again.');
    }
    await ApiClient.put(
      target,
      body: {'entries': entries},
    );
  }
}
