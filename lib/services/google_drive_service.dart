import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../core/api_schema.dart';
import '../models/entry_model.dart';

class GoogleDriveService {
  static const String _fileName = 'hisabati_data.json';
  static const String _appDataFolder = 'appDataFolder';

  String? _accessToken;
  String get acc => _accessToken.toString();

  void setAccessToken(String? token) {
    _accessToken = token;
  }

  void reset() {
    _accessToken = null;
  }

  Map<String, String> get _headers => {
        'Authorization': 'Bearer $_accessToken',
        'Content-Type': 'application/json',
      };

  /// البحث عن ملف Google Sheet غير محذوف في Google Drive
  Future<String?> findSpreadsheetByName(String fileName) async {
    if (_accessToken == null || _accessToken!.isEmpty) return null;
    try {
      final uri = Uri.https('www.googleapis.com', '/drive/v3/files', {
        'q':
            "name='$fileName' and mimeType='application/vnd.google-apps.spreadsheet' and trashed=false",
        'fields': 'files(id,name)',
        'orderBy': 'modifiedTime desc',
      });

      final response = await http.get(uri, headers: _headers);
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final files = (data['files'] as List?) ?? [];
        if (files.isNotEmpty) {
          return files.first['id'] as String;
        }
      } else {
        if (kDebugMode) {
          debugPrint(
            'Drive findSpreadsheet status ${response.statusCode}: ${response.body}',
          );
        }
      }
      return null;
    } catch (e) {
      if (kDebugMode) debugPrint('Drive findSpreadsheet error: $e');
      return null;
    }
  }

  /// مزامنة صلاحية المشاركة على ملف Google Sheet في Google Drive
  /// [role]: 'reader' للقراءة فقط، 'writer' للقراءة والكتابة، أو null لإلغاء المشاركة العامة
  Future<bool> syncFileSharingPermission(
    String fileId, {
    required String? role,
  }) async {
    if (_accessToken == null || _accessToken!.isEmpty) return false;
    try {
      // 1. جلب الصلاحيات الحالية للملف
      final listUri = Uri.https(
        'www.googleapis.com',
        '/drive/v3/files/$fileId/permissions',
        {'fields': 'permissions(id,type,role)'},
      );
      final listRes = await http.get(listUri, headers: _headers);

      String? existingAnyonePermId;
      String? existingAnyoneRole;

      if (listRes.statusCode == 200) {
        final data = jsonDecode(listRes.body) as Map<String, dynamic>;
        final permissions = (data['permissions'] as List?) ?? [];
        for (final p in permissions) {
          if (p['type'] == 'anyone') {
            existingAnyonePermId = p['id']?.toString();
            existingAnyoneRole = p['role']?.toString();
            break;
          }
        }
      }

      // 2. إذا كان المطلوب إلغاء المشاركة العامة (لا توجد أكواد فعالة)
      if (role == null) {
        if (existingAnyonePermId == null) return true;
        final delUri = Uri.https(
          'www.googleapis.com',
          '/drive/v3/files/$fileId/permissions/$existingAnyonePermId',
        );
        final delRes = await http.delete(delUri, headers: _headers);
        return delRes.statusCode == 204 || delRes.statusCode == 200;
      }

      // 3. إذا كانت الصلاحية مطابقة بالفعل
      if (existingAnyonePermId != null && existingAnyoneRole == role) {
        return true;
      }

      // 4. تحديث الصلاحية الموجودة إن وجدت
      if (existingAnyonePermId != null) {
        final patchUri = Uri.https(
          'www.googleapis.com',
          '/drive/v3/files/$fileId/permissions/$existingAnyonePermId',
        );
        final patchRes = await http.patch(
          patchUri,
          headers: _headers,
          body: jsonEncode({'role': role}),
        );
        if (patchRes.statusCode == 200) return true;
      }

      // 5. إنشاء صلاحية مشاركة جديدة
      final createUri = Uri.https(
        'www.googleapis.com',
        '/drive/v3/files/$fileId/permissions',
      );
      final createRes = await http.post(
        createUri,
        headers: _headers,
        body: jsonEncode({
          'type': 'anyone',
          'role': role,
        }),
      );
      if (kDebugMode && createRes.statusCode != 200) {
        debugPrint(
          'Drive createPermission status ${createRes.statusCode}: ${createRes.body}',
        );
      }
      return createRes.statusCode == 200;
    } catch (e) {
      if (kDebugMode) debugPrint('Drive syncFileSharingPermission error: $e');
      return false;
    }
  }

  // Find backup file in appDataFolder
  Future<String?> _findFileId() async {
    if (_accessToken == null || _accessToken!.isEmpty) return null;
    try {
      final uri = Uri.https('www.googleapis.com', '/drive/v3/files', {
        'spaces': _appDataFolder,
        'q': "name='$_fileName' and trashed=false",
        'fields': 'files(id,name)',
      });
      final response = await http.get(uri, headers: _headers);

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final files = data['files'] as List;
        if (files.isNotEmpty) {
          return files.first['id'] as String;
        }
      }
      return null;
    } catch (e) {
      if (kDebugMode) debugPrint('Drive findFile error: $e');
      return null;
    }
  }

  // Upload entries snapshot to Google Drive appDataFolder
  Future<bool> uploadEntries(List<EntryModel> entries) async {
    if (_accessToken == null || _accessToken!.isEmpty) return false;

    try {
      final jsonData = jsonEncode({
        'apiVersion': ApiSchema.currentApiVersion,
        'schema': 'hisabati.entries.v${ApiSchema.currentApiVersion}',
        'version': ApiSchema.currentApiVersion,
        'lastModified': DateTime.now().toIso8601String(),
        'entries': entries.map((e) => e.toJson()).toList(),
      });

      final existingFileId = await _findFileId();

      if (existingFileId != null) {
        final response = await http.patch(
          Uri.parse(
            'https://www.googleapis.com/upload/drive/v3/files/$existingFileId'
            '?uploadType=media',
          ),
          headers: _headers,
          body: jsonData,
        );

        return response.statusCode == 200;
      } else {
        const boundary = 'hisabati_boundary';
        final metadata = jsonEncode({
          'name': _fileName,
          'parents': [_appDataFolder],
          'mimeType': 'application/json',
        });

        final body = '--$boundary\r\n'
            'Content-Type: application/json; charset=UTF-8\r\n\r\n'
            '$metadata\r\n'
            '--$boundary\r\n'
            'Content-Type: application/json\r\n\r\n'
            '$jsonData\r\n'
            '--$boundary--';

        final response = await http.post(
          Uri.parse(
            'https://www.googleapis.com/upload/drive/v3/files'
            '?uploadType=multipart',
          ),
          headers: {
            'Authorization': 'Bearer $_accessToken',
            'Content-Type': 'multipart/related; boundary=$boundary',
          },
          body: body,
        );

        return response.statusCode == 200;
      }
    } catch (e) {
      if (kDebugMode) debugPrint('Drive upload error: $e');
      return false;
    }
  }

  // Download entries from Google Drive appDataFolder
  Future<List<EntryModel>?> downloadEntries() async {
    if (_accessToken == null || _accessToken!.isEmpty) return null;
    try {
      final fileId = await _findFileId();
      if (fileId == null) return [];

      final response = await http.get(
        Uri.parse(
          'https://www.googleapis.com/drive/v3/files/$fileId?alt=media',
        ),
        headers: _headers,
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final fileVersion = (data['apiVersion'] as num?)?.toInt() ??
            (data['version'] as num?)?.toInt() ??
            1;
        final entriesJson = (data['entries'] as List?) ?? [];
        return entriesJson
            .map(
              (e) => EntryModel.fromJson(
                Map<String, dynamic>.from(e as Map),
                fallbackVersion: fileVersion,
              ),
            )
            .toList();
      }
      return null;
    } catch (e) {
      if (kDebugMode) debugPrint('Drive download error: $e');
      return null;
    }
  }

  // Delete backup JSON file from Google Drive appDataFolder
  Future<bool> deleteAllData() async {
    if (_accessToken == null || _accessToken!.isEmpty) return false;
    try {
      final fileId = await _findFileId();
      if (fileId == null) return true;

      final response = await http.delete(
        Uri.parse(
          'https://www.googleapis.com/drive/v3/files/$fileId',
        ),
        headers: _headers,
      );

      return response.statusCode == 204 || response.statusCode == 200;
    } catch (e) {
      if (kDebugMode) debugPrint('Drive delete error: $e');
      return false;
    }
  }

  // Check if we can reach Drive API
  Future<bool> isAvailable() async {
    if (_accessToken == null || _accessToken!.isEmpty) return false;
    try {
      final response = await http.get(
        Uri.parse('https://www.googleapis.com/drive/v3/about?fields=user'),
        headers: _headers,
      );
      return response.statusCode == 200;
    } catch (e) {
      return false;
    }
  }
}
