import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../core/api_schema.dart';
import '../models/access_code_model.dart';
import '../models/entry_model.dart';
import 'google_drive_service.dart';

class SheetsUnauthorizedException implements Exception {
  final String message;
  const SheetsUnauthorizedException([this.message = 'انتهت صلاحية جلسة Google']);

  @override
  String toString() => message;
}

class SheetsPermissionDeniedException implements Exception {
  final String message;
  const SheetsPermissionDeniedException([
    this.message = 'لا تملك صلاحية التعديل على هذا الملف',
  ]);

  @override
  String toString() => message;
}

enum AccessCodeValidationStatus {
  valid,
  invalid,
  revoked,
  noAccess,
  error,
}

class AccessCodeValidationResult {
  final AccessCodeValidationStatus status;
  final AccessCodeModel? code;
  final String message;

  const AccessCodeValidationResult({
    required this.status,
    this.code,
    this.message = '',
  });

  bool get isValid => status == AccessCodeValidationStatus.valid && code != null;
}

class GoogleSheetsService {
  static const String _fileName = 'hisabati_sheet_db';
  static const String entriesSheetName = 'Sheet1';
  static const String accessCodesSheetName = 'AccessCodes';

  final GoogleDriveService _driveService;

  GoogleSheetsService({GoogleDriveService? driveService})
      : _driveService = driveService ?? GoogleDriveService();

  String? _accessToken;
  String? _spreadsheetId;
  bool _accessCodesSheetVerified = false;
  SheetHeaderMap? _cachedEntriesHeaderMap;
  SheetHeaderMap? _cachedAccessCodesHeaderMap;

  String? get spreadsheetId => _spreadsheetId;

  void setAccessToken(String? token) {
    _accessToken = token;
    _driveService.setAccessToken(token);
  }

  void setSpreadsheetId(String? id) {
    if (_spreadsheetId != id) {
      _spreadsheetId = id;
      _accessCodesSheetVerified = false;
      _cachedEntriesHeaderMap = null;
      _cachedAccessCodesHeaderMap = null;
    }
  }

  void reset() {
    _accessToken = null;
    _spreadsheetId = null;
    _accessCodesSheetVerified = false;
    _cachedEntriesHeaderMap = null;
    _cachedAccessCodesHeaderMap = null;
  }

  Map<String, String> get _headers => {
        'Authorization': 'Bearer $_accessToken',
        'Content-Type': 'application/json',
      };

  void _checkStatusErrors(http.Response response) {
    if (response.statusCode == 401) {
      throw const SheetsUnauthorizedException();
    }
    if (response.statusCode == 403) {
      throw const SheetsPermissionDeniedException();
    }
  }

  /// البحث عن الجدول في Drive أو إنشاؤه (للمالك فقط)
  Future<String?> getOrCreateSheetId({bool createIfMissing = true}) async {
    if (_accessToken == null || _accessToken!.isEmpty) return null;
    if (_spreadsheetId != null && _spreadsheetId!.isNotEmpty) {
      return _spreadsheetId;
    }

    try {
      final existingId = await _driveService.findSpreadsheetByName(_fileName);
      if (existingId != null && existingId.isNotEmpty) {
        _spreadsheetId = existingId;
        return _spreadsheetId;
      }

      if (!createIfMissing) return null;

      final createRes = await http.post(
        Uri.parse('https://sheets.googleapis.com/v4/spreadsheets'),
        headers: _headers,
        body: jsonEncode({
          'properties': {'title': _fileName},
          'sheets': [
            {
              'properties': {'title': entriesSheetName},
            },
            {
              'properties': {'title': accessCodesSheetName},
            },
          ],
        }),
      );

      _checkStatusErrors(createRes);

      if (createRes.statusCode == 200) {
        final data = jsonDecode(createRes.body) as Map<String, dynamic>;
        _spreadsheetId = data['spreadsheetId'] as String?;

        if (_spreadsheetId != null) {
          final entryHeaders = ApiSchema.currentEntriesHeaders;
          final entryEndCol =
              ApiSchema.columnIndexToLetter(entryHeaders.length);
          await _writeRowRange(
            _spreadsheetId!,
            '$entriesSheetName!A1:${entryEndCol}1',
            entryHeaders,
          );
          _cachedEntriesHeaderMap = SheetHeaderMap.fromHeaderRow(entryHeaders);

          final codeHeaders = ApiSchema.currentAccessCodesHeaders;
          final codeEndCol = ApiSchema.columnIndexToLetter(codeHeaders.length);
          await _writeRowRange(
            _spreadsheetId!,
            '$accessCodesSheetName!A1:${codeEndCol}1',
            codeHeaders,
          );
          _cachedAccessCodesHeaderMap =
              SheetHeaderMap.fromHeaderRow(codeHeaders);
          _accessCodesSheetVerified = true;
        }
        return _spreadsheetId;
      }
    } on SheetsUnauthorizedException {
      rethrow;
    } catch (e) {
      if (kDebugMode) debugPrint('Sheet getOrCreateSheetId error: $e');
    }

    return null;
  }

