import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:hisabati/controllers/dialog_helper.dart';
import 'package:hisabati/models/entry_model.dart';
import 'package:http/http.dart' as http;

class GoogleSheetsService {
  static const String _fileName = 'hisabati_sheet_db';
  String? _accessToken;
  String? _spreadsheetId;

  void setAccessToken(String token) {
    _accessToken = token;
  }

  Map<String, String> get _headers => {
        'Authorization': 'Bearer $_accessToken',
        'Content-Type': 'application/json',
      };

  // البحث عن الجدول أو إنشاؤه
  Future<String?> _getOrCreateSheetId() async {

    if (_accessToken == null) return null;
      
    if (_spreadsheetId != null) return _spreadsheetId;

    try {
      // 1. البحث عن الملف في Google Drive
      final searchRes = await http.get(
        Uri.parse(
          "https://www.googleapis.com/drive/v3/files?q=name='$_fileName' and mimeType='application/vnd.google-apps.spreadsheet'&fields=files(id)",
        ),
        headers: _headers,
      );

      if (searchRes.statusCode == 200) {
        final data = jsonDecode(searchRes.body);
        final files = data['files'] as List;
        if (files.isNotEmpty) {
          _spreadsheetId = files.first['id'];
          
          return _spreadsheetId;
        }
      }

      // 2. إنشاء الجدول إذا لم يتم العثور عليه
      final createRes = await http.post(
        Uri.parse('https://sheets.googleapis.com/v4/spreadsheets'),
        headers: _headers,
        body: jsonEncode({
  "properties": {
    "title": _fileName
  },
  "sheets": [
    {
      "properties": {
        "title": "Sheet1" // هنا تضع الاسم الذي تريده لورقة العمل الداخلية
      }
    }
  ]
}),
      );

      if (createRes.statusCode == 200) {
        final data = jsonDecode(createRes.body);
        _spreadsheetId = data['spreadsheetId'];
        
        return _spreadsheetId;
      }
    } catch (e) {

      if (kDebugMode) debugPrint('Sheet creation error: $e');
    }
    
    return null;
  }

  // إضافة سطر جديد وإرجاع رقم السطر
  Future<int?> appendRow(List<dynamic> rowData) async {
    final sheetId = await _getOrCreateSheetId();
      
    if (sheetId == null) return null;

    try {
      final response = await http.post(
        Uri.parse(
          'https://sheets.googleapis.com/v4/spreadsheets/$sheetId/values/Sheet1!A:A:append?valueInputOption=USER_ENTERED',
        ),
        headers: _headers,
        body: jsonEncode({
          "values": [rowData]
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final range = data['updates']['updatedRange'] as String;
        // استخراج رقم السطر من النص مثل "Sheet1!A15:I15"
        final match = RegExp(r'[A-Z]+(\d+)').firstMatch(range.split('!').last);
        if (match != null) {
          return int.parse(match.group(1)!);
        }
      }
    } catch (e) {
      if (kDebugMode) debugPrint('Append error: $e');
    }
    return null;
  }
  // التحقق من وجود المعرّف مباشرة باستخدام Google Visualization API
  Future<bool> isUploaded(EntryModel entryModel) async {
    final sheetId = await _getOrCreateSheetId();
    if (sheetId == null) return false;

    try {
      final modelId =entryModel.id.toString();
      
      // كتابة استعلام SQL: اختر العمود A عندما تكون قيمة العمود A تساوي المعرّف
      // استخدام علامات الاقتباس المفردة ' حول المعرّف لأنه نص داخل الاستعلام
     final query = "select A where A = $modelId";
      final encodedQuery = Uri.encodeComponent(query);

      final url = 'https://docs.google.com/spreadsheets/d/$sheetId/gviz/tq?tq=$encodedQuery&gid=0';

      // يفضل عدم تمرير headers مخصصة مع gviz إلا إذا كان الملف مخفياً تماماً وتطلب توكناً مختلفاً
      final response = await http.get(Uri.parse(url),headers: _headers);
      if (response.statusCode == 200) {
        final body = response.body;
        

        final jsonStart = body.indexOf('{');
        final jsonEnd = body.lastIndexOf('}');
        
        if (jsonStart != -1 && jsonEnd != -1) {
          final jsonString = body.substring(jsonStart, jsonEnd + 1);
          final data = jsonDecode(jsonString);
          
          // التحقق من وجود صفوف (Rows) مطابقة في النتيجة
          if (data['table'] != null && data['table']['rows'] != null) {
            final rows = data['table']['rows'] as List;
            return rows.isNotEmpty; // إذا كانت القائمة ليست فارغة، فالأيدي موجود مسبقاً
          }
        }
      }
    } catch (e) {
      if (kDebugMode) debugPrint('isUploaded gviz error: $e');
    }
    return false;
  }
  // تحديث حالة القيد (تغيير قيمة الخلية B في السطر المحدد إلى 0)
  Future<bool> updateRowStatus(int rowNumber, int status) async {
  final sheetId = await _getOrCreateSheetId();

  if (sheetId == null) return false;

  try {
    // افترضنا هنا أن العمود هو A، قم بتغييره للعمود المناسب لك بجدولك (مثلاً B أو C)
    final String range = 'Sheet1!H$rowNumber'; 

    final response = await http.put(
      Uri.parse(
        'https://sheets.googleapis.com/v4/spreadsheets/$sheetId/values/$range?valueInputOption=USER_ENTERED',
      ),
      headers: _headers,
      body: jsonEncode({
        "values": [[status]]
      }),
    );
    
    return response.statusCode == 200;
  } catch (e) {
    if (kDebugMode) debugPrint('Update status error: $e');
    return false;
  }
}

  // تنزيل كافة البيانات من الجدول
  Future<List<List<dynamic>>?> downloadAllRows() async {
    final sheetId = await _getOrCreateSheetId();
    if (sheetId == null) return null;

    try {
      final response = await http.get(
        Uri.parse(
          'https://sheets.googleapis.com/v4/spreadsheets/$sheetId/values/Sheet1',
        ),
        headers: _headers,
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['values'] != null) {
          return List<List<dynamic>>.from(data['values']);
        }
        return []; // الورقة فارغة
      }
    } catch (e) {
      if (kDebugMode) debugPrint('Download error: $e');
    }
    return null;
  }
 Future<List<EntryModel>?> fetchActiveRows() async {
    final sheetId = await _getOrCreateSheetId();
    if (sheetId == null) return null;

    try {
      const query = "select * where H = 1";
      final encodedQuery = Uri.encodeComponent(query);

      final url = 'https://docs.google.com/spreadsheets/d/$sheetId/gviz/tq?tq=$encodedQuery&gid=0';

      final response = await http.get(Uri.parse(url), headers: _headers);
      if (response.statusCode == 200) {
        final body = response.body;

        final jsonStart = body.indexOf('{');
        final jsonEnd = body.lastIndexOf('}');
        
        if (jsonStart != -1 && jsonEnd != -1) {
          final jsonString = body.substring(jsonStart, jsonEnd + 1);
          final data = jsonDecode(jsonString);
          
          if (data['table'] != null && data['table']['rows'] != null) {
            final rows = data['table']['rows'] as List;
            
            return rows.map((row) {
              final List<dynamic> cells = row['c'] as List? ?? [];
              final parsedRow = cells.map((cell) => cell?['v']).toList();
              return EntryModel.fromList(parsedRow);
            }).toList();
          }
        }
        return [];
      }
    } catch (e) {
      if (kDebugMode) debugPrint('fetchActiveRows gviz error: $e');
      showMsgDialog(message: e);
    }
    return null;
  }
  
}