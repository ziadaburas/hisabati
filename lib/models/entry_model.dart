class EntryModel {
  final String id;
  final int amount;
  final bool isCredit;
  final DateTime date;
  final String note;
  final String customerName;
  final DateTime createdAt;
  final int syncStatus; // 0 = synced, 1 = pending, 2 = deleted
  final int isActive; // تمت الإضافة هنا
  final int rowNumber; // الإضافة الجديدة هنا

  EntryModel({
    required this.id,
    required this.amount,
    required this.isCredit,
    required this.date,
    this.note = '',
    this.customerName = '',
    DateTime? createdAt,
    this.syncStatus = 1,
    this.isActive = 1, // القيمة الافتراضية 1
    this.rowNumber = 0, // القيمة الافتراضية 0 (تعبر عن false أو عدم الرفع بعد)
  }) : createdAt = createdAt ?? DateTime.now();

  factory EntryModel.fromMap(Map<String, dynamic> data) {
    return EntryModel(
      id: data['id'] as String? ?? '',
      amount: (data['amount'] as num?)?.toInt() ?? 0,
      isCredit: data['isCredit'] == 1 || data['isCredit'] == true,
      date: data['date'] != null
          ? DateTime.tryParse(data['date'].toString()) ?? DateTime.now()
          : DateTime.now(),
      note: data['note'] as String? ?? '',
      customerName: data['customerName'] as String? ?? '',
      createdAt: data['createdAt'] != null
          ? DateTime.tryParse(data['createdAt'].toString()) ?? DateTime.now()
          : DateTime.now(),
      syncStatus: data['syncStatus'] as int? ?? 0,
      isActive: data['isActive'] as int? ?? 1, // تمت الإضافة
      rowNumber: data['rowNumber'] as int? ?? 0, // الإضافة الجديدة
    );
  }

  List toList() => [
    id,
    amount,
    isCredit ? 1 : 0,
    date.toIso8601String(),
    note,
    customerName,
    createdAt.toIso8601String(),
    isActive, 
    "=ROW()",
  ];
  factory EntryModel.fromList(List<dynamic> list) {
    // دالة مساعدة لتحويل أي قيمة (رقم أو نص) إلى String صافي بدون كسور إذا كان رقماً صحيحاً
    String parseId(dynamic val) {
      if (val == null) return '';
      if (val is num) {
        // إذا كان رقم صحيح مثل 1.0 يحوله إلى "1" وليس "1.0"
        return val % 1 == 0 ? val.toInt().toString() : val.toString();
      }
      return val.toString();
    }

    // دالة مساعدة للتأكد من تحويل قيم double القادمة من جوجل إلى int بأمان
    int parseInt(dynamic val, int defaultValue) {
      if (val == null) return defaultValue;
      if (val is num) return val.toInt();
      return int.tryParse(val.toString()) ?? defaultValue;
    }

    return EntryModel(
      id: parseId(list[0]),
      amount: parseInt(list[1], 0),
      isCredit: list[2] == 1 || list[2] == true || parseInt(list[2], 0) == 1,
      date: list[3] != null
          ? DateTime.tryParse(list[3].toString()) ?? DateTime.now()
          : DateTime.now(),
      note: list[4]?.toString() ?? '',
      customerName: list[5]?.toString() ?? '',
      createdAt: list[6] != null
          ? DateTime.tryParse(list[6].toString()) ?? DateTime.now()
          : DateTime.now(),
      isActive: parseInt(list[7], 1),
      rowNumber: list.length > 8 ? parseInt(list[8], 0) : 0,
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
      'createdAt': createdAt.toIso8601String(),
      'syncStatus': syncStatus,
      'isActive': isActive, // تمت الإضافة
      'rowNumber': rowNumber, // الإضافة الجديدة
    };
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'amount': amount,
      'isCredit': isCredit,
      'date': date.toIso8601String(),
      'note': note,
      'customerName': customerName,
      'createdAt': createdAt.toIso8601String(),
      'isActive': isActive, // تمت الإضافة
      'rowNumber': rowNumber, // الإضافة الجديدة
    };
  }

  factory EntryModel.fromJson(Map<String, dynamic> data) {
    return EntryModel(
      id: data['id'] as String? ?? '',
      amount: (data['amount'] as num?)?.toInt() ?? 0,
      isCredit: data['isCredit'] == true,
      date: data['date'] != null
          ? DateTime.tryParse(data['date'].toString()) ?? DateTime.now()
          : DateTime.now(),
      note: data['note'] as String? ?? '',
      customerName: data['customerName'] as String? ?? '',
      createdAt: data['createdAt'] != null
          ? DateTime.tryParse(data['createdAt'].toString()) ?? DateTime.now()
          : DateTime.now(),
      syncStatus: 0,
      isActive: data['isActive'] as int? ?? 1, // تمت الإضافة
      rowNumber: data['rowNumber'] as int? ?? 0, // الإضافة الجديدة
    );
  }

  EntryModel copyWith({
    String? id,
    int? amount,
    bool? isCredit,
    DateTime? date,
    String? note,
    String? customerName,
    int? syncStatus,
    int? isActive, // تمت الإضافة
    int? rowNumber, // الإضافة الجديدة
  }) {
    return EntryModel(
      id: id ?? this.id,
      amount: amount ?? this.amount,
      isCredit: isCredit ?? this.isCredit,
      date: date ?? this.date,
      note: note ?? this.note,
      customerName: customerName ?? this.customerName,
      createdAt: createdAt,
      syncStatus: syncStatus ?? this.syncStatus,
      isActive: isActive ?? this.isActive, // تمت الإضافة
      rowNumber: rowNumber ?? this.rowNumber, // الإضافة الجديدة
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