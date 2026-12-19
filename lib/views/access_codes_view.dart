import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import '../controllers/access_codes_controller.dart';
import '../models/access_code_model.dart';
import '../theme/app_theme.dart';

class AccessCodesView extends GetView<AccessCodesController> {
  const AccessCodesView({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Directionality(
      textDirection: ui.TextDirection.rtl,
      child: Scaffold(
        backgroundColor:
            isDark ? AppColors.darkBackground : AppColors.background,
        body: Column(
          children: [
            _buildHeader(isDark),
            Expanded(
              child: !controller.canManageCodes
                  ? _buildUnauthorizedState(isDark)
                  : RefreshIndicator(
                      color: AppColors.primaryMedium,
                      onRefresh: controller.loadCodes,
                      child: SingleChildScrollView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 36),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildGeneratorCard(isDark),
                            const SizedBox(height: 16),
                            Obx(() {
                              if (controller
                                  .lastGeneratedFullCode.value.isEmpty) {
                                return const SizedBox.shrink();
                              }
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 16),
                                child: _buildLastGeneratedBanner(isDark),
                              );
                            }),
                            _buildSectionTitle(
                              'الأكواد المولّدة',
                              Icons.vpn_key_rounded,
                              isDark,
                            ),
                            const SizedBox(height: 10),
                            Obx(() {
                              if (controller.isLoading.value) {
                                return const Padding(
                                  padding: EdgeInsets.symmetric(vertical: 40),
                                  child: Center(
                                    child: CircularProgressIndicator(
                                      color: AppColors.primaryMedium,
                                    ),
                                  ),
                                );
                              }

                              if (controller.errorMessage.value.isNotEmpty) {
                                return _buildErrorBox(
                                  controller.errorMessage.value,
                                  isDark,
                                );
                              }

                              if (controller.codes.isEmpty) {
                                return _buildEmptyCodes(isDark);
                              }

                              return Column(
                                children: controller.codes
                                    .map((c) => _buildCodeCard(c, isDark))
                                    .toList(),
                              );
                            }),
                          ],
                        ),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(bool isDark) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [AppColors.primaryMedium, AppColors.primaryDark],
        ),
        boxShadow: [
          BoxShadow(
            color: Color(0x330F3D2E),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 6, 8, 16),
          child: Row(
            children: [
              IconButton(
                onPressed: () => Get.back(),
                icon: const Icon(
                  Icons.arrow_forward_ios_rounded,
                  color: Colors.white,
                  size: 20,
                ),
              ),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.admin_panel_settings_rounded,
                  color: Colors.white,
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'أكواد الدخول (قراءة فقط)',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 19,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'توليد أكواد دخول مباشرة بدون حساب Google',
                      style: TextStyle(
                        color: Color(0xFFB2D8C8),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'تحديث القائمة',
                onPressed: controller.loadCodes,
                icon: const Icon(Icons.refresh_rounded, color: Colors.white),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildUnauthorizedState(bool isDark) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.lock_outline_rounded,
              size: 64,
              color: AppColors.error.withOpacity(0.7),
            ),
            const SizedBox(height: 16),
            Text(
              'صلاحية المالك فقط',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'إدارة وتوليد أكواد الدخول متاحة فقط لمالك الحساب الأصلي.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                color:
                    isDark ? AppColors.darkTextSecondary : AppColors.mediumGray,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGeneratorCard(bool isDark) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: isDark ? null : AppShadows.cardShadow,
        border: isDark ? Border.all(color: AppColors.darkDivider) : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.primaryMedium.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.add_moderator_rounded,
                  color: AppColors.primaryMedium,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Text(
                'توليد كود دخول جديد',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color:
                      isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          TextField(
            controller: controller.labelController,
            decoration: InputDecoration(
              labelText: 'اسم أو وصف المستخدم (اختياري)',
              hintText: 'مثال: شريك، مراجع حسابات، أحمد...',
              prefixIcon: const Icon(Icons.person_outline_rounded),
              filled: true,
              fillColor: isDark ? AppColors.darkSurface : AppColors.background,
            ),
          ),
          const SizedBox(height: 14),
          // بطاقة توضيح الصلاحية الثابتة (قراءة فقط)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.blue.shade700.withOpacity(isDark ? 0.18 : 0.07),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: Colors.blue.shade700.withOpacity(0.35),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.visibility_rounded,
                  color: Colors.blue.shade700,
                  size: 22,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'الصلاحية: قراءة فقط (بدون كتابة)',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                          color: isDark
                              ? Colors.blue.shade300
                              : Colors.blue.shade800,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'يدخل المستخدم مباشرة بالكود دون حساب Google، ويمكنه عرض القيود والعملاء وتصدير التقارير فقط دون تعديل أو حذف.',
                        style: TextStyle(
                          fontSize: 11.5,
                          height: 1.4,
                          color: isDark
                              ? AppColors.darkTextSecondary
                              : AppColors.mediumGray,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Obx(() => SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton.icon(
                  onPressed: controller.isGenerating.value
                      ? null
                      : controller.generateCode,
                  icon: controller.isGenerating.value
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.vpn_key_rounded),
                  label: Text(
                    controller.isGenerating.value
                        ? 'جاري التوليد والمزامنة...'
                        : 'توليد كود دخول (قراءة فقط)',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryDark,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              )),
        ],
      ),
    );
  }

  Widget _buildLastGeneratedBanner(bool isDark) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.success.withOpacity(isDark ? 0.14 : 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.success.withOpacity(0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.check_circle_rounded, color: AppColors.success, size: 20),
              SizedBox(width: 8),
              Text(
                'آخر كود تم توليده (جاهز للإرسال)',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                  color: AppColors.success,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkSurface : Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: isDark ? AppColors.darkDivider : AppColors.lightGray,
              ),
            ),
            child: SelectableText(
              controller.lastGeneratedFullCode.value,
              textDirection: ui.TextDirection.ltr,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color:
                    isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
              ),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: controller.copyLastGeneratedCode,
              icon: const Icon(Icons.copy_rounded, size: 18),
              label: const Text('نسخ الكود'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.success,
                side: const BorderSide(color: AppColors.success),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String title, IconData icon, bool isDark) {
    return Row(
      children: [
        Container(
          width: 4,
          height: 20,
          decoration: BoxDecoration(
            color: AppColors.primaryMedium,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 8),
        Icon(icon, color: AppColors.primaryMedium, size: 19),
        const SizedBox(width: 8),
        Text(
          title,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
          ),
        ),
      ],
    );
  }

  Widget _buildCodeCard(AccessCodeModel code, bool isDark) {
    final permColor = Colors.blue.shade700;
    final dateStr = DateFormat('yyyy/MM/dd - HH:mm').format(code.createdAt);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: isDark ? null : AppShadows.cardShadow,
        border: Border.all(
          color: code.isActive
              ? (isDark ? AppColors.darkDivider : AppColors.lightGray)
              : AppColors.error.withOpacity(0.35),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: (code.isActive ? permColor : AppColors.mediumGray)
                      .withOpacity(0.12),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(
                  Icons.visibility_rounded,
                  color: code.isActive ? permColor : AppColors.mediumGray,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      code.label.isNotEmpty ? code.label : 'مستخدم (قراءة فقط)',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                        color: isDark
                            ? AppColors.darkTextPrimary
                            : AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'الرمز: ${code.token}  •  $dateStr',
                      style: TextStyle(
                        fontSize: 11,
                        color: isDark
                            ? AppColors.darkTextSecondary
                            : AppColors.mediumGray,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: (code.isActive ? permColor : AppColors.error)
                      .withOpacity(0.12),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  code.isActive ? 'قراءة فقط' : 'موقوف',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: code.isActive ? permColor : AppColors.error,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Divider(
            height: 1,
            color: isDark ? AppColors.darkDivider : AppColors.lightGray,
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextButton.icon(
                  onPressed:
                      code.isActive ? () => controller.copyCode(code) : null,
                  icon: const Icon(Icons.copy_rounded, size: 17),
                  label: const Text('نسخ الكود', style: TextStyle(fontSize: 13)),
                ),
              ),
              Expanded(
                child: TextButton.icon(
                  onPressed: () => controller.toggleCodeActive(code),
                  icon: Icon(
                    code.isActive
                        ? Icons.block_rounded
                        : Icons.check_circle_outline_rounded,
                    size: 17,
                    color: code.isActive ? AppColors.error : AppColors.success,
                  ),
                  label: Text(
                    code.isActive ? 'إيقاف الكود' : 'تفعيل الكود',
                    style: TextStyle(
                      fontSize: 13,
                      color:
                          code.isActive ? AppColors.error : AppColors.success,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyCodes(bool isDark) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 34, horizontal: 16),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: isDark ? Border.all(color: AppColors.darkDivider) : null,
      ),
      child: Column(
        children: [
          Icon(
            Icons.vpn_key_off_rounded,
            size: 46,
            color: AppColors.mediumGray.withOpacity(0.45),
          ),
          const SizedBox(height: 12),
          Text(
            'لا توجد أكواد دخول بعد',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'اضغط على "توليد كود دخول (قراءة فقط)" لإرسال كود للمستخدم ليدخل مباشرة دون حساب Google.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12.5,
              color:
                  isDark ? AppColors.darkTextSecondary : AppColors.mediumGray,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorBox(String msg, bool isDark) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.error.withOpacity(0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.error.withOpacity(0.3)),
      ),
      child: Column(
        children: [
          const Icon(Icons.error_outline_rounded,
              color: AppColors.error, size: 32),
          const SizedBox(height: 8),
          Text(
            msg,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.error, fontSize: 13),
          ),
          const SizedBox(height: 10),
          TextButton.icon(
            onPressed: controller.loadCodes,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('إعادة المحاولة'),
          ),
        ],
      ),
    );
  }
}
