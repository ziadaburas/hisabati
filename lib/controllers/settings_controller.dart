import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:hisabati/services/sync_service.dart';
import 'dart:ui' as ui;

import '../services/auth_service.dart';
import '../services/database_service.dart';
import 'theme_controller.dart';
import 'entries_controller.dart';
import 'dialog_helper.dart';
import '../theme/app_theme.dart';

class SettingsController extends GetxController {
  final authService = Get.find<AuthService>();
  final syncController = Get.find<SyncService>();
  final themeController = Get.find<ThemeController>();
  final entriesController = Get.find<EntriesController>();

  // ==========================================
  // صناديق الحوار (Dialogs)
  // ==========================================

  void confirmCloudRestore(bool isDark) {
    Get.dialog(
      Directionality(
        textDirection: ui.TextDirection.rtl,
        child: AlertDialog(
          backgroundColor: isDark ? AppColors.darkCard : Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.orange.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.warning_amber_rounded,
                  color: Colors.orange,
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              Text(
                'تحذير: استعادة البيانات',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                  color: isDark ? AppColors.darkTextPrimary : null,
                ),
              ),
            ],
          ),
          content: Text(
            'سيتم حذف جميع البيانات الحالية المخزنة محلياً على هذا الجهاز واستبدالها بالنسخة المرفوعة على السحابة.\n\nهل أنت متأكد من الاستمرار؟',
            style: TextStyle(
              fontSize: 14,
              color: isDark ? AppColors.darkTextSecondary : null,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Get.back(),
              child: Text(
                'إلغاء',
                style: TextStyle(
                  color: isDark
                      ? AppColors.darkTextSecondary
                      : AppColors.mediumGray,
                ),
              ),
            ),
            ElevatedButton(
              onPressed: () async {
                Get.back();
                await restoreFromCloud();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.orange,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: const Text('استعادة واستبدال'),
            ),
          ],
        ),
      ),
    );
  }

  void confirmDeleteLocalData(bool isDark) {
    Get.dialog(
      Directionality(
        textDirection: ui.TextDirection.rtl,
        child: AlertDialog(
          backgroundColor: isDark ? AppColors.darkCard : Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.orange.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.delete_sweep_rounded,
                  color: Colors.orange,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Text(
                'حذف البيانات المحلية',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                  color: isDark ? AppColors.darkTextPrimary : null,
                ),
              ),
            ],
          ),
          content: Text(
            'سيتم حذف جميع القيود المخزنة محلياً على هذا الجهاز.\n\nملاحظة: البيانات السحابية لن تتأثر ويمكنك استعادتها لاحقاً.',
            style: TextStyle(
              fontSize: 14,
              color: isDark ? AppColors.darkTextSecondary : null,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Get.back(),
              child: Text(
                'إلغاء',
                style: TextStyle(
                  color: isDark
                      ? AppColors.darkTextSecondary
                      : AppColors.mediumGray,
                ),
              ),
            ),
            ElevatedButton(
              onPressed: () async {
                Get.back();
                await deleteLocalData();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.orange,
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

  void confirmDeleteCloudData(bool isDark) {
    if (!authService.isOwner) {
      showMsgDialog(
        message: 'حذف البيانات السحابية متاح لمالك الحساب فقط.',
        type: MsgType.warning,
      );
      return;
    }

    Get.dialog(
      Directionality(
        textDirection: ui.TextDirection.rtl,
        child: AlertDialog(
          backgroundColor: isDark ? AppColors.darkCard : Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.error.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.cloud_off_rounded,
                  color: AppColors.error,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'حذف البيانات السحابية',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                    color: isDark ? AppColors.darkTextPrimary : null,
                  ),
                ),
              ),
            ],
          ),
          content: Text(
            'سيتم حذف جميع القيود المخزنة في Google Sheets و Google Drive بشكل نهائي. هذا الإجراء لا يمكن التراجع عنه.',
            style: TextStyle(
              fontSize: 14,
              color: isDark ? AppColors.darkTextSecondary : null,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Get.back(),
              child: Text(
                'إلغاء',
                style: TextStyle(
                  color: isDark
                      ? AppColors.darkTextSecondary
                      : AppColors.mediumGray,
                ),
              ),
            ),
            ElevatedButton(
              onPressed: () async {
                Get.back();
                await deleteCloudData();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.error,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: const Text('حذف نهائي'),
            ),
          ],
        ),
      ),
    );
  }

  void confirmLogout(bool isDark) {
    Get.dialog(
      Directionality(
        textDirection: ui.TextDirection.rtl,
        child: AlertDialog(
          backgroundColor: isDark ? AppColors.darkCard : Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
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
              Text(
                'تسجيل الخروج',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 17,
                  color: isDark ? AppColors.darkTextPrimary : null,
                ),
              ),
            ],
          ),
          content: Text(
            'هل تريد تسجيل الخروج من حسابك؟',
            style: TextStyle(
              fontSize: 14,
              color: isDark ? AppColors.darkTextSecondary : null,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Get.back(),
              child: Text(
                'إلغاء',
                style: TextStyle(
                  color: isDark
                      ? AppColors.darkTextSecondary
                      : AppColors.mediumGray,
                ),
              ),
            ),
            ElevatedButton(
              onPressed: () {
                Get.back();
                authService.signOut();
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

  // ==========================================
  // العمليات والدوال (Logic Methods)
  // ==========================================

  Future<void> toggleAutoSync(bool enabled) async {
    await syncController.setAutoSyncEnabled(enabled);
  }

  Future<void> restoreFromCloud() async {
    try {
      final workspaceId = authService.activeWorkspaceId;
      if (workspaceId.isEmpty) return;
      await syncController.restoreBackup(workspaceId);
    } catch (e) {
      showMsgDialog(
        message: 'حدث خطأ أثناء عملية الاستعادة: $e',
        type: MsgType.error,
      );
    }
  }

  Future<void> deleteLocalData() async {
    try {
      final workspaceId = authService.activeWorkspaceId;
      if (workspaceId.isEmpty) return;

      final db = DatabaseService();
      await db.clearUserData(workspaceId);

      await entriesController.loadEntries(workspaceId);

      showMsgDialog(
        message: 'تم حذف جميع البيانات المحلية بنجاح',
        type: MsgType.success,
      );
    } catch (e) {
      showMsgDialog(message: 'فشل حذف البيانات: $e', type: MsgType.error);
    }
  }

  Future<void> deleteCloudData() async {
    if (!authService.isOwner) {
      showMsgDialog(
        message: 'حذف البيانات السحابية متاح لمالك الحساب فقط.',
        type: MsgType.warning,
      );
      return;
    }

    try {
      final workspaceId = authService.activeWorkspaceId;
      final success = await syncController.deleteAllCloudData(workspaceId);

      if (success) {
        showMsgDialog(
          message: 'تم حذف جميع البيانات السحابية بنجاح',
          type: MsgType.success,
        );
      } else {
        showMsgDialog(
          message: 'فشل حذف البيانات السحابية',
          type: MsgType.error,
        );
      }
    } catch (e) {
      showMsgDialog(message: 'فشل حذف البيانات: $e', type: MsgType.error);
    }
  }
}
