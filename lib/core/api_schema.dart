import 'dart:convert';

/// سجل إصدارات البيانات (API / Schema Versioning)
/// يضمن التوافق الخلفي والأمامي عند إضافة أو حذف أو تعديل الحقول مستقبلاً
/// دون تعارض مع البيانات القديمة في Google Sheets أو Google Drive أو SQLite.
class ApiSchema {
  /// الإصدار الحالي لهيكل البيانات
  /// v1: id, amount, isCredit, date, note, customerName, createdAt, isActive, rowNumber, updatedBy, updatedAt
  /// v2: + itemName, quantity, paymentType, apiVersion, extraJson
  static const int currentApiVersion = 2;

  /// أسماء الأعمدة الرسمية لكل إصدار من إصدارات جدول القيود
  static const Map<int, List<String>> entriesColumnsByVersion = {
    1: [
      'id',
      'amount',
      'isCredit',
      'date',
      'note',
      'customerName',
      'createdAt',
      'isActive',
      'rowNumber',
      'updatedBy',
      'updatedAt',
    ],
    2: [
      'id',
      'amount',
      'isCredit',
      'date',
      'note',
      'customerName',
      'createdAt',
      'isActive',
      'rowNumber',
      'updatedBy',
      'updatedAt',
      'itemName',
      'quantity',
      'paymentType',
      'apiVersion',
      'extraJson',
    ],
  };

  /// أسماء الأعمدة الرسمية لكل إصدار من جدول أكواد الدخول
  static const Map<int, List<String>> accessCodesColumnsByVersion = {
    1: [
      'codeId',
      'token',
      'label',
      'permission',
      'isActive',
      'createdAt',
      'usedByEmail',
      'ownerEmail',
      'ownerName',
    ],
    2: [
      'codeId',
      'token',
      'label',
      'permission',
      'isActive',
      'createdAt',
      'usedByEmail',
      'ownerEmail',
      'ownerName',
      'apiVersion',
    ],
  };

  static List<String> get currentEntriesHeaders =>
      List<String>.unmodifiable(entriesColumnsByVersion[currentApiVersion]!);

  static List<String> get v1EntriesHeaders =>
      List<String>.unmodifiable(entriesColumnsByVersion[1]!);

  static List<String> get currentAccessCodesHeaders =>
      List<String>.unmodifiable(
        accessCodesColumnsByVersion[currentApiVersion]!,
      );

  /// الحقول الأساسية المعروفة في الإصدار الحالي (أي حقل آخر يُحفظ تلقائياً في extraFields)
  static const Set<String> knownEntryKeys = {
    'id',
    'amount',
    'isCredit',
    'date',
    'note',
    'customerName',
    'createdAt',
    'isActive',
    'rowNumber',
    'updatedBy',
    'updatedAt',
    'itemName',
    'quantity',
    'paymentType',
    'apiVersion',
    'extraJson',
    'extraFields',
    'syncStatus',
    'userId',
  };

  /// تحويل رقم العمود (1-based) إلى حرف عمود في Google Sheets (مثل 1 -> A، 16 -> P، 27 -> AA)
  static String columnIndexToLetter(int oneBasedIndex) {
    int col = oneBasedIndex < 1 ? 1 : oneBasedIndex;
    final buffer = StringBuffer();
    while (col > 0) {
      final rem = (col - 1) % 26;
      buffer.writeCharCode(65 + rem);
      col = (col - 1) ~/ 26;
    }
    return buffer.toString().split('').reversed.join();
  }

  /// استخراج extraFields بأمان من JSON أو Map
  static Map<String, dynamic> parseExtraFields(dynamic raw) {
    if (raw == null) return {};
    if (raw is Map<String, dynamic>) return Map<String, dynamic>.from(raw);
    if (raw is Map) {
      return raw.map((k, v) => MapEntry(k.toString(), v));
    }
    if (raw is String && raw.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          return decoded.map((k, v) => MapEntry(k.toString(), v));
        }
      } catch (_) {}
    }
    return {};
  }

  static String encodeExtraFields(Map<String, dynamic> extra) {
    if (extra.isEmpty) return '';
    try {
      return jsonEncode(extra);
    } catch (_) {
      return '';
    }
  }

  /// ترحيل أي سجل قيد (سواء قادم من v1 أو v2 أو إصدار أحدث مستقبلي)
  /// إلى صيغة موحدة متوافقة مع الإصدار الحالي دون فقدان أي حقول قديمة أو مستقبلية
  static Map<String, dynamic> migrateEntryMap(
    Map<String, dynamic> raw, {
    int? fallbackVersion,
  }) {
    final map = Map<String, dynamic>.from(raw);

    // 1. تحديد إصدار السجل الأصلي
    int incomingVersion = _parseInt(map['apiVersion'], fallbackVersion ?? 1);
    if (incomingVersion < 1) incomingVersion = 1;

    // 2. دمج أي حقول غير معروفة أو محذوفة مستقبلاً داخل extraFields لمنع فقدان البيانات
    final Map<String, dynamic> extra = parseExtraFields(
      map['extraFields'] ?? map['extraJson'],
    );
    for (final entry in raw.entries) {
      if (!knownEntryKeys.contains(entry.key) &&
          entry.value != null &&
          entry.value.toString().isNotEmpty) {
        extra[entry.key] = entry.value;
      }
    }

    // 3. ترحيل تدريجي من v1 إلى v2 (ويمكن إضافة v2 -> v3 هنا مستقبلاً بسهولة)
    if (incomingVersion < 2) {
      map.putIfAbsent('itemName', () => '');
      map.putIfAbsent('quantity', () => 1);
      map.putIfAbsent('paymentType', () => '');
      map.putIfAbsent('updatedBy', () => '');
      map.putIfAbsent('updatedAt', () => map['createdAt']);
    }

    // ضمان القيم الافتراضية الآمنة حتى لو حُذفت أعمدة أو كانت فارغة
    map['itemName'] = (map['itemName'] ?? '').toString();
    final qty = _parseInt(map['quantity'], 1);
    map['quantity'] = qty > 0 ? qty : 1;
    map['paymentType'] = (map['paymentType'] ?? '').toString();
    map['updatedBy'] = (map['updatedBy'] ?? '').toString();
    map['apiVersion'] = incomingVersion;
    map['extraFields'] = extra;

    return map;
  }

  static int _parseInt(dynamic val, int fallback) {
    if (val == null) return fallback;
    if (val is num) return val.toInt();
    return int.tryParse(val.toString().trim()) ??
        double.tryParse(val.toString().trim())?.toInt() ??
        fallback;
  }
}

