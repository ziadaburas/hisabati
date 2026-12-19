import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import '../models/access_code_model.dart';
import '../models/user_model.dart';
import '../services/auth_service.dart';
import '../services/google_sheets_service.dart';
import '../services/sync_service.dart';
import 'dialog_helper.dart';

class AccessCodesController extends GetxController {
  final AuthService _authService = Get.find<AuthService>();
  final SyncService _syncService = Get.find<SyncService>();

  final TextEditingController labelController = TextEditingController();

  final RxList<AccessCodeModel> codes = <AccessCodeModel>[].obs;
  final RxBool isLoading = false.obs;
  final RxBool isGenerating = false.obs;
  final RxString lastGeneratedFullCode = ''.obs;
  final RxString spreadsheetId = ''.obs;
  final RxString errorMessage = ''.obs;

  bool get canManageCodes => _authService.canManageCodes;

  @override
  void onInit() {
    super.onInit();
    if (canManageCodes) {
      loadCodes();
    }
  }

  @override
  void onClose() {
    labelController.dispose();
    super.onClose();
  }

  String _generateRandomToken({int length = 8}) {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final rand = Random.secure();
    return List.generate(length, (_) => chars[rand.nextInt(chars.length)]).join();
  }

  Future<T> _runWithTokenRefresh<T>(Future<T> Function() action) async {
    if (_authService.user.value?.accessToken == null ||
        _authService.user.value!.accessToken!.isEmpty) {
      await _authService.refreshToken();
    }
    try {
      return await action();
    } on SheetsUnauthorizedException {
      await _authService.refreshToken();
      return await action();
    }
  }

  Future<void> loadCodes() async {
    if (!canManageCodes) return;
    isLoading.value = true;
    errorMessage.value = '';

    try {
      await _runWithTokenRefresh(() async {
        final sheetId = await _syncService.sheetsService.getOrCreateSheetId();
        if (sheetId == null || sheetId.isEmpty) {
          throw Exception('تعذر الاتصال بجدول Google Sheets');
        }
        spreadsheetId.value = sheetId;
        final fetched = await _syncService.sheetsService.fetchAccessCodes();
        codes.assignAll(fetched);
      });
    } catch (e) {
      if (kDebugMode) debugPrint('loadCodes error: $e');
      errorMessage.value = 'تعذر تحميل أكواد الدخول، تأكد من اتصال الإنترنت.';
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> generateCode() async {
    if (!canManageCodes) {
      showMsgDialog(
        message: 'توليد أكواد الدخول متاح لمالك الحساب فقط.',
        type: MsgType.warning,
      );
      return;
    }

    isGenerating.value = true;
    errorMessage.value = '';

    try {
      final user = _authService.user.value!;
      final label = labelController.text.trim().isEmpty
          ? 'مستخدم (قراءة فقط)'
          : labelController.text.trim();

      // جميع الأكواد بصلاحية قراءة فقط دائماً (بدون صلاحية كتابة أبداً)
      final newCode = AccessCodeModel(
        codeId: DateTime.now().millisecondsSinceEpoch.toString(),
        token: _generateRandomToken(length: 8),
        label: label,
        permission: UserPermission.readOnly,
        isActive: true,
        createdAt: DateTime.now(),
        ownerEmail: user.email,
        ownerName: user.displayName,
      );

      AccessCodeModel? created;
      await _runWithTokenRefresh(() async {
        final sheetId = await _syncService.sheetsService.getOrCreateSheetId();
        if (sheetId == null || sheetId.isEmpty) {
          throw Exception('تعذر تهيئة جدول Google Sheets');
        }
        spreadsheetId.value = sheetId;
        created = await _syncService.sheetsService.createAccessCode(newCode);
      });

      if (created != null && spreadsheetId.value.isNotEmpty) {
        final fullCode = created!.buildFullCode(spreadsheetId.value);
        lastGeneratedFullCode.value = fullCode;
        labelController.clear();
        codes.insert(0, created!);
        await Clipboard.setData(ClipboardData(text: fullCode));

        showMsgDialog(
          message:
              'تم توليد كود الدخول (قراءة فقط) ونسخه إلى الحافظة بنجاح!\n\nيمكن للمستخدم الدخول مباشرة بهذا الكود بدون الحاجة لحساب Google.',
          type: MsgType.success,
        );
      } else {
        showMsgDialog(
          message: 'فشل توليد كود الدخول. يرجى المحاولة مرة أخرى.',
          type: MsgType.error,
        );
      }
    } catch (e) {
      if (kDebugMode) debugPrint('generateCode error: $e');
      showMsgDialog(
        message: 'حدث خطأ أثناء توليد الكود. تأكد من الاتصال بالإنترنت.',
        type: MsgType.error,
      );
    } finally {
      isGenerating.value = false;
    }
  }

  Future<void> copyCode(AccessCodeModel code) async {
    if (spreadsheetId.value.isEmpty) return;
    final fullCode = code.buildFullCode(spreadsheetId.value);
    await Clipboard.setData(ClipboardData(text: fullCode));
    Get.snackbar(
      'تم النسخ',
      'تم نسخ كود الدخول إلى الحافظة',
      snackPosition: SnackPosition.BOTTOM,
      duration: const Duration(seconds: 2),
    );
  }

  Future<void> copyLastGeneratedCode() async {
    if (lastGeneratedFullCode.value.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: lastGeneratedFullCode.value));
    Get.snackbar(
      'تم النسخ',
      'تم نسخ كود الدخول إلى الحافظة',
      snackPosition: SnackPosition.BOTTOM,
      duration: const Duration(seconds: 2),
    );
  }

  Future<void> toggleCodeActive(AccessCodeModel code) async {
    if (!canManageCodes) return;
    final updated = code.copyWith(
      isActive: !code.isActive,
      permission: UserPermission.readOnly,
    );

    showLoadingDialog(
      message: updated.isActive ? 'جاري تفعيل الكود...' : 'جاري إيقاف الكود...',
      buttonText: 'إغلاق',
    );

    try {
      final ok = await _runWithTokenRefresh(
        () => _syncService.sheetsService.updateAccessCode(updated),
      );
      hideDialog();
      if (ok) {
        final idx = codes.indexWhere((c) => c.codeId == code.codeId);
        if (idx != -1) {
          codes[idx] = updated;
          codes.refresh();
        }
        showMsgDialog(
          message: updated.isActive
              ? 'تم إعادة تفعيل الكود بنجاح.'
              : 'تم إيقاف الكود بنجاح ولن يتمكن حامله من الوصول للحساب.',
          type: MsgType.success,
        );
      } else {
        showMsgDialog(
          message: 'تعذر تحديث حالة الكود.',
          type: MsgType.error,
        );
      }
    } catch (e) {
      hideDialog();
      showMsgDialog(
        message: 'حدث خطأ أثناء تحديث الكود.',
        type: MsgType.error,
      );
    }
  }
}
