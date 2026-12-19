enum UserRole {
  owner,
  invited,
}

enum UserPermission {
  readWrite,
  readOnly,
}

class UserModel {
  final String uid;
  final String email;
  final String displayName;
  final String photoUrl;
  final String? accessToken;
  final UserRole role;
  final UserPermission permission;
  final String? spreadsheetId;
  final String? accessCode;
  final String? codeLabel;
  final String? ownerName;
  final String? ownerEmail;

  UserModel({
    required this.uid,
    required this.email,
    this.displayName = '',
    this.photoUrl = '',
    this.accessToken,
    this.role = UserRole.owner,
    UserPermission? permission,
    this.spreadsheetId,
    this.accessCode,
    this.codeLabel,
    this.ownerName,
    this.ownerEmail,
  }) : permission = role == UserRole.owner
            ? UserPermission.readWrite
            : UserPermission.readOnly;

  bool get isOwner => role == UserRole.owner;
  bool get isInvited => role == UserRole.invited;

  /// المستخدمون الداخلون بالكود صلاحيتهم قراءة فقط دائماً، والكتابة للمالك فقط
  bool get canWrite => isOwner;
  bool get isReadOnly => !isOwner;
  bool get canManageCodes => isOwner;

  /// المعرف المستخدم لعزل بيانات قاعدة البيانات المحلية بين الحساب الشخصي والمساحات المشتركة
  String get workspaceId {
    if (isInvited && spreadsheetId != null && spreadsheetId!.isNotEmpty) {
      return 'shared_$spreadsheetId';
    }
    return uid;
  }

  String get permissionDisplayName {
    if (isOwner) return 'المالك (صلاحية كاملة)';
    return 'قراءة فقط (دخول بالكود)';
  }

  String get shortPermissionLabel {
    if (isOwner) return 'المالك';
    return 'قراءة فقط';
  }

  UserModel copyWith({
    String? uid,
    String? email,
    String? displayName,
    String? photoUrl,
    String? accessToken,
    UserRole? role,
    UserPermission? permission,
    String? spreadsheetId,
    String? accessCode,
    String? codeLabel,
    String? ownerName,
    String? ownerEmail,
  }) {
    final nextRole = role ?? this.role;
    return UserModel(
      uid: uid ?? this.uid,
      email: email ?? this.email,
      displayName: displayName ?? this.displayName,
      photoUrl: photoUrl ?? this.photoUrl,
      accessToken: accessToken ?? this.accessToken,
      role: nextRole,
      permission: nextRole == UserRole.owner
          ? UserPermission.readWrite
          : UserPermission.readOnly,
      spreadsheetId: spreadsheetId ?? this.spreadsheetId,
      accessCode: accessCode ?? this.accessCode,
      codeLabel: codeLabel ?? this.codeLabel,
      ownerName: ownerName ?? this.ownerName,
      ownerEmail: ownerEmail ?? this.ownerEmail,
    );
  }

  String get accountKey {
    if (isInvited && accessCode != null && accessCode!.isNotEmpty) {
      return 'code_${accessCode!.trim()}';
    }
    return 'owner_${email.isNotEmpty ? email.toLowerCase() : uid}';
  }

  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'email': email,
      'displayName': displayName,
      'photoUrl': photoUrl,
      'role': role.name,
      'permission': permission.name,
      'spreadsheetId': spreadsheetId,
      'accessCode': accessCode,
      'codeLabel': codeLabel,
      'ownerName': ownerName,
      'ownerEmail': ownerEmail,
    };
  }
}

class SavedAccountModel {
  final String accountKey;
  final String uid;
  final String email;
  final String displayName;
  final String photoUrl;
  final String? accessToken;
  final UserRole role;
  final String? spreadsheetId;
  final String? accessCode;
  final String? codeLabel;
  final String? ownerName;
  final String? ownerEmail;
  final DateTime lastUsedAt;

  SavedAccountModel({
    required this.accountKey,
    required this.uid,
    required this.email,
    required this.displayName,
    this.photoUrl = '',
    this.accessToken,
    required this.role,
    this.spreadsheetId,
    this.accessCode,
    this.codeLabel,
    this.ownerName,
    this.ownerEmail,
    DateTime? lastUsedAt,
  }) : lastUsedAt = lastUsedAt ?? DateTime.now();

  bool get isOwner => role == UserRole.owner;
  bool get isInvited => role == UserRole.invited;

  String get shortRoleLabel => isOwner ? 'المالك (Google)' : 'كود (قراءة فقط)';

  factory SavedAccountModel.fromUser(UserModel user) {
    return SavedAccountModel(
      accountKey: user.accountKey,
      uid: user.uid,
      email: user.email,
      displayName: user.displayName,
      photoUrl: user.photoUrl,
      accessToken: user.accessToken,
      role: user.role,
      spreadsheetId: user.spreadsheetId,
      accessCode: user.accessCode,
      codeLabel: user.codeLabel,
      ownerName: user.ownerName,
      ownerEmail: user.ownerEmail,
      lastUsedAt: DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() => {
        'accountKey': accountKey,
        'uid': uid,
        'email': email,
        'displayName': displayName,
        'photoUrl': photoUrl,
        'accessToken': accessToken,
        'role': role.name,
        'spreadsheetId': spreadsheetId,
        'accessCode': accessCode,
        'codeLabel': codeLabel,
        'ownerName': ownerName,
        'ownerEmail': ownerEmail,
        'lastUsedAt': lastUsedAt.toIso8601String(),
      };

  factory SavedAccountModel.fromJson(Map<String, dynamic> json) {
    final roleStr = json['role']?.toString() ?? UserRole.owner.name;
    return SavedAccountModel(
      accountKey: json['accountKey']?.toString() ?? '',
      uid: json['uid']?.toString() ?? '',
      email: json['email']?.toString() ?? '',
      displayName: json['displayName']?.toString() ?? '',
      photoUrl: json['photoUrl']?.toString() ?? '',
      accessToken: json['accessToken']?.toString(),
      role: roleStr == UserRole.invited.name
          ? UserRole.invited
          : UserRole.owner,
      spreadsheetId: json['spreadsheetId']?.toString(),
      accessCode: json['accessCode']?.toString(),
      codeLabel: json['codeLabel']?.toString(),
      ownerName: json['ownerName']?.toString(),
      ownerEmail: json['ownerEmail']?.toString(),
      lastUsedAt: DateTime.tryParse(json['lastUsedAt']?.toString() ?? '') ??
          DateTime.now(),
    );
  }
}