  /// ضمان توافق رؤوس أعمدة Sheet1 مع الإصدار الحالي (ApiSchema.currentApiVersion)
  /// يضيف الأعمدة الجديدة تلقائياً على اليمين فقط دون المساس بالأعمدة القديمة أو ترتيبها
  Future<SheetHeaderMap> ensureEntriesSchema(String sheetId) async {
    if (_cachedEntriesHeaderMap != null) return _cachedEntriesHeaderMap!;

    try {
      final encodedRange = Uri.encodeComponent('$entriesSheetName!1:1');
      final res = await http.get(
        Uri.parse(
          'https://sheets.googleapis.com/v4/spreadsheets/$sheetId/values/$encodedRange?valueRenderOption=UNFORMATTED_VALUE',
        ),
        headers: _headers,
      );
      _checkStatusErrors(res);

      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        final values = (data['values'] as List?) ?? [];

        if (values.isEmpty || (values.first as List).isEmpty) {
          // ورقة جديدة فارغة -> نكتب رؤوس الإصدار الحالي
          final currentHeaders = ApiSchema.currentEntriesHeaders;
          final endCol = ApiSchema.columnIndexToLetter(currentHeaders.length);
          await _writeRowRange(
            sheetId,
            '$entriesSheetName!A1:${endCol}1',
            currentHeaders,
          );
          _cachedEntriesHeaderMap =
              SheetHeaderMap.fromHeaderRow(currentHeaders);
          return _cachedEntriesHeaderMap!;
        }

        final firstRow = List<dynamic>.from(values.first as List);
        if (_isEntriesHeaderRow(firstRow)) {
          final existingHeaders =
              firstRow.map((c) => c?.toString().trim() ?? '').toList();
          final existingLower =
              existingHeaders.map((e) => e.toLowerCase()).toSet();

          bool addedNewColumns = false;
          for (final col in ApiSchema.currentEntriesHeaders) {
            if (!existingLower.contains(col.toLowerCase())) {
              existingHeaders.add(col);
              existingLower.add(col.toLowerCase());
              addedNewColumns = true;
            }
          }

          if (addedNewColumns) {
            final endCol =
                ApiSchema.columnIndexToLetter(existingHeaders.length);
            await _writeRowRange(
              sheetId,
              '$entriesSheetName!A1:${endCol}1',
              existingHeaders,
            );
          }

          _cachedEntriesHeaderMap =
              SheetHeaderMap.fromHeaderRow(existingHeaders);
          return _cachedEntriesHeaderMap!;
        }

        // ورقة قديمة بدون صف رؤوس أعمدة -> استخدام التوافق الخلفي الآمن
        _cachedEntriesHeaderMap = SheetHeaderMap.legacyEntries();
        return _cachedEntriesHeaderMap!;
      }
    } on SheetsUnauthorizedException {
      rethrow;
    } on SheetsPermissionDeniedException {
      rethrow;
    } catch (e) {
      if (kDebugMode) debugPrint('ensureEntriesSchema error: $e');
    }

