import 'package:get/get.dart';
import 'package:hisabati/services/sync_service.dart';
import '../core/app_routes.dart';
import '../services/auth_service.dart';
import '../controllers/dialog_helper.dart';

class LoginController extends GetxController {
  // جلب الخدمات والمتحكمات التي سنحتاجها
  final AuthService _authService = Get.find<AuthService>();
  final  _syncController = Get.find<SyncService>();

  // تمرير حالة التحميل من السيرفس إلى الواجهة مباشرة
  RxBool get isSigningIn => _authService.isSigningIn;

  // دالة زر تسجيل الدخول
  Future<void> handleSignIn() async {
    final success = await _authService.signInWithGoogle();

    if (success) {
      // 1. الانتقال للصفحة الرئيسية
      Get.offAllNamed(AppRoutes.home);
      // 2. تفعيل المزامنة
      final userId = _authService.user.value?.uid;      
      if (userId != null) {
        _authService.refreshToken().then((_) {
          _syncController.syncNow(userId);
        });
      }
    } else if (_authService.error.value.isNotEmpty) {
      // 3. إظهار رسالة الخطأ
      showMsgDialog(
        message: 'فشل تسجيل الدخول: ${_authService.error.value}', 
        type: MsgType.error
      );
    }
  }
}