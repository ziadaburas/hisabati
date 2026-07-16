import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:hisabati/controllers/dialog_helper.dart';
import '../controllers/entries_controller.dart';
import '../services/google_sheets_service.dart';
import '../services/database_service.dart';
import '../services/google_drive_service.dart';
import '../services/connectivity_service.dart';

// تعريف حالات المزامنة
enum SyncState { synced, syncing, pending, error, offline }

class SyncService extends GetxService {
  // ==========================================
  // الخدمات والتبعيات (Dependencies)
  // ==========================================
  final DatabaseService _db = DatabaseService();
  final GoogleDriveService driveService = GoogleDriveService();
  final GoogleSheetsService sheetsService = GoogleSheetsService();
  final ConnectivityService _connectivity = ConnectivityService();

  // ==========================================
  // المتغيرات التفاعلية (Rx Variables)
  // ==========================================
  final Rx<SyncState> syncState = SyncState.synced.obs;
  final RxString syncMessage = ''.obs;
  final RxInt pendingChanges = 0.obs;
  final RxBool isSyncing = false.obs;

  String? _currentUserId;

  // ==========================================
  // دورة الحياة (Lifecycle)
  // ==========================================
  @override
  void onInit() {
    super.onInit();
    _connectivity.init();

    // الاستماع لتغييرات الاتصال
    _connectivity.addListener(() {
      if (_connectivity.isOnline) {
        // عند الاتصال بالإنترنت - تحقق فوراً من القيود المعلقة وزامنها
        if (_currentUserId != null) {
          _autoSyncWithUserId(_currentUserId!);
        }
      } else {
        syncState.value = SyncState.offline;
        // عرض عدد القيود غير المزامنة عند قطع الاتصال
        if (_currentUserId != null) {
          _updatePendingCount(_currentUserId!);
        }
      }
    });
  }

  @override
  void onClose() {
    _connectivity.dispose();
    super.onClose();
  }

  // ==========================================
  // إعدادات المستخدم (User Setup)
  // ==========================================
  void setAccessToken(String? token) {
    if (token != null) {
      driveService.setAccessToken(token);
      sheetsService.setAccessToken(token);
    }
  }

  void setCurrentUser(String userId) {
    _currentUserId = userId;
    checkAndAutoSync(userId);
  }

  void reset() {
    _currentUserId = null;
    syncState.value = SyncState.synced;
    syncMessage.value = '';
    pendingChanges.value = 0;
    isSyncing.value = false;
  }

  // ==========================================
  // متابعة التغييرات المعلقة (Pending Changes)
  // ==========================================
  Future<void> _updatePendingCount(String userId) async {
    final count = await _db.countPendingChanges(userId);
    pendingChanges.value = count;
    if (count > 0 && !_connectivity.isOnline) {
      syncState.value = SyncState.pending;
      syncMessage.value = '$count قيد غير مزامن';
    }
  }

  Future<void> checkPendingChanges(String userId) async {
    final count = await _db.countPendingChanges(userId);
    pendingChanges.value = count;
    
    if (_connectivity.isOnline) {
      _autoSyncWithUserId(userId);
    } else {
      if (count > 0) {
        syncState.value = SyncState.pending;
        syncMessage.value = '$count قيد غير مزامن';
      } else {
        syncState.value = SyncState.offline;
      }
    }
  }

  Future<void> checkAndAutoSync(String userId) async {
    _currentUserId = userId;
    final count = await _db.countPendingChanges(userId);
    pendingChanges.value = count;

    if (count > 0) {
      if (_connectivity.isOnline) {
        syncState.value = SyncState.syncing;
        syncMessage.value = 'جاري المزامنة التلقائية...';
        _autoSyncWithUserId(userId);
      } else {
        syncState.value = SyncState.pending;
        syncMessage.value = '$count قيد غير مزامن';
      }
    } else if (!_connectivity.isOnline) {
      syncState.value = SyncState.offline;
      syncMessage.value = 'غير متصل بالإنترنت';
    }
  }

  void _autoSyncWithUserId(String userId) {
    Future.microtask(() => syncNow(userId));
  }