    _cachedEntriesHeaderMap = SheetHeaderMap.legacyEntries();
    return _cachedEntriesHeaderMap!;
  }

  /// التأكد من وجود ورقة AccessCodes ومزامنة رؤوسها مع الإصدار الحالي
  Future<SheetHeaderMap> ensureAccessCodesSchema({
    String? overrideSpreadsheetId,
  }) async {
    final sheetId = overrideSpreadsheetId ?? await getOrCreateSheetId();
    if (sheetId == null) return SheetHeaderMap.legacyAccessCodes();
    if (_cachedAccessCodesHeaderMap != null && overrideSpreadsheetId == null) {
      return _cachedAccessCodesHeaderMap!;
    }

    try {
      if (!_accessCodesSheetVerified || overrideSpreadsheetId != null) {
        final metaUri = Uri.https(
          'sheets.googleapis.com',
          '/v4/spreadsheets/$sheetId',
          {'fields': 'sheets.properties.title'},
        );
        final metaRes = await http.get(metaUri, headers: _headers);
        _checkStatusErrors(metaRes);

        if (metaRes.statusCode == 200) {
          final data = jsonDecode(metaRes.body) as Map<String, dynamic>;
          final sheets = (data['sheets'] as List?) ?? [];
          final hasCodesSheet = sheets.any(
            (s) => s['properties']?['title'] == accessCodesSheetName,
          );

          if (!hasCodesSheet) {
            final addRes = await http.post(
              Uri.parse(
                'https://sheets.googleapis.com/v4/spreadsheets/$sheetId:batchUpdate',
              ),
              headers: _headers,
              body: jsonEncode({
                'requests': [
                  {
                    'addSheet': {
                      'properties': {'title': accessCodesSheetName},
                    },
                  },
                ],
              }),
            );
            _checkStatusErrors(addRes);

            final headers = ApiSchema.currentAccessCodesHeaders;
            final endCol = ApiSchema.columnIndexToLetter(headers.length);
            await _writeRowRange(
              sheetId,
              '$accessCodesSheetName!A1:${endCol}1',
              headers,
            );
            final headerMap = SheetHeaderMap.fromHeaderRow(headers);
            if (overrideSpreadsheetId == null) {
              _accessCodesSheetVerified = true;
              _cachedAccessCodesHeaderMap = headerMap;
            }
            return headerMap;
          }
        }
      }

      // فحص وترقية رؤوس AccessCodes بإضافة أي أعمدة جديدة دون كسر القديمة
      final encodedRange = Uri.encodeComponent('$accessCodesSheetName!1:1');
      final res = await http.get(
        Uri.parse(
          'https://sheets.googleapis.com/v4/spreadsheets/$sheetId/values/$encodedRange?valueRenderOption=UNFORMATTED_VALUE',
        ),
        headers: _headers,
      );
      _checkStatusErrors(res);

      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        final values = (data['values'] as List?) ?? [];

        if (values.isEmpty || (values.first as List).isEmpty) {
          final headers = ApiSchema.currentAccessCodesHeaders;
          final endCol = ApiSchema.columnIndexToLetter(headers.length);
          await _writeRowRange(
            sheetId,
            '$accessCodesSheetName!A1:${endCol}1',
            headers,
          );
          final headerMap = SheetHeaderMap.fromHeaderRow(headers);
          if (overrideSpreadsheetId == null) {
            _accessCodesSheetVerified = true;
            _cachedAccessCodesHeaderMap = headerMap;
          }
          return headerMap;
        }

        final firstRow = List<dynamic>.from(values.first as List);
        if (_isCodesHeaderRow(firstRow)) {
          final existingHeaders =
              firstRow.map((c) => c?.toString().trim() ?? '').toList();
          final existingLower =
              existingHeaders.map((e) => e.toLowerCase()).toSet();

          bool addedNew = false;
          for (final col in ApiSchema.currentAccessCodesHeaders) {
            if (!existingLower.contains(col.toLowerCase())) {
              existingHeaders.add(col);
              existingLower.add(col.toLowerCase());
              addedNew = true;
            }
          }

          if (addedNew && overrideSpreadsheetId == null) {
            final endCol =
                ApiSchema.columnIndexToLetter(existingHeaders.length);
            await _writeRowRange(
              sheetId,
              '$accessCodesSheetName!A1:${endCol}1',
              existingHeaders,
            );
          }

          final headerMap = SheetHeaderMap.fromHeaderRow(existingHeaders);
          if (overrideSpreadsheetId == null) {
            _accessCodesSheetVerified = true;
            _cachedAccessCodesHeaderMap = headerMap;
          }
          return headerMap;
        }
      }
    } on SheetsUnauthorizedException {
      rethrow;
    } on SheetsPermissionDeniedException {
      rethrow;
    } catch (e) {
      if (kDebugMode) debugPrint('ensureAccessCodesSchema error: $e');
    }

    return SheetHeaderMap.legacyAccessCodes();
  }

  Future<bool> _writeRowRange(
    String sheetId,
    String range,
    List<dynamic> values,
  ) async {
    final encodedRange = Uri.encodeComponent(range);
    final res = await http.put(
      Uri.parse(
        'https://sheets.googleapis.com/v4/spreadsheets/$sheetId/values/$encodedRange?valueInputOption=USER_ENTERED',
      ),
      headers: _headers,
      body: jsonEncode({
        'values': [values],
      }),
    );
    _checkStatusErrors(res);
    return res.statusCode == 200;
  }

  // ==========================================================
  // عمليات القيود في Google Sheets API v4 (ديناميكية حسب الإصدار)
  // ==========================================================

  Future<List<List<dynamic>>?> downloadAllRows({
    bool createIfMissing = true,
  }) async {
    final sheetId = await getOrCreateSheetId(createIfMissing: createIfMissing);
    if (sheetId == null) return null;

    final encodedRange = Uri.encodeComponent('$entriesSheetName!A:ZZ');
    final response = await http.get(
      Uri.parse(
        'https://sheets.googleapis.com/v4/spreadsheets/$sheetId/values/$encodedRange?valueRenderOption=UNFORMATTED_VALUE',
      ),
      headers: _headers,
    );

    _checkStatusErrors(response);

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      if (data['values'] != null) {
        return List<List<dynamic>>.from(
          (data['values'] as List).map((r) => List<dynamic>.from(r as List)),
        );
      }
      return [];
    }
    return null;
  }

  bool _isEntriesHeaderRow(List<dynamic> row) {
    if (row.isEmpty) return false;
    final first = row[0]?.toString().trim().toLowerCase() ?? '';
    return first == 'id' || first == 'المعرف';
  }

  List<EntryModel> _parseActiveEntriesFromRows(List<List<dynamic>> rows) {
    if (rows.isEmpty) return [];

    final hasHeader = _isEntriesHeaderRow(rows.first);
    final headerMap = hasHeader
        ? SheetHeaderMap.fromHeaderRow(rows.first)
        : SheetHeaderMap.legacyEntries();

    final Map<String, EntryModel> activeById = {};
    final startIdx = hasHeader ? 1 : 0;

    for (int i = startIdx; i < rows.length; i++) {
      final row = rows[i];
      if (row.isEmpty) continue;

      final namedMap = headerMap.rowToMap(row);
      final entry = EntryModel.fromVersionedMap(
        namedMap,
        fallbackVersion: row.length <= 11 ? 1 : ApiSchema.currentApiVersion,
        sheetRowNumber: i + 1,
        defaultSyncStatus: 0,
      );
      if (entry.id.isEmpty) continue;

      if (entry.isActive == 1) {
        activeById[entry.id] = entry;
      } else if (entry.isActive == -1) {
        activeById.remove(entry.id);
      }
    }

    final result = activeById.values.toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    return result;
  }

  /// جلب كافة القيود الفعالة مع الترحيل التلقائي لأي إصدار بيانات (v1/v2/v3+)
  Future<List<EntryModel>?> fetchActiveRows({
    bool createIfMissing = false,
  }) async {
    final rows = await downloadAllRows(createIfMissing: createIfMissing);
    if (rows == null) return null;
    if (rows.isNotEmpty && _isEntriesHeaderRow(rows.first)) {
      _cachedEntriesHeaderMap = SheetHeaderMap.fromHeaderRow(rows.first);
    }
    return _parseActiveEntriesFromRows(rows);
  }

  /// بناء خريطة id -> آخر رقم صف (1-based) عبر أسماء الأعمدة الديناميكية
  Future<Map<String, int>> fetchEntryIdToRowMap({
    bool createIfMissing = true,
  }) async {
    final rows = await downloadAllRows(createIfMissing: createIfMissing);
    final Map<String, int> map = {};
    if (rows == null || rows.isEmpty) return map;

    final hasHeader = _isEntriesHeaderRow(rows.first);
    final headerMap = hasHeader
        ? SheetHeaderMap.fromHeaderRow(rows.first)
        : SheetHeaderMap.legacyEntries();
    final startIdx = hasHeader ? 1 : 0;

    for (int i = startIdx; i < rows.length; i++) {
      final row = rows[i];
      if (row.isEmpty) continue;

      final named = headerMap.rowToMap(row);
      final rawId = named['id'];
      if (rawId == null) continue;
      final id = rawId is num
          ? (rawId % 1 == 0 ? rawId.toInt().toString() : rawId.toString())
          : rawId.toString().trim();
      if (id.isEmpty) continue;

      final isActiveVal = named['isActive'] ?? 1;
      final isActive = isActiveVal is num
          ? isActiveVal.toInt()
          : (int.tryParse(isActiveVal.toString()) ?? 1);

      if (isActive == 1 || !map.containsKey(id)) {
        map[id] = i + 1;
      }
    }
    return map;
  }

  /// إضافة قيد جديد بمحاذاة ديناميكية مع رؤوس الورقة الحالية (يحفظ apiVersion و extraFields)
  Future<int?> appendEntry(EntryModel entry) async {
    final sheetId = await getOrCreateSheetId();
    if (sheetId == null) return null;

    final headerMap = await ensureEntriesSchema(sheetId);
    final alignedRow = headerMap.buildAlignedRow(
      entry.toSheetFieldMap(),
      extraFields: entry.extraFields,
    );
    final endCol = ApiSchema.columnIndexToLetter(headerMap.headers.length);

    final encodedRange = Uri.encodeComponent('$entriesSheetName!A:$endCol');
    final response = await http.post(
      Uri.parse(
        'https://sheets.googleapis.com/v4/spreadsheets/$sheetId/values/$encodedRange:append?valueInputOption=USER_ENTERED&insertDataOption=INSERT_ROWS',
      ),
      headers: _headers,
      body: jsonEncode({
        'values': [alignedRow],
      }),
    );

    _checkStatusErrors(response);

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final range = data['updates']?['updatedRange']?.toString() ?? '';
      final match = RegExp(r'[A-Z]+(\d+)').firstMatch(range.split('!').last);
      if (match != null) {
        return int.parse(match.group(1)!);
      }
    }
    return null;
  }

  /// تحديث صف قيد كامل في مكانه بمحاذاة ديناميكية مع أعمدة الورقة
  Future<bool> updateEntryRow(int rowNumber, EntryModel entry) async {
    if (rowNumber <= 0) return false;
    final sheetId = await getOrCreateSheetId();
    if (sheetId == null) return false;

    final headerMap = await ensureEntriesSchema(sheetId);
    final alignedRow = headerMap.buildAlignedRow(
      entry.toSheetFieldMap(),
      extraFields: entry.extraFields,
    );
    final endCol = ApiSchema.columnIndexToLetter(headerMap.headers.length);

    return _writeRowRange(
      sheetId,
      '$entriesSheetName!A$rowNumber:$endCol$rowNumber',
      alignedRow,
    );
  }

  /// تحديث حالة القيد (isActive) عبر موقعه الديناميكي في الرؤوس
  Future<bool> updateRowStatus(int rowNumber, int status) async {
    if (rowNumber <= 0) return false;
    final sheetId = await getOrCreateSheetId();
    if (sheetId == null) return false;

    final headerMap = await ensureEntriesSchema(sheetId);
    final activeColLetter = headerMap.columnLetterFor('isActive', fallback: 'H');

    return _writeRowRange(
      sheetId,
      '$entriesSheetName!$activeColLetter$rowNumber',
      [status],
    );
  }

  /// حذف كافة القيود من Sheet1 مع الإبقاء على رؤوس الإصدار الحالي وورقة الأكواد
  Future<bool> clearAllEntries() async {
    final sheetId = await getOrCreateSheetId(createIfMissing: false);
    if (sheetId == null) return true;

    final encodedRange = Uri.encodeComponent('$entriesSheetName!A2:ZZ');
    final clearRes = await http.post(
      Uri.parse(
        'https://sheets.googleapis.com/v4/spreadsheets/$sheetId/values/$encodedRange:clear',
      ),
      headers: _headers,
      body: jsonEncode({}),
    );
    _checkStatusErrors(clearRes);

    final firstRow = await downloadAllRows(createIfMissing: false);
    if (firstRow != null &&
        firstRow.isNotEmpty &&
        !_isEntriesHeaderRow(firstRow[0])) {
      final clearAllRange = Uri.encodeComponent('$entriesSheetName!A:ZZ');
      await http.post(
        Uri.parse(
          'https://sheets.googleapis.com/v4/spreadsheets/$sheetId/values/$clearAllRange:clear',
        ),
        headers: _headers,
        body: jsonEncode({}),
      );
      final headers = ApiSchema.currentEntriesHeaders;
      final endCol = ApiSchema.columnIndexToLetter(headers.length);
      await _writeRowRange(
        sheetId,
        '$entriesSheetName!A1:${endCol}1',
        headers,
      );
      _cachedEntriesHeaderMap = SheetHeaderMap.fromHeaderRow(headers);
    }

    return clearRes.statusCode == 200;
  }

  // ==========================================================
  // القراءة العامة عبر CSV بدون حساب Google (ديناميكية حسب الإصدار)
  // ==========================================================

  Future<List<List<dynamic>>?> fetchPublicSheetCsvRows({
    required String spreadsheetId,
    required String sheetName,
  }) async {
    if (spreadsheetId.isEmpty) return null;
    try {
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final uri = Uri.https(
        'docs.google.com',
        '/spreadsheets/d/$spreadsheetId/gviz/tq',
        {
          'tqx': 'out:csv',
          'sheet': sheetName,
          '_t': timestamp.toString(),
        },
      );

      final response = await http.get(uri);
      if (response.statusCode == 401 || response.statusCode == 403) {
        throw const SheetsPermissionDeniedException(
          'لا يمكن الوصول إلى ملف الحساب. تأكد من أن المالك لم يوقف المشاركة.',
        );
      }
      if (response.statusCode != 200) return null;

      final body = utf8.decode(response.bodyBytes);
      final trimmed = body.trimLeft().toLowerCase();
      if (trimmed.startsWith('<!doctype html') || trimmed.startsWith('<html')) {
        throw const SheetsPermissionDeniedException(
          'ملف المالك غير متاح للمشاركة العامة حالياً.',
        );
      }

      return _parseCsv(body);
    } on SheetsPermissionDeniedException {
      rethrow;
    } catch (e) {
      if (kDebugMode) debugPrint('fetchPublicSheetCsvRows error: $e');
      return null;
    }
  }

  List<List<dynamic>> _parseCsv(String input) {
    final List<List<dynamic>> rows = [];
    if (input.isEmpty) return rows;

    List<dynamic> currentRow = [];
    final StringBuffer currentField = StringBuffer();
    bool inQuotes = false;

    for (int i = 0; i < input.length; i++) {
      final char = input[i];

      if (inQuotes) {
        if (char == '"') {
          if (i + 1 < input.length && input[i + 1] == '"') {
            currentField.write('"');
            i++;
          } else {
            inQuotes = false;
          }
        } else {
          currentField.write(char);
        }
      } else {
        if (char == '"') {
          inQuotes = true;
        } else if (char == ',') {
          currentRow.add(currentField.toString());
          currentField.clear();
        } else if (char == '\r') {
          continue;
        } else if (char == '\n') {
          currentRow.add(currentField.toString());
          currentField.clear();
          rows.add(currentRow);
          currentRow = [];
        } else {
          currentField.write(char);
        }
      }
    }

    if (currentField.isNotEmpty || currentRow.isNotEmpty) {
      currentRow.add(currentField.toString());
      rows.add(currentRow);
    }

    return rows;
  }

  /// جلب القيود الفعالة مباشرة بدون حساب Google مع دعم ترحيل الإصدارات
  Future<List<EntryModel>?> fetchPublicActiveRows(String spreadsheetId) async {
    final rows = await fetchPublicSheetCsvRows(
      spreadsheetId: spreadsheetId,
      sheetName: entriesSheetName,
    );
    if (rows == null) return null;
    return _parseActiveEntriesFromRows(rows);
  }

  // ==========================================================
  // عمليات أكواد الدخول (AccessCodes Sheet - ديناميكية حسب الإصدار)
  // ==========================================================

  bool _isCodesHeaderRow(List<dynamic> row) {
    if (row.isEmpty) return false;
    final first = row[0]?.toString().trim().toLowerCase() ?? '';
    return first == 'codeid' || first == 'token';
  }

  List<AccessCodeModel> _parseAccessCodesFromRows(List<List<dynamic>> rawRows) {
    if (rawRows.isEmpty) return [];

    final hasHeader = _isCodesHeaderRow(rawRows.first);
    final headerMap = hasHeader
        ? SheetHeaderMap.fromHeaderRow(rawRows.first)
        : SheetHeaderMap.legacyAccessCodes();
    final startIdx = hasHeader ? 1 : 0;

    final List<AccessCodeModel> codes = [];
    for (int i = startIdx; i < rawRows.length; i++) {
      final row = rawRows[i];
      if (row.isEmpty) continue;
      final named = headerMap.rowToMap(row);
      final model = AccessCodeModel.fromHeaderMap(named, rowNumber: i + 1);
      if (model.token.isNotEmpty) {
        codes.add(model);
      }
    }

    codes.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return codes;
  }

  Future<AccessCodeValidationResult> validateAccessCodePublic({
    required String spreadsheetId,
    required String token,
  }) async {
    try {
      final rawRows = await fetchPublicSheetCsvRows(
        spreadsheetId: spreadsheetId,
        sheetName: accessCodesSheetName,
      );

      if (rawRows == null) {
        return const AccessCodeValidationResult(
          status: AccessCodeValidationStatus.error,
          message: 'تعذر الاتصال بملف الحساب، تأكد من اتصال الإنترنت وصحة الكود.',
        );
      }

      final codes = _parseAccessCodesFromRows(rawRows);
      final normalizedToken = token.trim().toUpperCase();
      AccessCodeModel? matched;

      for (final c in codes) {
        if (c.token.toUpperCase() == normalizedToken) {
          matched = c;
          break;
        }
      }

      if (matched == null) {
        return const AccessCodeValidationResult(
          status: AccessCodeValidationStatus.invalid,
          message: 'كود الدخول غير صحيح أو غير موجود.',
        );
      }

      if (!matched.isActive) {
        return AccessCodeValidationResult(
          status: AccessCodeValidationStatus.revoked,
          code: matched,
          message: 'تم إيقاف هذا الكود من قبل المالك.',
        );
      }

      return AccessCodeValidationResult(
        status: AccessCodeValidationStatus.valid,
        code: matched,
        message: 'تم التحقق من الكود بنجاح',
      );
    } on SheetsPermissionDeniedException catch (e) {
      return AccessCodeValidationResult(
        status: AccessCodeValidationStatus.noAccess,
        message: e.message,
      );
    } catch (e) {
      if (kDebugMode) debugPrint('validateAccessCodePublic error: $e');
      return const AccessCodeValidationResult(
        status: AccessCodeValidationStatus.error,
        message: 'تعذر التحقق من الكود، تأكد من اتصال الإنترنت وصحة الكود.',
      );
    }
  }

  Future<List<AccessCodeModel>> fetchAccessCodes({
    String? overrideSpreadsheetId,
  }) async {
    final sheetId = overrideSpreadsheetId ?? await getOrCreateSheetId();
    if (sheetId == null) return [];

    if (overrideSpreadsheetId == null) {
      await ensureAccessCodesSchema();
    }

    final encodedRange = Uri.encodeComponent('$accessCodesSheetName!A:ZZ');
    final response = await http.get(
      Uri.parse(
        'https://sheets.googleapis.com/v4/spreadsheets/$sheetId/values/$encodedRange?valueRenderOption=UNFORMATTED_VALUE',
      ),
      headers: _headers,
    );

    _checkStatusErrors(response);
    if (response.statusCode != 200) return [];

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final rawRows = ((data['values'] as List?) ?? [])
        .map((r) => List<dynamic>.from(r as List))
        .toList();

    return _parseAccessCodesFromRows(rawRows);
  }

  Future<AccessCodeModel?> createAccessCode(AccessCodeModel code) async {
    final sheetId = await getOrCreateSheetId();
    if (sheetId == null) return null;

    final headerMap = await ensureAccessCodesSchema();
    final alignedRow = headerMap.buildAlignedRow(code.toSheetFieldMap());
    final endCol = ApiSchema.columnIndexToLetter(headerMap.headers.length);

    final encodedRange =
        Uri.encodeComponent('$accessCodesSheetName!A:$endCol');
    final response = await http.post(
      Uri.parse(
        'https://sheets.googleapis.com/v4/spreadsheets/$sheetId/values/$encodedRange:append?valueInputOption=USER_ENTERED&insertDataOption=INSERT_ROWS',
      ),
      headers: _headers,
      body: jsonEncode({
        'values': [alignedRow],
      }),
    );

    _checkStatusErrors(response);

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final range = data['updates']?['updatedRange']?.toString() ?? '';
      final match = RegExp(r'[A-Z]+(\d+)').firstMatch(range.split('!').last);
      final rowNum = match != null ? int.parse(match.group(1)!) : 0;

      await syncDriveSharingFromCodes();
      return code.copyWith(rowNumber: rowNum);
    }
    return null;
  }

  Future<bool> updateAccessCode(AccessCodeModel code) async {
    if (code.rowNumber <= 0) return false;
    final sheetId = await getOrCreateSheetId();
    if (sheetId == null) return false;

    final headerMap = await ensureAccessCodesSchema();
    final alignedRow = headerMap.buildAlignedRow(code.toSheetFieldMap());
    final endCol = ApiSchema.columnIndexToLetter(headerMap.headers.length);

    final ok = await _writeRowRange(
      sheetId,
      '$accessCodesSheetName!A${code.rowNumber}:$endCol${code.rowNumber}',
      alignedRow,
    );

    if (ok) {
      await syncDriveSharingFromCodes();
    }
    return ok;
  }

  Future<bool> syncDriveSharingFromCodes() async {
    final sheetId = await getOrCreateSheetId(createIfMissing: false);
    if (sheetId == null) return false;

    final codes = await fetchAccessCodes();
    final activeCodes = codes.where((c) => c.isActive).toList();

    if (activeCodes.isEmpty) {
      return _driveService.syncFileSharingPermission(sheetId, role: null);
    }

    return _driveService.syncFileSharingPermission(
      sheetId,
      role: 'reader',
    );
  }
}
