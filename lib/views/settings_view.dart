import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../controllers/settings_controller.dart'; // المتحكم الجديد
import '../theme/app_theme.dart';

// جعلنا الشاشة ترث من SettingsController
class SettingsView extends GetView<SettingsController> {
  const SettingsView({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Directionality(
      textDirection: ui.TextDirection.rtl,
      child: Scaffold(
        backgroundColor: isDark ? AppColors.darkBackground : AppColors.background,
        body: Column(
          children: [
            // Header
            Container(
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
                  padding: const EdgeInsets.fromLTRB(6, 6, 6, 16),
                  child: Row(
                    children: [
                      IconButton(
                        onPressed: () => Get.back(),
                        icon: const Icon(Icons.arrow_forward_ios_rounded,
                            color: Colors.white, size: 20),
                      ),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.15),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(Icons.settings_rounded,
                            color: Colors.white, size: 24),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'الإعدادات',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'تخصيص التطبيق وإدارة البيانات',
                              style: TextStyle(
                                color: Color(0xFFB2D8C8),
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // Content
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // ===== بيانات المستخدم =====
                    _buildSectionHeader('بيانات المستخدم', Icons.person_rounded, isDark),
                    const SizedBox(height: 12),
                    Obx(() {
                      // استدعاء المستخدم من AuthService عبر الـ Controller
                      final user = controller.authService.user.value;
                      return Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: isDark ? AppColors.darkCard : Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: isDark ? null : AppShadows.cardShadow,
                          border: isDark ? Border.all(color: AppColors.darkDivider) : null,
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 56,
                              height: 56,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: AppColors.primaryLight.withOpacity(0.5),
                                  width: 2,
                                ),
                              ),
                              child: CircleAvatar(
                                radius: 28,
                                backgroundColor: AppColors.primaryMedium.withOpacity(0.15),
                                backgroundImage: user?.photoUrl.isNotEmpty == true
                                    ? NetworkImage(user!.photoUrl)
                                    : null,
                                child: user?.photoUrl.isEmpty != false
                                    ? Text(
                                        user?.displayName.isNotEmpty == true
                                            ? user!.displayName[0].toUpperCase()
                                            : '?',
                                        style: TextStyle(
                                          color: isDark
                                              ? AppColors.primaryLight
                                              : AppColors.primaryDark,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 22,
                                        ),
                                      )
                                    : null,
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    user?.displayName ?? 'المستخدم',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 16,
                                      color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    user?.email ?? '',
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: isDark ? AppColors.darkTextSecondary : AppColors.mediumGray,
                                    ),
                                  ),
                                  if (user != null) ...[
                                    const SizedBox(height: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: (user.isReadOnly
                                                ? Colors.blue
                                                : AppColors.primaryMedium)
                                            .withOpacity(0.12),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Text(
                                        user.permissionDisplayName,
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.bold,
                                          color: user.isReadOnly
                                              ? Colors.blue.shade700
                                              : AppColors.primaryMedium,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    }),

                    const SizedBox(height: 24),
                    _buildSectionHeader('المزامنة والنسخ الاحتياطي', Icons.backup_rounded, isDark),
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: isDark ? AppColors.darkCard : Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: isDark ? null : AppShadows.cardShadow,
                        border: isDark ? Border.all(color: AppColors.darkDivider) : null,
                      ),
                      child: Column(
                        children: [
                          Obx(() {
                            final enabled = controller
                                .syncController.isAutoSyncEnabled.value;
                            return Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 10,
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 40,
                                    height: 40,
                                    decoration: BoxDecoration(
                                      color: (enabled
                                              ? AppColors.primaryMedium
                                              : AppColors.mediumGray)
                                          .withOpacity(0.1),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Icon(
                                      enabled
                                          ? Icons.sync_rounded
                                          : Icons.sync_disabled_rounded,
                                      color: enabled
                                          ? AppColors.primaryMedium
                                          : AppColors.mediumGray,
                                      size: 20,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'المزامنة التلقائية',
                                          style: TextStyle(
                                            fontWeight: FontWeight.w600,
                                            fontSize: 14,
                                            color: isDark
                                                ? AppColors.darkTextPrimary
                                                : AppColors.textPrimary,
                                          ),
                                        ),
                                        Text(
                                          enabled
                                              ? 'مفعّلة — تتم المزامنة تلقائياً عند التعديل أو توفر الإنترنت'
                                              : 'متوقفة — يمكنك المزامنة يدوياً من زر المزامنة',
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
                                  Switch.adaptive(
                                    value: enabled,
                                    activeColor: AppColors.primaryMedium,
                                    onChanged: controller.toggleAutoSync,
                                  ),
                                ],
                              ),
                            );
                          }),
                          Divider(
                            color: isDark
                                ? AppColors.darkDivider
                                : AppColors.lightGray,
                            height: 1,
                            indent: 16,
                            endIndent: 16,
                          ),
                          _buildActionTile(
                            icon: Icons.cloud_download_rounded,
                            title: 'استعادة السحابة',
                            subtitle: 'استبدال البيانات المحلية ببيانات السحابة الأخيرة',
                            color: AppColors.primaryMedium,
                            isDark: isDark,
                            onTap: () => controller.confirmCloudRestore(isDark),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 24),

                    // ===== المظهر =====
                    _buildSectionHeader('المظهر', Icons.palette_rounded, isDark),
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: isDark ? AppColors.darkCard : Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: isDark ? null : AppShadows.cardShadow,
                        border: isDark ? Border.all(color: AppColors.darkDivider) : null,
                      ),
                      child: Obx(() => Column(
                            children: [
                              _buildThemeOption(
                                0,
                                'تبع النظام',
                                Icons.brightness_auto_rounded,
                                'يتبع إعدادات الجهاز تلقائياً',
                                isDark,
                              ),
                              Divider(
                                  color: isDark ? AppColors.darkDivider : AppColors.lightGray,
                                  height: 1),
                              _buildThemeOption(
                                1,
                                'فاتح',
                                Icons.light_mode_rounded,
                                'مظهر فاتح دائماً',
                                isDark,
                              ),
                              Divider(
                                  color: isDark ? AppColors.darkDivider : AppColors.lightGray,
                                  height: 1),
                              _buildThemeOption(
                                2,
                                'داكن',
                                Icons.dark_mode_rounded,
                                'مظهر داكن دائماً',
                                isDark,
                              ),
                            ],
                          )),
                    ),

                    const SizedBox(height: 24),

                    // ===== البيانات =====
                    _buildSectionHeader('إدارة البيانات', Icons.storage_rounded, isDark),
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: isDark ? AppColors.darkCard : Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: isDark ? null : AppShadows.cardShadow,
                        border: isDark ? Border.all(color: AppColors.darkDivider) : null,
                      ),
                      child: Obx(() {
                        final isOwner = controller.authService.isOwner;
                        return Column(
                          children: [
                            _buildActionTile(
                              icon: Icons.delete_sweep_rounded,
                              title: 'حذف البيانات المحلية',
                              subtitle: 'حذف جميع القيود المخزنة على الجهاز',
                              color: Colors.orange,
                              isDark: isDark,
                              onTap: () =>
                                  controller.confirmDeleteLocalData(isDark),
                            ),
                            if (isOwner) ...[
                              Divider(
                                  color: isDark
                                      ? AppColors.darkDivider
                                      : AppColors.lightGray,
                                  height: 1,
                                  indent: 16,
                                  endIndent: 16),
                              _buildActionTile(
                                icon: Icons.cloud_off_rounded,
                                title: 'حذف البيانات السحابية',
                                subtitle:
                                    'حذف جميع البيانات من Google Sheets و Drive',
                                color: AppColors.error,
                                isDark: isDark,
                                onTap: () =>
                                    controller.confirmDeleteCloudData(isDark),
                              ),
                            ],
                          ],
                        );
                      }),
                    ),

                    const SizedBox(height: 24),

                    // ===== تسجيل الخروج =====
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: ElevatedButton.icon(
                        // استدعاء من Controller
                        onPressed: () => controller.confirmLogout(isDark),
                        icon: const Icon(Icons.logout_rounded),
                        label: const Text(
                          'تسجيل الخروج',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.error,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          elevation: 2,
                          shadowColor: AppColors.error.withOpacity(0.3),
                        ),
                      ),
                    ),

                    const SizedBox(height: 20),

                    // App version
                    Center(
                      child: Text(
                        'حساباتي - الإصدار 1.0.0',
                        style: TextStyle(
                          fontSize: 12,
                          color: isDark ? AppColors.darkTextSecondary : AppColors.mediumGray,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // دوال بناء الواجهة المساعدة (UI Helpers)
  // ==========================================

  Widget _buildSectionHeader(String title, IconData icon, bool isDark) {
    return Row(
      children: [
        Container(
          width: 4,
          height: 22,
          decoration: BoxDecoration(
            color: AppColors.primaryMedium,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 10),
        Icon(icon, color: AppColors.primaryMedium, size: 20),
        const SizedBox(width: 8),
        Text(
          title,
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.bold,
            color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
          ),
        ),
      ],
    );
  }

  Widget _buildThemeOption(
    int value,
    String title,
    IconData icon,
    String subtitle,
    bool isDark,
  ) {
    // استخدمنا الـ ThemeController مباشرة من الـ Controller الأساسي
    final isSelected = controller.themeController.themeValue.value == value;

    return InkWell(
      onTap: () => controller.themeController.setTheme(value),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 14),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: isSelected
                    ? AppColors.primaryMedium.withOpacity(0.12)
                    : (isDark ? AppColors.darkSurface : AppColors.background),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                icon,
                color: isSelected ? AppColors.primaryMedium : AppColors.mediumGray,
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                      fontSize: 14,
                      color: isSelected
                          ? (isDark ? AppColors.primaryLight : AppColors.primaryDark)
                          : (isDark ? AppColors.darkTextPrimary : AppColors.textPrimary),
                    ),
                  ),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 11,
                      color: isDark ? AppColors.darkTextSecondary : AppColors.mediumGray,
                    ),
                  ),
                ],
              ),
            ),
            if (isSelected)
              Container(
                width: 22,
                height: 22,
                decoration: const BoxDecoration(
                  color: AppColors.primaryMedium,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.check_rounded, color: Colors.white, size: 14),
              )
            else
              Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: isDark ? AppColors.darkDivider : AppColors.lightGray,
                    width: 2,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: color.withOpacity(0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: color, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                      color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 11,
                      color: isDark ? AppColors.darkTextSecondary : AppColors.mediumGray,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_left_rounded,
                color: isDark ? AppColors.darkTextSecondary : AppColors.mediumGray,
                size: 22),
          ],
        ),
      ),
    );
  }
}