  // ==========================================
  // العمليات الأساسية للمزامنة (Core Sync Logic)
  // ==========================================
  Future<void> syncNow(String userId) async {
    if (isSyncing.value) return;
    _currentUserId = userId;

    if (!_connectivity.isOnline) {
      syncState.value = SyncState.offline;
      syncMessage.value = 'لا يوجد اتصال بالإنترنت';
      return;
    }

    isSyncing.value = true;
    syncState.value = SyncState.syncing;
    syncMessage.value = 'جاري المزامنة...';

    try {
      // 1. رفع التعديلات والحذف والإضافات
      await _syncEditEntries(userId);
      await _syncDeleteEntries(userId);
      await _syncNewEntries(userId);

      // 2. تحديث الحالة عند النجاح
      syncState.value = SyncState.synced;
      syncMessage.value = 'تمت المزامنة بنجاح';
      pendingChanges.value = 0;

      // 3. تحديث واجهة المستخدم بالقيود الجديدة
      try {
        Get.find<EntriesController>().loadEntries(userId);
      } catch (_) {}

      // 4. إخفاء رسالة النجاح بعد 3 ثواني
      Future.delayed(const Duration(seconds: 3), () {
        if (syncState.value == SyncState.synced) {
          syncMessage.value = '';
        }
      });
    } catch (e) {
      if (kDebugMode) debugPrint('Sync service error: $e');
      syncState.value = SyncState.error;
      syncMessage.value = 'خطأ في المزامنة، بياناتك المحلية سليمة';
    } finally {
      isSyncing.value = false;
    }
  }

  // ==========================================
  // دوال الرفع للـ Sheets المخفية (Private)
  // ==========================================
  Future<void> _syncNewEntries(String userId) async {
    final newPendingEntries = await _db.getNewPendingEntries(userId);
    if (newPendingEntries.isEmpty) return;
    
    for (var e in newPendingEntries) {
      var rowNumber = await sheetsService.appendRow(e.toList());
      if (rowNumber == null) throw Exception("error appending row");
      await _db.markAsSynced(userId, e.id, rowNumber: rowNumber);
    }
  }

  Future<void> _syncEditEntries(String userId) async {
    final entries = await _db.getEditPendingEntries(userId);
    if (entries.isEmpty) return;
    
    for (var e in entries) {
      await sheetsService.updateRowStatus(e.rowNumber, 0);
      var rowNumber = await sheetsService.appendRow(e.toList());
      if (rowNumber == null) throw Exception("error updating row");
      await _db.markAsSynced(userId, e.id, rowNumber: rowNumber);
    }
  }

  Future<void> _syncDeleteEntries(String userId) async {
    final entries = await _db.getDeletedEntries(userId);
    if (entries.isEmpty) return;
    
    for (var e in entries) {
      await sheetsService.updateRowStatus(e.rowNumber, -1);
      await _db.softDeleteEntry(userId, e.id);
    }
  }

  // ==========================================
  // دوال الحذف والاستعادة (Delete & Restore)
  // ==========================================
  Future<void> deleteAllCloudData(String userId) async {
    try {
      syncState.value = SyncState.syncing;
      syncMessage.value = 'جاري حذف البيانات السحابية...';
      
      await driveService.deleteAllData();
      
      syncState.value = SyncState.synced;
      syncMessage.value = 'تم حذف البيانات السحابية';
      Future.delayed(const Duration(seconds: 3), () {
        if (syncState.value == SyncState.synced) {
          syncMessage.value = '';
        }
      });
    } catch (e) {
      syncState.value = SyncState.error;
      syncMessage.value = 'فشل حذف البيانات السحابية';
      rethrow;
    }
  }

  void restoreBackup(String userId) async {
    await showConfirmDialog(
      message: 'تحذير: سيتم حذف جميع البيانات المحلية واستبدالها بالسحابة. هل تريد الاستمرار؟',
      onConfirm: () async {
        hideDialog(); 
        
        showLoadingDialog(
          message: "جاري استعادة البيانات من السحابة...",
          buttonText: "إلغاء",
        );

        bool isSuccess = false;

        try {
          var entries = await sheetsService.fetchActiveRows();
          if (entries != null) {
            await _db.clearUserData(userId);
            for (var e in entries) {
              await _db.insertEntry(userId, e.copyWith(syncStatus: 0));
            }
          }
          isSuccess = true;
        } catch (e) {
          isSuccess = false;
          if (kDebugMode) print("حدث خطأ أثناء الاستعادة: $e");
        } finally {
          hideDialog(); 
          try {
            Get.find<EntriesController>().loadEntries(userId);
          } catch (_) {}
        }

        if (isSuccess) {
          showMsgDialog(
            message: "تم استعادة البيانات السحابية واستبدالها بنجاح.",
            type: MsgType.success,
          );
        } else {
          showMsgDialog(
            message: "فشل في استعادة البيانات، يرجى المحاولة لاحقاً.",
            type: MsgType.error,
          );
        }
      },
    );
  }
}