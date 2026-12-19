import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../controllers/dialog_helper.dart';
import '../core/app_routes.dart';
import '../models/user_model.dart';
import '../services/auth_service.dart';
import '../theme/app_theme.dart';
import '../views/reports_page.dart';
import '../views/import_export_page.dart';

class AppDrawer extends StatefulWidget {
  final int currentIndex;
  final Function(int) onItemSelected;

  const AppDrawer({
    super.key,
    required this.currentIndex,
    required this.onItemSelected,
  });

  @override
  State<AppDrawer> createState() => _AppDrawerState();
}

class _AppDrawerState extends State<AppDrawer> {
  bool _showAccountsDropdown = false;

  @override
  Widget build(BuildContext context) {
    final authService = Get.find<AuthService>();

    return Directionality(
      textDirection: ui.TextDirection.rtl,
      child: Drawer(
        width: 288,
        backgroundColor: AppColors.drawerBackground,
        child: Column(
          children: [
            _buildDrawerHeader(context, authService),
            // القائمة المنسدلة للحسابات المسجلة على هذا الجهاز
            AnimatedSize(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeInOut,
              child: _showAccountsDropdown
                  ? _buildAccountsDropdown(context, authService)
                  : const SizedBox.shrink(),
            ),
            const Divider(
                color: AppColors.drawerDivider, height: 1, thickness: 1),
            const SizedBox(height: 8),
            Expanded(
              child: Obx(() {
                final canManageCodes = authService.canManageCodes;
                return ListView(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  children: [
                    _buildMenuItem(
                      icon: Icons.assessment_rounded,
                      label: 'التقارير',
                      index: -1,
                      onTap: () {
                        Navigator.of(context).pop();
                        Get.to(() => const ReportsPage());
                      },
                    ),
                    _buildMenuItem(
                      icon: Icons.import_export_rounded,
                      label: authService.canWrite
                          ? 'التصدير والاستيراد'
                          : 'تصدير Excel',
                      index: -2,
                      onTap: () {
                        Navigator.of(context).pop();
                        Get.to(() => const ImportExportPage());
                      },
                    ),
                    if (canManageCodes) ...[
                      const SizedBox(height: 8),
                      const Divider(color: AppColors.drawerDivider, height: 1),
                      const SizedBox(height: 8),
                      _buildMenuItem(
                        icon: Icons.vpn_key_rounded,
                        label: 'أكواد الدخول والصلاحيات',
                        index: -4,
                        onTap: () {
                          Navigator.of(context).pop();
                          Get.toNamed(AppRoutes.accessCodes);
                        },
                      ),
                    ],
                    const SizedBox(height: 8),
                    const Divider(color: AppColors.drawerDivider, height: 1),
                    const SizedBox(height: 8),
                    _buildMenuItem(
                      icon: Icons.settings_rounded,
                      label: 'الإعدادات',
                      index: -3,
                      onTap: () {
                        Navigator.of(context).pop();
                        Get.toNamed(AppRoutes.settings);
                      },
                    ),
                  ],
                );
              }),
            ),
            _buildDrawerFooter(context),
          ],
        ),
      ),
    );
  }

