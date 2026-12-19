import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../controllers/dialog_helper.dart';
import '../controllers/entries_controller.dart';
import '../core/app_routes.dart';
import '../models/access_code_model.dart';
import '../models/user_model.dart';
import 'google_sheets_service.dart';
import 'sync_service.dart';

class AuthService extends GetxService {
  static const String _prefRole = 'hisabati_user_role';
  static const String _prefActiveOwnerKey = 'hisabati_active_owner_key';
  static const String _prefSpreadsheetId = 'hisabati_spreadsheet_id';
  static const String _prefAccessCode = 'hisabati_access_code';
  static const String _prefCodeLabel = 'hisabati_code_label';
  static const String _prefOwnerName = 'hisabati_owner_name';
  static const String _prefOwnerEmail = 'hisabati_owner_email';
  static const String _prefCodeUid = 'hisabati_code_uid';
  static const String _prefCodeDisplayName = 'hisabati_code_display_name';
  static const String _prefCodeEmail = 'hisabati_code_email';
  static const String _prefSavedAccounts = 'hisabati_saved_accounts_v1';

  static const MethodChannel _tokenChannel =
      MethodChannel('hisabati/google_token');

  static const List<String> _googleScopes = [
    'email',
    'https://www.googleapis.com/auth/drive.file',
    'https://www.googleapis.com/auth/drive.appdata',
  ];

  final FirebaseAuth _auth = FirebaseAuth.instance;
  final GoogleSignIn _googleSignIn = GoogleSignIn(
    scopes: _googleScopes,
  );

  final Rx<UserModel?> user = Rx<UserModel?>(null);
  final RxList<SavedAccountModel> savedAccounts = <SavedAccountModel>[].obs;
  final RxBool isSigningIn = false.obs;
  final RxBool isSigningInWithCode = false.obs;
  final RxBool isSwitchingAccount = false.obs;
  final RxString error = ''.obs;
  final RxBool isInitialCheckDone = false.obs;

  // ==========================================
  // خصائص الوصول السريع والصلاحيات (Getters)
  // ==========================================

  bool get isLoggedIn => user.value != null;
  User? get currentUser => _auth.currentUser;

  bool get isOwner => user.value?.isOwner ?? false;
  bool get isInvited => user.value?.isInvited ?? false;
  bool get canWrite => user.value?.canWrite ?? false;
  bool get isReadOnly => !(user.value?.canWrite ?? false);
  bool get canManageCodes => user.value?.canManageCodes ?? false;
  String get activeWorkspaceId => user.value?.workspaceId ?? '';

  // ==========================================
  // دورة الحياة (Lifecycle)
  // ==========================================

  @override
  void onInit() {
    super.onInit();
    checkAuth();
  }

  // ==========================================
  // جلب توكن صامت لحساب Google محدد بالبريد بدون إظهار نافذة اختيار الحساب
  // ==========================================

  Future<String?> _getSilentTokenForEmail(
    String email, {
    String? clearOldToken,
  }) async {
    if (email.isEmpty) return null;

    // 1. على أندرويد: جلب التوكن الصامت مباشرة عبر GoogleAuthUtil للبريد المحدد بدون نافذة اختيار
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      try {
        final nativeToken = await _tokenChannel.invokeMethod<String>(
          'getSilentToken',
          {
            'email': email,
            'scopes': _googleScopes,
            'clearOldToken': clearOldToken,
          },
        );
        if (nativeToken != null && nativeToken.isNotEmpty) {
          return nativeToken;
        }
      } catch (e) {
        if (kDebugMode) debugPrint('Native silent token error: $e');
      }
    }

    // 2. بديل صامت: إذا كان الحساب النشط حالياً في GoogleSignIn يطابق نفس البريد
    try {
      final googleUser = await _googleSignIn.signInSilently();
      if (googleUser != null &&
          googleUser.email.toLowerCase() == email.toLowerCase()) {
        final auth = await googleUser.authentication;
        if (auth.accessToken != null && auth.accessToken!.isNotEmpty) {
          return auth.accessToken;
        }
      }
    } catch (_) {}