/// خريطة ديناميكية تربط أسماء أعمدة ورقة Google Sheets بمواقعها الفعلية
/// بحيث لا يتأثر التطبيق لو تمت إضافة أعمدة أو حذفها أو تغيير ترتيبها
class SheetHeaderMap {
  final List<String> headers;
  final Map<String, int> _nameToIndex;
  final bool hasExplicitHeaderRow;

  SheetHeaderMap._(
    this.headers,
    this._nameToIndex, {
    required this.hasExplicitHeaderRow,
  });

  factory SheetHeaderMap.fromHeaderRow(List<dynamic> headerRow) {
    final normalizedHeaders =
        headerRow.map((cell) => cell?.toString().trim() ?? '').toList();
    final map = <String, int>{};
    for (int i = 0; i < normalizedHeaders.length; i++) {
      final name = normalizedHeaders[i];
      if (name.isNotEmpty) {
        map[name] = i;
        map[name.toLowerCase()] = i;
      }
    }
    return SheetHeaderMap._(
      normalizedHeaders,
      map,
      hasExplicitHeaderRow: true,
    );
  }

  /// خطة توافق للبيانات القديمة التي لا تحتوي على صف رؤوس أعمدة
  factory SheetHeaderMap.legacyEntries() {
    final headers = ApiSchema.currentEntriesHeaders;
    final map = <String, int>{};
    for (int i = 0; i < headers.length; i++) {
      map[headers[i]] = i;
      map[headers[i].toLowerCase()] = i;
    }
    return SheetHeaderMap._(headers, map, hasExplicitHeaderRow: false);
  }

  factory SheetHeaderMap.legacyAccessCodes() {
    final headers = ApiSchema.currentAccessCodesHeaders;
    final map = <String, int>{};
    for (int i = 0; i < headers.length; i++) {
      map[headers[i]] = i;
      map[headers[i].toLowerCase()] = i;
    }
    return SheetHeaderMap._(headers, map, hasExplicitHeaderRow: false);
  }

  int? indexOf(String columnName) =>
      _nameToIndex[columnName] ?? _nameToIndex[columnName.toLowerCase()];

  /// حرف العمود (مثل H) لاسم عمود معين، مع بديل آمن إن لم يوجد
  String columnLetterFor(String columnName, {String fallback = 'H'}) {
    final idx = indexOf(columnName);
    if (idx == null) return fallback;
    return ApiSchema.columnIndexToLetter(idx + 1);
  }

  /// تحويل صف خام من Google Sheets إلى Map مسمّاة بالحقول
  Map<String, dynamic> rowToMap(List<dynamic> row) {
    final result = <String, dynamic>{};
    for (int i = 0; i < headers.length && i < row.length; i++) {
      final key = headers[i];
      if (key.isEmpty) continue;
      result[key] = row[i];
    }
    // في حال وجود خلايا إضافية أبعد من الرؤوس المعروفة نحتفظ بها أيضاً
    if (row.length > headers.length) {
      for (int i = headers.length; i < row.length; i++) {
        final v = row[i];
        if (v != null && v.toString().isNotEmpty) {
          result['col_${i + 1}'] = v;
        }
      }
    }
    return result;
  }

  /// بناء صف متوافق تماماً مع ترتيب الأعمدة الحالي في الورقة (مع الحفاظ على الحقول الإضافية)
  List<dynamic> buildAlignedRow(
    Map<String, dynamic> fieldValues, {
    Map<String, dynamic> extraFields = const {},
  }) {
    final row = <dynamic>[];
    for (final colName in headers) {
      if (colName.isEmpty) {
        row.add('');
      } else if (fieldValues.containsKey(colName)) {
        row.add(fieldValues[colName] ?? '');
      } else if (extraFields.containsKey(colName)) {
        // الحفاظ على قيمة عمود قديم/محذوف أو مستقبلي بدون مسحه!
        row.add(extraFields[colName] ?? '');
      } else {
        row.add('');
      }
    }
    return row;
  }
}
