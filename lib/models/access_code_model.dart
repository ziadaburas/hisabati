import '../core/api_schema.dart';
import 'user_model.dart';

class ParsedAccessCode {
  final String spreadsheetId;
  final String token;

  const ParsedAccessCode({
    required this.spreadsheetId,
    required this.token,
  });

  String get normalizedCode => 'HSB.$spreadsheetId.$token';
}

class AccessCodeModel {
  final String codeId;
  final String token;
  final String label;
  final UserPermission permission;
  final bool isActive;
  final DateTime createdAt;
  final String usedByEmail;
  final String ownerEmail;
  final String ownerName;
  final int rowNumber;
  final int apiVersion;

  const AccessCodeModel({
    required this.codeId,
    required this.token,
    required this.label,
    required this.permission,
    this.isActive = true,
    required this.createdAt,
    this.usedByEmail = '',
    this.ownerEmail = '',
    this.ownerName = '',
    this.rowNumber = 0,
    this.apiVersion = ApiSchema.currentApiVersion,
  });

  String buildFullCode(String spreadsheetId) => 'HSB.$spreadsheetId.$token';

  String get permissionCode =>
      permission == UserPermission.readWrite ? 'read_write' : 'read_only';

  String get permissionArabic =>
      permission == UserPermission.readWrite ? 'قراءة وكتابة' : 'قراءة فقط';

  static UserPermission parsePermission(dynamic raw) {
    final value = raw?.toString().trim().toLowerCase() ?? '';
    if (value == 'read_write' || value == 'readwrite' || value == 'write') {
      return UserPermission.readWrite;
    }
    return UserPermission.readOnly;
  }

  static ParsedAccessCode? parseFullCode(String input) {
    final cleaned = input.trim().replaceAll(RegExp(r'\s+'), '');
    if (cleaned.isEmpty) return null;

    final parts = cleaned.split('.');
    if (parts.length != 3) return null;
    if (parts[0].toUpperCase() != 'HSB') return null;

    final spreadsheetId = parts[1].trim();
    final token = parts[2].trim().toUpperCase();

    if (spreadsheetId.length < 10 || token.length < 4) return null;
    if (!RegExp(r'^[a-zA-Z0-9_-]+$').hasMatch(spreadsheetId)) return null;
    if (!RegExp(r'^[A-Z0-9]+$').hasMatch(token)) return null;

    return ParsedAccessCode(
      spreadsheetId: spreadsheetId,
      token: token,
    );
  }

  Map<String, dynamic> toSheetFieldMap() => {
        'codeId': codeId,
        'token': token,
        'label': label,
        'permission': permissionCode,
        'isActive': isActive ? 1 : 0,
        'createdAt': createdAt.toIso8601String(),
        'usedByEmail': usedByEmail,
        'ownerEmail': ownerEmail,
        'ownerName': ownerName,
        'apiVersion': apiVersion,
      };

  List<dynamic> toSheetRow() =>
      SheetHeaderMap.legacyAccessCodes().buildAlignedRow(toSheetFieldMap());

  factory AccessCodeModel.fromHeaderMap(
    Map<String, dynamic> map, {
    int rowNumber = 0,
  }) {
    String str(String key) => map[key]?.toString().trim() ?? '';

    int parseInt(String key, int fallback) {
      final val = map[key];
      if (val == null) return fallback;
      if (val is num) return val.toInt();
      return int.tryParse(val.toString().trim()) ?? fallback;
    }

    return AccessCodeModel(
      codeId: str('codeId'),
      token: str('token').toUpperCase(),
      label: str('label'),
      permission: parsePermission(str('permission')),
      isActive: parseInt('isActive', 1) == 1,
      createdAt: DateTime.tryParse(str('createdAt')) ?? DateTime.now(),
      usedByEmail: str('usedByEmail'),
      ownerEmail: str('ownerEmail'),
      ownerName: str('ownerName'),
      rowNumber: rowNumber,
      apiVersion: parseInt('apiVersion', 1),
    );
  }

  factory AccessCodeModel.fromSheetRow(List<dynamic> row, {int rowNumber = 0}) {
    final map = SheetHeaderMap.legacyAccessCodes().rowToMap(row);
    return AccessCodeModel.fromHeaderMap(map, rowNumber: rowNumber);
  }

  AccessCodeModel copyWith({
    String? codeId,
    String? token,
    String? label,
    UserPermission? permission,
    bool? isActive,
    DateTime? createdAt,
    String? usedByEmail,
    String? ownerEmail,
    String? ownerName,
    int? rowNumber,
    int? apiVersion,
  }) {
    return AccessCodeModel(
      codeId: codeId ?? this.codeId,
      token: token ?? this.token,
      label: label ?? this.label,
      permission: permission ?? this.permission,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt ?? this.createdAt,
      usedByEmail: usedByEmail ?? this.usedByEmail,
      ownerEmail: ownerEmail ?? this.ownerEmail,
      ownerName: ownerName ?? this.ownerName,
      rowNumber: rowNumber ?? this.rowNumber,
      apiVersion: apiVersion ?? this.apiVersion,
    );
  }
}