    return null;
  }

  // ==========================================
  // إدارة الحسابات المحفوظة على الجهاز
  // ==========================================

  Future<void> _loadSavedAccounts() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefSavedAccounts);
      if (raw == null || raw.isEmpty) {
        savedAccounts.clear();
        return;
      }
      final decoded = jsonDecode(raw) as List<dynamic>;
      final list = decoded
          .map(
            (e) =>
                SavedAccountModel.fromJson(Map<String, dynamic>.from(e as Map)),
          )
          .where((a) => a.accountKey.isNotEmpty)
          .toList()
        ..sort((a, b) => b.lastUsedAt.compareTo(a.lastUsedAt));
      savedAccounts.assignAll(list);
    } catch (e) {
      if (kDebugMode) debugPrint('_loadSavedAccounts error: $e');
    }
  }

  Future<void> _persistSavedAccounts() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded =
          jsonEncode(savedAccounts.map((a) => a.toJson()).toList());
      await prefs.setString(_prefSavedAccounts, encoded);
    } catch (e) {
      if (kDebugMode) debugPrint('_persistSavedAccounts error: $e');
    }
  }

  Future<void> _upsertSavedAccount(UserModel userModel) async {
    final saved = SavedAccountModel.fromUser(userModel);
    savedAccounts.removeWhere((a) => a.accountKey == saved.accountKey);
    savedAccounts.insert(0, saved);
    await _persistSavedAccounts();
  }

  Future<void> removeSavedAccount(SavedAccountModel account) async {
    if (user.value?.accountKey == account.accountKey) return;
    savedAccounts.removeWhere((a) => a.accountKey == account.accountKey);
    await _persistSavedAccounts();
  }

  // ==========================================
  // التحقق من الجلسة المحفوظة (مالك أو كود مستقل)
  // ==========================================

  Future<void> checkAuth() async {
    try {
      await _loadSavedAccounts();
      final prefs = await SharedPreferences.getInstance();
      final roleStr = prefs.getString(_prefRole);

      // 1. استعادة جلسة المستخدم الداخل بالكود (مستقلة تماماً عن Google)
      if (roleStr == UserRole.invited.name) {
        final spreadsheetId = prefs.getString(_prefSpreadsheetId);
        final accessCode = prefs.getString(_prefAccessCode);

        if (spreadsheetId != null &&
            spreadsheetId.isNotEmpty &&
            accessCode != null &&
            accessCode.isNotEmpty) {
          final uid = prefs.getString(_prefCodeUid) ?? 'code_guest';
          final displayName =
              prefs.getString(_prefCodeDisplayName) ?? 'مستخدم بالكود';
          final email =
              prefs.getString(_prefCodeEmail) ?? 'دخول بالكود (قراءة فقط)';
          final codeLabel = prefs.getString(_prefCodeLabel);
          final ownerName = prefs.getString(_prefOwnerName);
          final ownerEmail = prefs.getString(_prefOwnerEmail);

          final restored = UserModel(
            uid: uid,
            email: email,
            displayName: displayName,
            photoUrl: '',
            accessToken: null,
            role: UserRole.invited,
            permission: UserPermission.readOnly,
            spreadsheetId: spreadsheetId,
            accessCode: accessCode,
            codeLabel: codeLabel,
            ownerName: ownerName,
            ownerEmail: ownerEmail,
          );
          user.value = restored;
          await _upsertSavedAccount(restored);
          return;
        }
      }

      // 2. استعادة جلسة المالك النشط (يدعم استعادة آخر حساب Google تم التبديل إليه)
      final activeOwnerKey = prefs.getString(_prefActiveOwnerKey);
      if (roleStr == UserRole.owner.name &&
          activeOwnerKey != null &&
          activeOwnerKey.isNotEmpty) {
        SavedAccountModel? matched;
        for (final acc in savedAccounts) {
          if (acc.isOwner && acc.accountKey == activeOwnerKey) {
            matched = acc;
            break;
          }
        }
        if (matched != null) {
          final freshToken = await _getSilentTokenForEmail(matched.email) ??
              matched.accessToken;
          final restored = UserModel(
            uid: matched.uid,
            email: matched.email,
            displayName: matched.displayName,
            photoUrl: matched.photoUrl,
            accessToken: freshToken,
            role: UserRole.owner,
            permission: UserPermission.readWrite,
          );
          user.value = restored;
          await _upsertSavedAccount(restored);
          return;
        }
      }

      // 3. fallback لجلسة Firebase Auth الحالية (للمستخدمين قبل التحديث)
      final firebaseUser = currentUser;
      if (firebaseUser != null) {
        final email = firebaseUser.email ?? '';
        final token = await _getSilentTokenForEmail(email) ??
            await getAccessToken();
        final restored = UserModel(
          uid: firebaseUser.uid,
          email: email,
          displayName: firebaseUser.displayName ?? '',
          photoUrl: firebaseUser.photoURL ?? '',
          accessToken: token,
          role: UserRole.owner,
          permission: UserPermission.readWrite,
        );
        user.value = restored;
        await _saveSessionPrefs(restored);
        await _upsertSavedAccount(restored);
      }
    } catch (e) {
      if (kDebugMode) debugPrint('checkAuth error: $e');
    } finally {
      isInitialCheckDone.value = true;
    }
  }

  Future<void> _saveSessionPrefs(UserModel userModel) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefRole, userModel.role.name);

    if (userModel.isInvited) {
      await prefs.remove(_prefActiveOwnerKey);
      await prefs.setString(_prefCodeUid, userModel.uid);
      await prefs.setString(_prefCodeDisplayName, userModel.displayName);
      await prefs.setString(_prefCodeEmail, userModel.email);
      if (userModel.spreadsheetId != null) {
        await prefs.setString(_prefSpreadsheetId, userModel.spreadsheetId!);
      }
      if (userModel.accessCode != null) {
        await prefs.setString(_prefAccessCode, userModel.accessCode!);
      }
      if (userModel.codeLabel != null) {
        await prefs.setString(_prefCodeLabel, userModel.codeLabel!);
      }
      if (userModel.ownerName != null) {
        await prefs.setString(_prefOwnerName, userModel.ownerName!);
      }
      if (userModel.ownerEmail != null) {
        await prefs.setString(_prefOwnerEmail, userModel.ownerEmail!);
      }
    } else {
      await prefs.setString(_prefActiveOwnerKey, userModel.accountKey);
      await prefs.remove(_prefCodeUid);
      await prefs.remove(_prefCodeDisplayName);
      await prefs.remove(_prefCodeEmail);
      await prefs.remove(_prefSpreadsheetId);
      await prefs.remove(_prefAccessCode);
      await prefs.remove(_prefCodeLabel);
      await prefs.remove(_prefOwnerName);
      await prefs.remove(_prefOwnerEmail);
    }
  }

  Future<void> _clearSessionPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_prefRole);
    await prefs.remove(_prefActiveOwnerKey);
    await prefs.remove(_prefCodeUid);
    await prefs.remove(_prefCodeDisplayName);
    await prefs.remove(_prefCodeEmail);
    await prefs.remove(_prefSpreadsheetId);
    await prefs.remove(_prefAccessCode);
    await prefs.remove(_prefCodeLabel);
    await prefs.remove(_prefOwnerName);
    await prefs.remove(_prefOwnerEmail);
  }

  // ==========================================
  // 1) تسجيل الدخول بحساب Google (للمالك فقط)
  // ==========================================

  Future<bool> signInWithGoogle({bool forceAccountChooser = false}) async {
    isSigningIn.value = true;
    error.value = '';

    try {
      if (forceAccountChooser) {
        try {
          await _googleSignIn.signOut();
        } catch (_) {}
      }

      final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();
      if (googleUser == null) {
        isSigningIn.value = false;
        return false;
      }

      final GoogleSignInAuthentication googleAuth =
          await googleUser.authentication;

      final credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      final UserCredential userCredential =
          await _auth.signInWithCredential(credential);
      final firebaseUser = userCredential.user;

      if (firebaseUser == null) {
        isSigningIn.value = false;
        return false;
      }

      final syncService = Get.find<SyncService>();
      syncService.reset();

      final loggedUser = UserModel(
        uid: firebaseUser.uid,
        email: firebaseUser.email ?? '',
        displayName: firebaseUser.displayName ?? '',
        photoUrl: firebaseUser.photoURL ?? '',
        accessToken: googleAuth.accessToken,
        role: UserRole.owner,
        permission: UserPermission.readWrite,
      );

      user.value = loggedUser;
      await _saveSessionPrefs(loggedUser);
      await _upsertSavedAccount(loggedUser);

      isSigningIn.value = false;
      initAfterLogin();
      return true;
    } catch (e) {
      error.value = e.toString();
      isSigningIn.value = false;
      return false;
    }
  }

  // ==========================================
  // 2) تسجيل الدخول المباشر بالكود (مستقل تماماً عن Google - قراءة فقط)
  // ==========================================

  Future<bool> signInWithCode(
    String accessCode, {
    SavedAccountModel? offlineFallbackAccount,
  }) async {
    isSigningInWithCode.value = true;
    error.value = '';

    final parsedCode = AccessCodeModel.parseFullCode(accessCode);
    if (parsedCode == null) {
      error.value =
          'صيغة كود الدخول غير صحيحة. يرجى لصق الكود الكامل الذي أرسله المالك.';
      isSigningInWithCode.value = false;
      return false;
    }

    try {
      final syncService = Get.find<SyncService>();
      syncService.reset();

      final validation =
          await syncService.sheetsService.validateAccessCodePublic(
        spreadsheetId: parsedCode.spreadsheetId,
        token: parsedCode.token,
      );

      UserModel loggedUser;

      if (validation.isValid) {
        final codeModel = validation.code!;
        final displayName =
            codeModel.label.isNotEmpty ? codeModel.label : 'مستخدم بالكود';

        loggedUser = UserModel(
          uid: 'code_${parsedCode.token}',
          email: 'كود: ${parsedCode.token}',
          displayName: displayName,
          photoUrl: '',
          accessToken: null,
          role: UserRole.invited,
          permission: UserPermission.readOnly,
          spreadsheetId: parsedCode.spreadsheetId,
          accessCode: parsedCode.normalizedCode,
          codeLabel: codeModel.label,
          ownerName: codeModel.ownerName,
          ownerEmail: codeModel.ownerEmail,
        );
      } else if (validation.status == AccessCodeValidationStatus.error &&
          offlineFallbackAccount != null) {
        loggedUser = UserModel(
          uid: offlineFallbackAccount.uid,
          email: offlineFallbackAccount.email,
          displayName: offlineFallbackAccount.displayName,
          photoUrl: '',
          accessToken: null,
          role: UserRole.invited,
          permission: UserPermission.readOnly,
          spreadsheetId: parsedCode.spreadsheetId,
          accessCode: parsedCode.normalizedCode,
          codeLabel: offlineFallbackAccount.codeLabel,
          ownerName: offlineFallbackAccount.ownerName,
          ownerEmail: offlineFallbackAccount.ownerEmail,
        );
      } else {
        error.value = validation.message.isNotEmpty
            ? validation.message
            : 'كود الدخول غير صالح أو تم إيقافه من قبل المالك.';
        isSigningInWithCode.value = false;
        return false;
      }

      user.value = loggedUser;
      await _saveSessionPrefs(loggedUser);
      await _upsertSavedAccount(loggedUser);

      isSigningInWithCode.value = false;
      initAfterLogin();
      return true;
    } catch (e) {
      error.value = 'حدث خطأ أثناء التحقق من الكود. تأكد من اتصال الإنترنت.';
      isSigningInWithCode.value = false;
      return false;
    }
  }

  // ==========================================
  // 3) التبديل السريع المباشر بدون نافذة اختيار حسابات Google
  // ==========================================

  Future<bool> switchToSavedAccount(
    SavedAccountModel account, {
    bool showErrorDialog = true,
  }) async {
    if (user.value?.accountKey == account.accountKey) return true;
    if (isSwitchingAccount.value) return false;

    isSwitchingAccount.value = true;
    error.value = '';

    try {
      // أ) التبديل إلى حساب كود (قراءة فقط - فوري بدون Google)
      if (account.isInvited) {
        if (account.accessCode == null || account.accessCode!.isEmpty) {
          error.value = 'بيانات الكود لهذا الحساب غير مكتملة.';
          return false;
        }
        final ok = await signInWithCode(
          account.accessCode!,
          offlineFallbackAccount: account,
        );
        if (!ok && showErrorDialog && error.value.isNotEmpty) {
          showMsgDialog(message: error.value, type: MsgType.error);
        }
        return ok;
      }

      // ب) التبديل المباشر الصامت لحساب Google محفوظ مسبقاً (بدون فتح نافذة اختيار حسابات Google)
      final silentToken = await _getSilentTokenForEmail(account.email);
      final effectiveToken =
          (silentToken != null && silentToken.isNotEmpty)
              ? silentToken
              : account.accessToken;

      final syncService = Get.find<SyncService>();
      syncService.reset();

      final switchedUser = UserModel(
        uid: account.uid,
        email: account.email,
        displayName: account.displayName,
        photoUrl: account.photoUrl,
        accessToken: effectiveToken,
        role: UserRole.owner,
        permission: UserPermission.readWrite,
      );

      user.value = switchedUser;
      await _saveSessionPrefs(switchedUser);
      await _upsertSavedAccount(switchedUser);
      initAfterLogin();
      return true;
    } catch (e) {
      error.value = 'تعذر التبديل إلى الحساب: $e';
      if (showErrorDialog) {
        showMsgDialog(
          message: error.value,
          type: MsgType.error,
        );
      }
      return false;
    } finally {
      isSwitchingAccount.value = false;
    }
  }

  void initAfterLogin() {
    final current = user.value;
    if (current == null) return;

    final syncController = Get.find<SyncService>();
    syncController.setAccessToken(current.accessToken);
    syncController.setSpreadsheetId(current.spreadsheetId);

    final entriesController = Get.find<EntriesController>();
    entriesController.resetPagination();
    entriesController.loadEntries(current.workspaceId);

    syncController.setCurrentUser(current.workspaceId);
  }

  /// إعادة التحقق من فعالية الكود مباشرة عبر Google Sheets (بدون حساب Google)
  Future<bool> revalidateInvitedSession() async {
    final current = user.value;
    if (current == null || !current.isInvited) return true;
    if (current.accessCode == null || current.spreadsheetId == null) return true;

    final parsed = AccessCodeModel.parseFullCode(current.accessCode!);
    if (parsed == null) return true;

    final syncService = Get.find<SyncService>();
    final result = await syncService.sheetsService.validateAccessCodePublic(
      spreadsheetId: parsed.spreadsheetId,
      token: parsed.token,
    );

    if (result.status == AccessCodeValidationStatus.revoked ||
        result.status == AccessCodeValidationStatus.invalid ||
        result.status == AccessCodeValidationStatus.noAccess) {
      await signOut(
        reasonMessage: result.message.isNotEmpty
            ? result.message
            : 'تم إيقاف صلاحية دخولك من قبل المالك.',
      );
      return false;
    }

    if (result.isValid && result.code != null) {
      final newLabel = result.code!.label;
      if (newLabel.isNotEmpty && newLabel != current.codeLabel) {
        final updated = current.copyWith(
          displayName: newLabel,
          codeLabel: newLabel,
          permission: UserPermission.readOnly,
        );
        user.value = updated;
        await _saveSessionPrefs(updated);
        await _upsertSavedAccount(updated);
      }
    }

    return true;
  }

  Future<String?> getAccessToken() async {
    final current = user.value;
    if (current != null && current.isOwner && current.email.isNotEmpty) {
      final silent = await _getSilentTokenForEmail(current.email);
      if (silent != null && silent.isNotEmpty) return silent;
    }

    try {
      final googleUser = await _googleSignIn.signInSilently();
      if (googleUser == null) return null;
      if (current != null &&
          current.email.isNotEmpty &&
          googleUser.email.toLowerCase() != current.email.toLowerCase()) {
        return current.accessToken;
      }
      final auth = await googleUser.authentication;
      return auth.accessToken;
    } catch (e) {
      return null;
    }
  }

  Future<String?> refreshToken() async {
    final current = user.value;
    if (current == null || current.isInvited) return null;

    final token = await _getSilentTokenForEmail(
          current.email,
          clearOldToken: current.accessToken,
        ) ??
        await getAccessToken();

    if (token != null && token.isNotEmpty && user.value != null) {
      final updated = user.value!.copyWith(accessToken: token);
      user.value = updated;
      await _upsertSavedAccount(updated);
      Get.find<SyncService>().setAccessToken(token);
      return token;
    }
    return user.value?.accessToken;
  }

  Future<void> signOut({String? reasonMessage}) async {
    // نحافظ على savedAccounts محفوظة على الجهاز للوصول السريع لاحقاً
    if (isOwner) {
      try {
        await _googleSignIn.signOut();
      } catch (_) {}
      try {
        await _auth.signOut();
      } catch (_) {}
    }

    await _clearSessionPrefs();

    user.value = null;
    try {
      Get.find<EntriesController>().clearEntries();
    } catch (_) {}
    try {
      Get.find<SyncService>().reset();
    } catch (_) {}

    Get.offAllNamed(AppRoutes.login);

    if (reasonMessage != null && reasonMessage.isNotEmpty) {
      Future.delayed(const Duration(milliseconds: 300), () {
        showMsgDialog(message: reasonMessage, type: MsgType.warning);
      });
    }
  }
}
