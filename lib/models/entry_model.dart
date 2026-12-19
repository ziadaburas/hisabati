import '../core/api_schema.dart';

class EntryModel {
  final String id;
  final int amount;
  final bool isCredit; // true = دخل, false = خرج
  final DateTime date;
  final String note;
  final String customerName;
  final String itemName; // الصنف (v2+)
  final int quantity; // الكمية (v2+, الافتراضي 1)
  final String paymentType; // نوع الدفع (v2+)
  final DateTime createdAt;
  final int syncStatus; // 0 = synced, 1 = pending, 2 = deleted
  final int isActive; // 1 = active, 0 = replaced, -1 = deleted
  final int rowNumber;
  final String updatedBy;
  final DateTime updatedAt;
  final int apiVersion; // إصدار هيكل البيانات
  final Map<String, dynamic> extraFields; // حفظ الحقول المستقبلية أو المحذوفة دون فقدان

  EntryModel({
    required this.id,
    required this.amount,
    required this.isCredit,
    required this.date,
    this.note = '',
    this.customerName = '',
    this.itemName = '',
    this.quantity = 1,
    this.paymentType = '',
    DateTime? createdAt,
    this.syncStatus = 1,
    this.isActive = 1,
    this.rowNumber = 0,
    this.updatedBy = '',
    DateTime? updatedAt,
    this.apiVersion = ApiSchema.currentApiVersion,
    Map<String, dynamic>? extraFields,
  })  : createdAt = createdAt ?? DateTime.now(),
        updatedAt = updatedAt ?? createdAt ?? DateTime.now(),
        extraFields = extraFields ?? const {};

  String get typeLabel => isCredit ? 'دخل' : 'خرج';

  /// التحويل من أي Map مسمّاة (SQLite / Google Sheets HeaderMap / JSON) مع تطبيق الترحيل التلقائي للإصدار
  factory EntryModel.fromVersionedMap(
    Map<String, dynamic> raw, {
    int? fallbackVersion,
    int? sheetRowNumber,
    int? defaultSyncStatus,
  }) {
    final data = ApiSchema.migrateEntryMap(raw, fallbackVersion: fallbackVersion);

    String parseId(dynamic val) {
      if (val == null) return '';
      if (val is num) {
        return val % 1 == 0 ? val.toInt().toString() : val.toString();
      }
      return val.toString().trim();
    }

    int parseInt(dynamic val, int defaultValue) {
      if (val == null) return defaultValue;
      if (val is num) return val.toInt();
      return int.tryParse(val.toString().trim()) ??
          double.tryParse(val.toString().trim())?.toInt() ??
          defaultValue;
    }

    final created = data['createdAt'] != null
        ? DateTime.tryParse(data['createdAt'].toString()) ?? DateTime.now()
        : DateTime.now();

    final qty = parseInt(data['quantity'], 1);
    final rawCredit = data['isCredit'];
    final isCredit = rawCredit == 1 ||
        rawCredit == true ||
        rawCredit?.toString().toLowerCase() == 'true' ||
        parseInt(rawCredit, 0) == 1;

    return EntryModel(
      id: parseId(data['id']),
      amount: parseInt(data['amount'], 0),
      isCredit: isCredit,
      date: data['date'] != null
          ? DateTime.tryParse(data['date'].toString()) ?? DateTime.now()
          : DateTime.now(),
      note: data['note']?.toString() ?? '',
      customerName: data['customerName']?.toString() ?? '',
      itemName: data['itemName']?.toString() ?? '',
      quantity: qty > 0 ? qty : 1,
      paymentType: data['paymentType']?.toString() ?? '',
      createdAt: created,
      syncStatus: defaultSyncStatus ?? parseInt(data['syncStatus'], 0),
      isActive: parseInt(data['isActive'], 1),
      rowNumber: sheetRowNumber ?? parseInt(data['rowNumber'], 0),
      updatedBy: data['updatedBy']?.toString() ?? '',
      updatedAt: data['updatedAt'] != null
          ? DateTime.tryParse(data['updatedAt'].toString()) ?? created
          : created,
      apiVersion: parseInt(data['apiVersion'], ApiSchema.currentApiVersion),
      extraFields: ApiSchema.parseExtraFields(
        data['extraFields'] ?? data['extraJson'],
      ),
    );
  }

  factory EntryModel.fromMap(Map<String, dynamic> data) =>
      EntryModel.fromVersionedMap(data);

