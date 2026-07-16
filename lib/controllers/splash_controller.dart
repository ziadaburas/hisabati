import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../core/app_routes.dart';
import '../services/auth_service.dart';

// نستخدم GetSingleTickerProviderStateMixin لكي يتمكن الـ Controller من إدارة الأنيميشن
class SplashController extends GetxController with GetSingleTickerProviderStateMixin {
  late AnimationController animController;
  late Animation<double> fadeAnim;
  late Animation<double> scaleAnim;

  final AuthService _authService = Get.find<AuthService>();

  @override
  void onInit() {
    super.onInit();

    // تهيئة الأنيميشن
    animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );

    fadeAnim = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: animController,
        curve: const Interval(0.0, 0.6, curve: Curves.easeIn),
      ),
    );

    scaleAnim = Tween<double>(begin: 0.7, end: 1.0).animate(
      CurvedAnimation(
        parent: animController,
        curve: const Interval(0.0, 0.7, curve: Curves.elasticOut),
      ),
    );
  }

  @override
  void onReady() {
    super.onReady();
    // تشغيل الأنيميشن والتحقق من حالة الدخول بمجرد أن تصبح الشاشة جاهزة
    animController.forward();
    _checkAuthAndNavigate();
  }

  @override
  void onClose() {
    // التخلص من متحكم الأنيميشن عند إغلاق الشاشة لتفريغ الذاكرة
    animController.dispose();
    super.onClose();
  }

  Future<void> _checkAuthAndNavigate() async {
    // انتظار بسيط لإظهار الأنيميشن
    await Future.delayed(const Duration(milliseconds: 500));

    // انتظار السيرفس حتى ينتهي من التحقق الأولي
    while (!_authService.isInitialCheckDone.value) {
      await Future.delayed(const Duration(milliseconds: 100));
    }

    // التوجيه بناءً على حالة تسجيل الدخول
    if (_authService.isLoggedIn) {
      Get.offAllNamed(AppRoutes.home);
      Future.delayed(const Duration(milliseconds: 1), () {
        _authService.initAfterLogin();
      });
    } else {
      Get.offNamed(AppRoutes.login);
    }
  }
}