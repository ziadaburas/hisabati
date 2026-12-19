import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import '../core/app_routes.dart';
import '../services/auth_service.dart';
import '../services/sync_service.dart';
import 'dialog_helper.dart';

class LoginController extends GetxController {
  final AuthService _authService = Get.find<AuthService>();
  final SyncService _syncController = Get.find<SyncService>();

  final TextEditingController accessCodeController = TextEditingController();
  final RxString accessCodeText = ''.obs;

  RxBool get isSigningIn => _authService.isSigningIn;
  RxBool get isSigningInWithCode => _authService.isSigningInWithCode;
  bool get isBusy => isSigningIn.value || isSigningInWithCode.value;
  bool get hasAccessCode => accessCodeText.value.trim().isNotEmpty;

  @override
  void onInit() {
    super.onInit();
    accessCodeController.addListener(() {
      accessCodeText.value = accessCodeController.text;
    });
  }

  @override
  void onClose() {
    accessCodeController.dispose();
    super.onClose();
  }

  Future<void> pasteAccessCode() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim() ?? '';
    if (text.isNotEmpty) {
      accessCodeController.text = text;
      accessCodeController.selection = TextSelection.fromPosition(
        TextPosition(offset: text.length),
      );
    } else {
      showMsgDialog(
        message: 'الحافظة فارغة، انسخ الكود أولاً ثم اضغط لصق.',
        type: MsgType.info,
      );
    }
  }

  void clearAccessCode() {
    accessCodeController.clear();
  }

  /// تسجيل الدخول كمالك عبر حساب Google
  Future<void> handleGoogleSignIn() async {
    if (isBusy) return;
    final isAddAccountFlow =
        Get.arguments is Map && Get.arguments['addAccount'] == true;
    final success = await _authService.signInWithGoogle(
      forceAccountChooser: isAddAccountFlow,
    );

    if (success) {
      Get.offAllNamed(AppRoutes.home);
      final workspaceId = _authService.activeWorkspaceId;
      if (workspaceId.isNotEmpty) {
        _syncController.checkAndAutoSync(workspaceId);
      }
    } else if (_authService.error.value.isNotEmpty) {
      showMsgDialog(
        message: 'فشل تسجيل الدخول: ${_authService.error.value}',
        type: MsgType.error,
      );
    }
  }

  /// تسجيل الدخول المباشر بالكود (مستقل تماماً عن حساب Google - قراءة فقط)
  Future<void> handleCodeSignIn() async {
    if (isBusy) return;
    final code = accessCodeController.text.trim();
    if (code.isEmpty) {
      showMsgDialog(
        message: 'يرجى إدخال أو لصق كود الدخول أولاً.',
        type: MsgType.warning,
      );
      return;
    }

    final success = await _authService.signInWithCode(code);

    if (success) {
      Get.offAllNamed(AppRoutes.home);
      final workspaceId = _authService.activeWorkspaceId;
      if (workspaceId.isNotEmpty) {
        _syncController.checkAndAutoSync(workspaceId);
      }
    } else if (_authService.error.value.isNotEmpty) {
      showMsgDialog(
        message: _authService.error.value,
        type: MsgType.error,
      );
    }
  }
}
