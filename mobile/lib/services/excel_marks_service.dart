import 'dart:io';
import 'dart:typed_data';

import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';

import 'api_client.dart';

class ExcelMarksService {
  static Future<void> downloadTemplate(String sheetId, {String? componentKey, String? part}) async {
    final queryParameters = <String, String>{
      if (componentKey != null) 'component_key': componentKey,
      if (part != null) 'part': part.toUpperCase(),
    };
    final query = queryParameters.isEmpty
        ? ''
        : '?${queryParameters.entries.map((entry) => '${entry.key}=${Uri.encodeQueryComponent(entry.value)}').join('&')}';
    final bytes = await ApiClient.getBytes('/sheets/$sheetId/excel-template$query');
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
    String? componentKey,
    String? part,
  }) async {
    final queryParameters = <String, String>{
      if (componentKey != null) 'component_key': componentKey,
      if (part != null) 'part': part.toUpperCase(),
    };
    final query = queryParameters.isEmpty
        ? ''
        : '?${queryParameters.entries.map((entry) => '${entry.key}=${Uri.encodeQueryComponent(entry.value)}').join('&')}';
    final response = await ApiClient.postFile(
      '/sheets/$sheetId/excel-preview$query',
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
    final rawEntries = preview['entries'];
    if (target is! String || rawEntries is! List || rawEntries.isEmpty) {
      throw ApiException('The Excel preview is incomplete. Please upload again.');
    }

    // Theory and final-part preview rows contain marks under a nested "values"
    // object, while the marks API expects each mark field at the entry's top level.
    // Sessional component rows already use the API's {student_id, mark} shape.
    final entries = preview['course_type'] == 'theory'
        ? rawEntries.map((rawEntry) {
            if (rawEntry is! Map ||
                rawEntry['student_id'] is! String ||
                rawEntry['values'] is! Map ||
                (rawEntry['values'] as Map).isEmpty) {
              throw ApiException('The Excel preview contains an invalid marks row. Please upload again.');
            }
            return <String, dynamic>{
              'student_id': rawEntry['student_id'],
              ...Map<String, dynamic>.from(rawEntry['values'] as Map),
            };
          }).toList()
        : rawEntries;

    await ApiClient.put(
      target,
      body: {'entries': entries},
    );
  }
}