  /// خريطة القيم الجاهزة للمحاذاة الديناميكية مع أي إصدار أعمدة في Google Sheets
  Map<String, dynamic> toSheetFieldMap() => {
        'id': id,
        'amount': amount,
        'isCredit': isCredit ? 1 : 0,
        'date': date.toIso8601String(),
        'note': note,
        'customerName': customerName,
        'createdAt': createdAt.toIso8601String(),
        'isActive': isActive,
        'rowNumber': '=ROW()',
        'updatedBy': updatedBy,
        'updatedAt': updatedAt.toIso8601String(),
        'itemName': itemName,
        'quantity': quantity > 0 ? quantity : 1,
        'paymentType': paymentType,
        'apiVersion': ApiSchema.currentApiVersion,
        'extraJson': ApiSchema.encodeExtraFields(extraFields),
      };

  List<dynamic> toList() => SheetHeaderMap.legacyEntries()
      .buildAlignedRow(toSheetFieldMap(), extraFields: extraFields);

  factory EntryModel.fromList(List<dynamic> list, {int? sheetRowNumber}) {
    final map = SheetHeaderMap.legacyEntries().rowToMap(list);
    return EntryModel.fromVersionedMap(
      map,
      fallbackVersion: list.length <= 11 ? 1 : ApiSchema.currentApiVersion,
      sheetRowNumber: sheetRowNumber,
      defaultSyncStatus: 0,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'amount': amount,
      'isCredit': isCredit ? 1 : 0,
      'date': date.toIso8601String(),
      'note': note,
      'customerName': customerName,
      'itemName': itemName,
      'quantity': quantity > 0 ? quantity : 1,
      'paymentType': paymentType,
      'createdAt': createdAt.toIso8601String(),
      'syncStatus': syncStatus,
      'isActive': isActive,
      'rowNumber': rowNumber,
      'updatedBy': updatedBy,
      'updatedAt': updatedAt.toIso8601String(),
      'apiVersion': apiVersion,
      'extraFields': ApiSchema.encodeExtraFields(extraFields),
    };
  }

  Map<String, dynamic> toJson() {
    return {
      ...extraFields,
      'id': id,
      'amount': amount,
      'isCredit': isCredit,
      'date': date.toIso8601String(),
      'note': note,
      'customerName': customerName,
      'itemName': itemName,
      'quantity': quantity > 0 ? quantity : 1,
      'paymentType': paymentType,
      'createdAt': createdAt.toIso8601String(),
      'isActive': isActive,
      'rowNumber': rowNumber,
      'updatedBy': updatedBy,
      'updatedAt': updatedAt.toIso8601String(),
      'apiVersion': apiVersion,
      if (extraFields.isNotEmpty) 'extraFields': extraFields,
    };
  }

  factory EntryModel.fromJson(
    Map<String, dynamic> data, {
    int? fallbackVersion,
  }) =>
      EntryModel.fromVersionedMap(
        data,
        fallbackVersion: fallbackVersion,
        defaultSyncStatus: 0,
      );

  EntryModel copyWith({
    String? id,
    int? amount,
    bool? isCredit,
    DateTime? date,
    String? note,
    String? customerName,
    String? itemName,
    int? quantity,
    String? paymentType,
    DateTime? createdAt,
    int? syncStatus,
    int? isActive,
    int? rowNumber,
    String? updatedBy,
    DateTime? updatedAt,
    int? apiVersion,
    Map<String, dynamic>? extraFields,
  }) {
    return EntryModel(
      id: id ?? this.id,
      amount: amount ?? this.amount,
      isCredit: isCredit ?? this.isCredit,
      date: date ?? this.date,
      note: note ?? this.note,
      customerName: customerName ?? this.customerName,
      itemName: itemName ?? this.itemName,
      quantity: quantity ?? this.quantity,
      paymentType: paymentType ?? this.paymentType,
      createdAt: createdAt ?? this.createdAt,
      syncStatus: syncStatus ?? this.syncStatus,
      isActive: isActive ?? this.isActive,
      rowNumber: rowNumber ?? this.rowNumber,
      updatedBy: updatedBy ?? this.updatedBy,
      updatedAt: updatedAt ?? this.updatedAt,
      apiVersion: apiVersion ?? this.apiVersion,
      extraFields: extraFields ?? this.extraFields,
    );
  }
}

class CustomerSummary {
  final String name;
  final double totalCredit;
  final double totalDebit;
  final int entryCount;

  CustomerSummary({
    required this.name,
    required this.totalCredit,
    required this.totalDebit,
    required this.entryCount,
  });

  double get balance => totalCredit - totalDebit;
}