  Widget _buildDrawerHeader(BuildContext context, AuthService authService) {
    return Container(
      padding: EdgeInsets.only(
        top: MediaQuery.of(context).padding.top + 18,
        bottom: 16,
        right: 18,
        left: 14,
      ),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [Color(0xFF166A4A), Color(0xFF0F3D2E)],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(
                    color: Colors.white.withOpacity(0.2),
                    width: 1.5,
                  ),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(11),
                  child: Image.asset(
                    'assets/hisabati_logo_light.png',
                    width: 48,
                    height: 48,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) => const Icon(
                      Icons.account_balance_wallet_rounded,
                      color: Colors.white,
                      size: 26,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'حساباتي',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    'إدارة حساباتك بسهولة',
                    style: TextStyle(
                      color: Color(0xFF9DBFB4),
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),
          Obx(() {
            final user = authService.user.value;
            final badgeColor = user?.isReadOnly == true
                ? Colors.amber.shade300
                : AppColors.primaryLight;

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () {
                    setState(() {
                      _showAccountsDropdown = !_showAccountsDropdown;
                    });
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: badgeColor.withOpacity(0.75),
                              width: 2,
                            ),
                          ),
                          child: CircleAvatar(
                            radius: 21,
                            backgroundColor: Colors.white.withOpacity(0.15),
                            backgroundImage: user?.photoUrl.isNotEmpty == true
                                ? NetworkImage(user!.photoUrl)
                                : null,
                            child: user?.photoUrl.isEmpty != false
                                ? Icon(
                                    user?.isInvited == true
                                        ? Icons.vpn_key_rounded
                                        : Icons.person_rounded,
                                    color: Colors.white,
                                    size: 20,
                                  )
                                : null,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                user?.displayName ?? 'المستخدم',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13.5,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                user?.email ?? '',
                                style: TextStyle(
                                  color: Colors.white.withOpacity(0.68),
                                  fontSize: 11,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 6),
                        // الزر الصغير بجانب الحساب لفتح القائمة المنسدلة للحسابات
                        Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: _showAccountsDropdown
                                ? AppColors.primaryLight.withOpacity(0.25)
                                : Colors.white.withOpacity(0.12),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: _showAccountsDropdown
                                  ? AppColors.primaryLight.withOpacity(0.6)
                                  : Colors.white.withOpacity(0.18),
                            ),
                          ),
                          child: AnimatedRotation(
                            turns: _showAccountsDropdown ? 0.5 : 0.0,
                            duration: const Duration(milliseconds: 200),
                            child: const Icon(
                              Icons.keyboard_arrow_down_rounded,
                              color: Colors.white,
                              size: 20,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (user != null) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: badgeColor.withOpacity(0.16),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: badgeColor.withOpacity(0.45)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          user.isOwner
                              ? Icons.verified_user_rounded
                              : Icons.visibility_rounded,
                          color: badgeColor,
                          size: 13,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            user.isInvited &&
                                    user.ownerName != null &&
                                    user.ownerName!.isNotEmpty
                                ? '${user.shortPermissionLabel} • حساب ${user.ownerName}'
                                : user.permissionDisplayName,
                            style: TextStyle(
                              color: badgeColor,
                              fontSize: 10.5,
                              fontWeight: FontWeight.bold,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            );
          }),
        ],
      ),
    );
  }

  Widget _buildAccountsDropdown(
    BuildContext context,
    AuthService authService,
  ) {
    return Obx(() {
      final accounts = authService.savedAccounts;
      final currentKey = authService.user.value?.accountKey;
      final isSwitching = authService.isSwitchingAccount.value;

      return Container(
        width: double.infinity,
        color: const Color(0xFF0A2B20),
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'الحسابات المسجلة على الجهاز (${accounts.length})',
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.65),
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (isSwitching)
                  const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppColors.primaryLight,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 200),
              child: ListView.separated(
                shrinkWrap: true,
                padding: EdgeInsets.zero,
                itemCount: accounts.length,
                separatorBuilder: (_, __) => const SizedBox(height: 4),
                itemBuilder: (ctx, index) {
                  final account = accounts[index];
                  final isCurrent = account.accountKey == currentKey;
                  return _buildSavedAccountItem(
                    context: context,
                    authService: authService,
                    account: account,
                    isCurrent: isCurrent,
                    isSwitching: isSwitching,
                  );
                },
              ),
            ),
            const SizedBox(height: 8),
            const Divider(color: AppColors.drawerDivider, height: 1),
            const SizedBox(height: 8),
            // زر إضافة حساب جديد (حساب Google آخر أو كود جديد)
            Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: isSwitching
                    ? null
                    : () {
                        Navigator.of(context).pop();
                        Get.toNamed(
                          AppRoutes.login,
                          arguments: {'addAccount': true},
                        );
                      },
                child: Container(
                  width: double.infinity,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: AppColors.primaryLight.withOpacity(0.14),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: AppColors.primaryLight.withOpacity(0.35),
                    ),
                  ),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.person_add_alt_1_rounded,
                        color: AppColors.primaryLight,
                        size: 18,
                      ),
                      SizedBox(width: 8),
                      Text(
                        'إضافة حساب',
                        style: TextStyle(
                          color: AppColors.primaryLight,
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    });
  }

  Widget _buildSavedAccountItem({
    required BuildContext context,
    required AuthService authService,
    required SavedAccountModel account,
    required bool isCurrent,
    required bool isSwitching,
  }) {
    final accent =
        account.isOwner ? AppColors.primaryLight : Colors.amber.shade300;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: (isCurrent || isSwitching)
            ? null
            : () => _handleSwitchAccount(context, authService, account),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: isCurrent
                ? AppColors.primaryLight.withOpacity(0.14)
                : Colors.white.withOpacity(0.05),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isCurrent
                  ? AppColors.primaryLight.withOpacity(0.45)
                  : Colors.white.withOpacity(0.08),
            ),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 16,
                backgroundColor: accent.withOpacity(0.2),
                backgroundImage: account.photoUrl.isNotEmpty
                    ? NetworkImage(account.photoUrl)
                    : null,
                child: account.photoUrl.isEmpty
                    ? Icon(
                        account.isInvited
                            ? Icons.vpn_key_rounded
                            : Icons.person_rounded,
                        size: 16,
                        color: accent,
                      )
                    : null,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      account.displayName.isNotEmpty
                          ? account.displayName
                          : (account.isInvited ? 'مستخدم بالكود' : 'المالك'),
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 12.5,
                        fontWeight:
                            isCurrent ? FontWeight.bold : FontWeight.w500,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 1),
                    Text(
                      '${account.shortRoleLabel} • ${account.email}',
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.6),
                        fontSize: 10,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              if (isCurrent)
                const Icon(
                  Icons.check_circle_rounded,
                  color: AppColors.primaryLight,
                  size: 18,
                )
              else
                IconButton(
                  tooltip: 'إزالة من القائمة',
                  padding: EdgeInsets.zero,
                  constraints:
                      const BoxConstraints(minWidth: 28, minHeight: 28),
                  onPressed: isSwitching
                      ? null
                      : () => _confirmRemoveSavedAccount(
                            context,
                            authService,
                            account,
                          ),
                  icon: Icon(
                    Icons.close_rounded,
                    color: Colors.white.withOpacity(0.45),
                    size: 16,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMenuItem({
    required IconData icon,
    required String label,
    required int index,
    required VoidCallback onTap,
  }) {
    final isActive = widget.currentIndex == index;

    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            decoration: BoxDecoration(
              color: isActive
                  ? AppColors.primaryLight.withOpacity(0.15)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
              border: isActive
                  ? Border.all(
                      color: AppColors.primaryLight.withOpacity(0.3),
                      width: 1,
                    )
                  : null,
            ),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: isActive
                        ? AppColors.primaryLight.withOpacity(0.2)
                        : Colors.white.withOpacity(0.05),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    icon,
                    color: isActive
                        ? AppColors.primaryLight
                        : AppColors.bottomNavInactive,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      color: isActive
                          ? AppColors.primaryLight
                          : Colors.white.withOpacity(0.85),
                      fontWeight: isActive ? FontWeight.bold : FontWeight.w500,
                      fontSize: 14,
                    ),
                  ),
                ),
                if (isActive)
                  Container(
                    width: 6,
                    height: 6,
                    decoration: const BoxDecoration(
                      color: AppColors.primaryLight,
                      shape: BoxShape.circle,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDrawerFooter(BuildContext context) {
    return Container(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).padding.bottom + 16,
        top: 12,
        left: 12,
        right: 12,
      ),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.15),
        border: const Border(
          top: BorderSide(color: AppColors.drawerDivider, width: 1),
        ),
      ),
      child: Column(
        children: [
          const Padding(
            padding: EdgeInsets.only(bottom: 10),
            child: Text(
              'الإصدار 1.0.0',
              style: TextStyle(
                color: Color(0xFF6B9E8E),
                fontSize: 11,
              ),
            ),
          ),
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () => _showLogoutConfirm(context),
              borderRadius: BorderRadius.circular(12),
              child: Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                decoration: BoxDecoration(
                  color: AppColors.error.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppColors.error.withOpacity(0.2),
                    width: 1,
                  ),
                ),
                child: const Row(
                  children: [
                    Icon(
                      Icons.logout_rounded,
                      color: AppColors.error,
                      size: 20,
                    ),
                    SizedBox(width: 12),
                    Text(
                      'تسجيل الخروج',
                      style: TextStyle(
                        color: AppColors.error,
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _handleSwitchAccount(
    BuildContext context,
    AuthService authService,
    SavedAccountModel account,
  ) async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    // إظهار نافذة تحميل غير قابلة للإغلاق لمنع أي تفاعل أثناء تبديل الحساب
    Get.dialog(
      PopScope(
        canPop: false,
        child: Directionality(
          textDirection: ui.TextDirection.rtl,
          child: AlertDialog(
            backgroundColor: isDark ? AppColors.darkCard : Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
            content: Row(
              children: [
                const SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.6,
                    color: AppColors.primaryMedium,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Text(
                    'جاري التحميل وتبديل الحساب...',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: isDark
                          ? AppColors.darkTextPrimary
                          : AppColors.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      barrierDismissible: false,
    );

    bool ok = false;
    try {
      ok = await authService.switchToSavedAccount(
        account,
        showErrorDialog: false,
      );
    } finally {
      if (Get.isDialogOpen == true) {
        Get.back();
      }
    }

    if (ok && context.mounted) {
      setState(() => _showAccountsDropdown = false);
      Navigator.of(context).pop();
    } else if (!ok && authService.error.value.isNotEmpty) {
      showMsgDialog(message: authService.error.value, type: MsgType.error);
    }
  }

  void _confirmRemoveSavedAccount(
    BuildContext context,
    AuthService authService,
    SavedAccountModel account,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accountTitle = account.displayName.isNotEmpty
        ? account.displayName
        : (account.isInvited ? 'مستخدم بالكود' : account.email);

    showDialog(
      context: context,
      builder: (dialogCtx) => Directionality(
        textDirection: ui.TextDirection.rtl,
        child: AlertDialog(
          backgroundColor: isDark ? AppColors.darkCard : Colors.white,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.error.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.delete_outline_rounded,
                  color: AppColors.error,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  'حذف الحساب من القائمة',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
              ),
            ],
          ),
          content: Text(
            'هل أنت متأكد من إزالة الحساب "$accountTitle" من قائمة الحسابات المسجلة على هذا الجهاز؟',
            style: TextStyle(
              fontSize: 14,
              color: isDark ? AppColors.darkTextSecondary : null,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogCtx).pop(),
              child: const Text(
                'إلغاء',
                style: TextStyle(color: AppColors.mediumGray),
              ),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.of(dialogCtx).pop();
                authService.removeSavedAccount(account);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.error,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: const Text('حذف'),
            ),
          ],
        ),
      ),
    );
  }

  void _showLogoutConfirm(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showDialog(
      context: context,
      builder: (context) => Directionality(
        textDirection: ui.TextDirection.rtl,
        child: AlertDialog(
          backgroundColor: isDark ? AppColors.darkBackground : Colors.white,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.error.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.logout_rounded,
                  color: AppColors.error,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              const Text(
                'تسجيل الخروج',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 17,
                ),
              ),
            ],
          ),
          content: const Text(
            'هل تريد تسجيل الخروج من حسابك؟ (سيبقى الحساب محفوظاً للوصول السريع لاحقاً)',
            style: TextStyle(fontSize: 14),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text(
                'إلغاء',
                style: TextStyle(color: AppColors.mediumGray),
              ),
            ),
            const SizedBox(width: 80),
            ElevatedButton(
              onPressed: () {
                Navigator.of(context).pop();
                Get.find<AuthService>().signOut();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.error,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: const Text('خروج'),
            ),
          ],
        ),
      ),
    );
  }
}
