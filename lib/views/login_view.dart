import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../controllers/login_controller.dart';
import '../theme/app_theme.dart';

class LoginView extends GetView<LoginController> {
  const LoginView({super.key});

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: ui.TextDirection.rtl,
      child: Scaffold(
        body: Container(
          width: double.infinity,
          height: double.infinity,
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
              colors: [
                AppColors.primaryMedium,
                AppColors.primaryDark,
                Color(0xFF072218),
              ],
            ),
          ),
          child: SafeArea(
            child: Stack(
              children: [
                // الدوائر الزخرفية
                Positioned(
                  top: -40,
                  right: -40,
                  child: Container(
                    width: 180,
                    height: 180,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withOpacity(0.04),
                    ),
                  ),
                ),
                Positioned(
                  bottom: -60,
                  left: -40,
                  child: Container(
                    width: 240,
                    height: 240,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withOpacity(0.04),
                    ),
                  ),
                ),

                // المحتوى الرئيسي القابل للتمرير
                LayoutBuilder(
                  builder: (context, constraints) {
                    return SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 28,
                        vertical: 18,
                      ),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: constraints.maxHeight - 36,
                        ),
                        child: IntrinsicHeight(
                          child: Column(
                            children: [
                              const SizedBox(height: 10),
                              // الشعار (Logo)
                              Container(
                                width: 100,
                                height: 100,
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(26),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withOpacity(0.2),
                                      blurRadius: 25,
                                      spreadRadius: 3,
                                      offset: const Offset(0, 10),
                                    ),
                                    BoxShadow(
                                      color: AppColors.primaryLight
                                          .withOpacity(0.25),
                                      blurRadius: 15,
                                      offset: const Offset(0, 5),
                                    ),
                                  ],
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(24),
                                  child: Image.asset(
                                    'assets/hisabati_logo.png',
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) => const Icon(
                                      Icons.account_balance_wallet_rounded,
                                      size: 54,
                                      color: AppColors.primaryDark,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 16),
                              const Text(
                                'حساباتي',
                                style: TextStyle(
                                  fontSize: 30,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                  letterSpacing: 0.5,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'إدارة حساباتك بسهولة ومشاركتها بأمان',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  color: Colors.white.withOpacity(0.78),
                                ),
                              ),
                              const SizedBox(height: 22),

                              // المميزات
                              _buildFeatureRow(
                                Icons.receipt_long_rounded,
                                'تتبع جميع قيودك المالية وحسابات العملاء',
                              ),
                              const SizedBox(height: 10),
                              _buildFeatureRow(
                                Icons.cloud_sync_rounded,
                                'مزامنة موثوقة عبر Google Sheets و Drive',
                              ),
                              const SizedBox(height: 10),
                              _buildFeatureRow(
                                Icons.vpn_key_rounded,
                                'دخول مباشر بالكود للقراءة فقط بدون حساب Google',
                              ),

                              const Spacer(),
                              const SizedBox(height: 20),

                              // ===== 1. بطاقة الدخول المباشر بالكود (مستقل عن Google) =====
                              Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.08),
                                  borderRadius: BorderRadius.circular(18),
                                  border: Border.all(
                                    color: Colors.white.withOpacity(0.16),
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Row(
                                      children: [
                                        Icon(
                                          Icons.vpn_key_rounded,
                                          color: AppColors.primaryLight,
                                          size: 18,
                                        ),
                                        SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            'الدخول بالكود (قراءة فقط - بدون حساب Google)',
                                            style: TextStyle(
                                              color: Colors.white,
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 10),
                                    Obx(() {
                                      final hasCode = controller.hasAccessCode;
                                      return TextField(
                                        controller:
                                            controller.accessCodeController,
                                        textDirection: ui.TextDirection.ltr,
                                        textAlign: TextAlign.left,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 13,
                                        ),
                                        decoration: InputDecoration(
                                          hintText: 'HSB.xxxxxxxxx.XXXXXXXX',
                                          hintStyle: TextStyle(
                                            color:
                                                Colors.white.withOpacity(0.45),
                                            fontSize: 12,
                                          ),
                                          filled: true,
                                          fillColor:
                                              Colors.black.withOpacity(0.22),
                                          contentPadding:
                                              const EdgeInsets.symmetric(
                                            horizontal: 14,
                                            vertical: 12,
                                          ),
                                          border: OutlineInputBorder(
                                            borderRadius:
                                                BorderRadius.circular(12),
                                            borderSide: BorderSide(
                                              color: Colors.white
                                                  .withOpacity(0.18),
                                            ),
                                          ),
                                          enabledBorder: OutlineInputBorder(
                                            borderRadius:
                                                BorderRadius.circular(12),
                                            borderSide: BorderSide(
                                              color: Colors.white
                                                  .withOpacity(0.18),
                                            ),
                                          ),
                                          focusedBorder: OutlineInputBorder(
                                            borderRadius:
                                                BorderRadius.circular(12),
                                            borderSide: const BorderSide(
                                              color: AppColors.primaryLight,
                                              width: 1.5,
                                            ),
                                          ),
                                          suffixIcon: hasCode
                                              ? IconButton(
                                                  tooltip: 'مسح الكود',
                                                  onPressed:
                                                      controller.clearAccessCode,
                                                  icon: const Icon(
                                                    Icons.close_rounded,
                                                    color: Colors.white70,
                                                    size: 20,
                                                  ),
                                                )
                                              : IconButton(
                                                  tooltip: 'لصق الكود',
                                                  onPressed:
                                                      controller.pasteAccessCode,
                                                  icon: const Icon(
                                                    Icons.content_paste_rounded,
                                                    color:
                                                        AppColors.primaryLight,
                                                    size: 20,
                                                  ),
                                                ),
                                        ),
                                      );
                                    }),
                                    const SizedBox(height: 12),
                                    Obx(() => SizedBox(
                                          width: double.infinity,
                                          height: 48,
                                          child: ElevatedButton.icon(
                                            onPressed: controller.isBusy
                                                ? null
                                                : controller.handleCodeSignIn,
                                            icon: controller
                                                    .isSigningInWithCode.value
                                                ? const SizedBox(
                                                    width: 20,
                                                    height: 20,
                                                    child:
                                                        CircularProgressIndicator(
                                                      strokeWidth: 2.2,
                                                      color: Colors.white,
                                                    ),
                                                  )
                                                : const Icon(
                                                    Icons.login_rounded,
                                                    size: 20,
                                                  ),
                                            label: Text(
                                              controller
                                                      .isSigningInWithCode.value
                                                  ? 'جاري التحقق من الكود...'
                                                  : 'الدخول بالكود مباشرة',
                                              style: const TextStyle(
                                                fontSize: 14,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor:
                                                  AppColors.primaryLight,
                                              foregroundColor: Colors.white,
                                              elevation: 0,
                                              shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(12),
                                              ),
                                            ),
                                          ),
                                        )),
                                  ],
                                ),
                              ),

                              const SizedBox(height: 14),

                              // فاصل "أو"
                              Row(
                                children: [
                                  Expanded(
                                    child: Divider(
                                      color: Colors.white.withOpacity(0.22),
                                    ),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                    ),
                                    child: Text(
                                      'أو تسجيل الدخول كمالك',
                                      style: TextStyle(
                                        color: Colors.white.withOpacity(0.75),
                                        fontSize: 12,
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    child: Divider(
                                      color: Colors.white.withOpacity(0.22),
                                    ),
                                  ),
                                ],
                              ),

                              const SizedBox(height: 14),

                              // ===== 2. زر تسجيل الدخول بحساب Google (للمالك) =====
                              Obx(() => Container(
                                    width: double.infinity,
                                    height: 54,
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(16),
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.black.withOpacity(0.2),
                                          blurRadius: 15,
                                          offset: const Offset(0, 6),
                                        ),
                                      ],
                                    ),
                                    child: ElevatedButton(
                                      onPressed: controller.isBusy
                                          ? null
                                          : controller.handleGoogleSignIn,
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: Colors.white,
                                        foregroundColor: AppColors.primaryDark,
                                        elevation: 0,
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(16),
                                        ),
                                      ),
                                      child: controller.isSigningIn.value
                                          ? const SizedBox(
                                              width: 24,
                                              height: 24,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2.5,
                                                color: AppColors.primaryDark,
                                              ),
                                            )
                                          : const Row(
                                              mainAxisAlignment:
                                                  MainAxisAlignment.center,
                                              children: [
                                                Icon(
                                                  Icons.g_mobiledata,
                                                  size: 30,
                                                ),
                                                SizedBox(width: 8),
                                                Text(
                                                  'تسجيل الدخول بحساب Google',
                                                  style: TextStyle(
                                                    fontSize: 15,
                                                    fontWeight: FontWeight.bold,
                                                  ),
                                                ),
                                              ],
                                            ),
                                    ),
                                  )),

                              const SizedBox(height: 14),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(
                                    Icons.shield_outlined,
                                    color: Colors.white54,
                                    size: 14,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    'بياناتك آمنة ومحمية عبر Google Sheets و Drive',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: Colors.white.withOpacity(0.55),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFeatureRow(IconData icon, String text) {
    return Row(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.12),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: Colors.white.withOpacity(0.1)),
          ),
          child: Icon(icon, color: AppColors.primaryLight, size: 18),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12.5,
              fontWeight: FontWeight.w400,
            ),
          ),
        ),
        Icon(
          Icons.check_circle_rounded,
          color: AppColors.primaryLight.withOpacity(0.65),
          size: 15,
        ),
      ],
    );
  }
}
