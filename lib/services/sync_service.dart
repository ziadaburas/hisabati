import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../controllers/dialog_helper.dart';
import '../controllers/entries_controller.dart';
import '../models/entry_model.dart';
import 'auth_service.dart';
import 'connectivity_service.dart';
import 'database_service.dart';
import 'google_drive_service.dart';
import 'google_sheets_service.dart';

// تعريف حالات المزامنة
enum SyncState { synced, syncing, pending, error, offline }

class SyncService extends GetxService {
  // ==========================================
  // الخدمات والتبعيات (Dependencies)
  // ==========================================
  final DatabaseService _db = DatabaseService();
  final GoogleDriveService driveService = GoogleDriveService();
  late final GoogleSheetsService sheetsService =
      GoogleSheetsService(driveService: driveService);
  final ConnectivityService _connectivity = ConnectivityService();

  static const String _prefAutoSync = 'hisabati_auto_sync_enabled';

  // ==========================================
  // المتغيرات التفاعلية (Rx Variables)
  // ==========================================
  final Rx<SyncState> syncState = SyncState.synced.obs;
  final RxString syncMessage = ''.obs;
  final RxInt pendingChanges = 0.obs;
  final RxBool isSyncing = false.obs;
  final RxBool isAutoSyncEnabled = true.obs;

  String? _currentWorkspaceId;
  bool _pendingResyncRequested = false;

  // ==========================================
  // دورة الحياة (Lifecycle)
  // ==========================================
  @override
  void onInit() {
    super.onInit();
    _loadAutoSyncPreference();
    _connectivity.init();

    _connectivity.addListener(() {
      if (_connectivity.isOnline) {
        if (_currentWorkspaceId != null) {
          if (isAutoSyncEnabled.value) {
            _autoSyncWithWorkspaceId(_currentWorkspaceId!);
          } else {
            _updatePendingCount(_currentWorkspaceId!);
          }
        }
      } else {
        syncState.value = SyncState.offline;
        if (_currentWorkspaceId != null) {
          _updatePendingCount(_currentWorkspaceId!);
        }
      }
    });
  }

  Future<void> _loadAutoSyncPreference() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      isAutoSyncEnabled.value = prefs.getBool(_prefAutoSync) ?? true;
    } catch (e) {
      if (kDebugMode) debugPrint('Load autoSync pref error: $e');
    }
  }

  /// تفعيل أو إيقاف المزامنة التلقائية وحفظ الخيار
  Future<void> setAutoSyncEnabled(bool enabled) async {
    isAutoSyncEnabled.value = enabled;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefAutoSync, enabled);
    } catch (e) {
      if (kDebugMode) debugPrint('Save autoSync pref error: $e');
    }

    if (_currentWorkspaceId != null && _currentWorkspaceId!.isNotEmpty) {
      if (enabled) {
        await checkAndAutoSync(_currentWorkspaceId!);
      } else {
        await _updatePendingCount(_currentWorkspaceId!);
      }
    }
  }

  @override
  void onClose() {
    _connectivity.dispose();
    super.onClose();
  }

  // ==========================================
  // إعدادات المستخدم والجدول (Setup)
  // ==========================================
  void setAccessToken(String? token) {
    driveService.setAccessToken(token);
    sheetsService.setAccessToken(token);
  }

  void setSpreadsheetId(String? spreadsheetId) {
    sheetsService.setSpreadsheetId(spreadsheetId);
  }

  void setCurrentUser(String workspaceId) {
    _currentWorkspaceId = workspaceId;
    checkAndAutoSync(workspaceId);
  }

  void reset() {
    _currentWorkspaceId = null;
    _pendingResyncRequested = false;
    syncState.value = SyncState.synced;
    syncMessage.value = '';
    pendingChanges.value = 0;
    isSyncing.value = false;
    driveService.reset();
    sheetsService.reset();
  }

  // ==========================================
  // متابعة التغييرات المعلقة (Pending Changes)
  // ==========================================
  Future<void> _updatePendingCount(String workspaceId) async {
    final count = await _db.countPendingChanges(workspaceId);
    pendingChanges.value = count;
    if (count > 0) {
      syncState.value = SyncState.pending;
      if (!_connectivity.isOnline) {
        syncMessage.value = '$count قيد غير مزامن';
      } else if (!isAutoSyncEnabled.value) {
        syncMessage.value = '$count قيد غير مزامن (المزامنة التلقائية متوقفة)';
      }
    } else if (!_connectivity.isOnline) {
      syncState.value = SyncState.offline;
      syncMessage.value = 'غير متصل بالإنترنت';
    } else if (!isSyncing.value) {
      syncState.value = SyncState.synced;
      syncMessage.value = '';
    }
  }

  Future<void> checkPendingChanges(String workspaceId) async {
    _currentWorkspaceId = workspaceId;
    final count = await _db.countPendingChanges(workspaceId);
    pendingChanges.value = count;

    if (_connectivity.isOnline && isAutoSyncEnabled.value) {
      _autoSyncWithWorkspaceId(workspaceId);
    } else {
      if (count > 0) {
        syncState.value = SyncState.pending;
        syncMessage.value = !_connectivity.isOnline
            ? '$count قيد غير مزامن'
            : '$count قيد غير مزامن (المزامنة التلقائية متوقفة)';
      } else if (!_connectivity.isOnline) {
        syncState.value = SyncState.offline;
      } else {
        syncState.value = SyncState.synced;
        syncMessage.value = '';
      }
    }
  }

  Future<void> checkAndAutoSync(String workspaceId) async {
    _currentWorkspaceId = workspaceId;
    final count = await _db.countPendingChanges(workspaceId);
    pendingChanges.value = count;

    if (_connectivity.isOnline && isAutoSyncEnabled.value) {
      _autoSyncWithWorkspaceId(workspaceId);
    } else if (count > 0) {
      syncState.value = SyncState.pending;
      syncMessage.value = !_connectivity.isOnline
          ? '$count قيد غير مزامن'
          : '$count قيد غير مزامن (المزامنة التلقائية متوقفة)';
    } else if (!_connectivity.isOnline) {
      syncState.value = SyncState.offline;
      syncMessage.value = 'غير متصل بالإنترنت';
    } else {
      syncState.value = SyncState.synced;
      syncMessage.value = '';
    }
  }

  void _autoSyncWithWorkspaceId(String workspaceId) {
    if (!isAutoSyncEnabled.value) return;
    Future.microtask(() => syncNow(workspaceId));
  }

  // ==========================================
  // العمليات الأساسية للمزامنة (Google Sheets + Drive فقط بدون Firestore)
  // ==========================================
  Future<void> syncNow(String workspaceId) async {
    if (workspaceId.isEmpty) return;
    if (isSyncing.value) {
      _pendingResyncRequested = true;
      return;
    }
    _currentWorkspaceId = workspaceId;

    if (!_connectivity.isOnline) {
      final count = await _db.countPendingChanges(workspaceId);
      pendingChanges.value = count;
      syncState.value = count > 0 ? SyncState.pending : SyncState.offline;
      syncMessage.value = count > 0
          ? '$count قيد غير مزامن - لا يوجد اتصال'
          : 'لا يوجد اتصال بالإنترنت';
      return;
    }

    isSyncing.value = true;
    syncState.value = SyncState.syncing;
    syncMessage.value = 'جاري المزامنة...';

    try {
      final auth = Get.find<AuthService>();
      final currentUser = auth.user.value;
      if (currentUser == null) return;

      if (currentUser.isInvited) {
        // مستخدم داخل بالكود (مستقل عن Google - قراءة فقط)
        await _runInvitedReadOnlySync(workspaceId);
      } else {
        // المالك (مزامنة ثنائية كاملة عبر Google Sheets API v4 + Google Drive)
        await _executeWithTokenRefresh(() => _runOwnerSyncPipeline(workspaceId));
      }

      if (!auth.isLoggedIn) return;

      final remaining = await _db.countPendingChanges(workspaceId);
      pendingChanges.value = remaining;

      syncState.value = remaining == 0 ? SyncState.synced : SyncState.pending;
      syncMessage.value = remaining == 0
          ? (auth.canWrite ? 'تمت المزامنة بنجاح' : 'تم تحديث البيانات بنجاح')
          : '$remaining قيد بانتظار المزامنة';

      try {
        await Get.find<EntriesController>().loadEntries(workspaceId);
      } catch (_) {}

      Future.delayed(const Duration(seconds: 3), () {
        if (syncState.value == SyncState.synced) {
          syncMessage.value = '';
        }
      });
    } on SheetsPermissionDeniedException catch (e) {
      if (kDebugMode) debugPrint('Sync permission error: $e');
      syncState.value = SyncState.error;
      syncMessage.value = e.message;
    } catch (e) {
      if (kDebugMode) debugPrint('Sync service error: $e');
      final remaining = await _db.countPendingChanges(workspaceId);
      pendingChanges.value = remaining;
      syncState.value = SyncState.error;
      syncMessage.value = 'خطأ في المزامنة، بياناتك المحلية سليمة';
    } finally {
      isSyncing.value = false;
      if (_pendingResyncRequested &&
          _currentWorkspaceId != null &&
          isAutoSyncEnabled.value) {
        _pendingResyncRequested = false;
        Future.microtask(() => syncNow(_currentWorkspaceId!));
      } else {
        _pendingResyncRequested = false;
      }
    }
  }

  /// مزامنة القراءة فقط لمستخدمي الكود (مباشرة من Google Sheets بدون حساب Google)
  Future<void> _runInvitedReadOnlySync(String workspaceId) async {
    final auth = Get.find<AuthService>();
    final stillValid = await auth.revalidateInvitedSession();
    if (!stillValid) return;

    final spreadsheetId = auth.user.value?.spreadsheetId ?? '';
    if (spreadsheetId.isEmpty) return;

    final cloudEntries = await sheetsService.fetchPublicActiveRows(spreadsheetId);
    if (cloudEntries != null) {
      await _db.reconcileWithCloud(workspaceId, cloudEntries);
    }
  }

  /// تنفيذ عملية للمالك مع تحديث تلقائي لتوكن Google عند انتهائه (401)
  Future<T> _executeWithTokenRefresh<T>(Future<T> Function() action) async {
    final auth = Get.find<AuthService>();
    if (auth.user.value?.accessToken == null ||
        auth.user.value!.accessToken!.isEmpty) {
      await auth.refreshToken();
    }

    try {
      return await action();
    } on SheetsUnauthorizedException {
      final newToken = await auth.refreshToken();
      if (newToken == null || newToken.isEmpty) rethrow;
      return await action();
    }
  }

  /// مزامنة المالك الثنائية الكاملة (Push + Pull عبر Google Sheets API v4 + Drive Backup)
  Future<void> _runOwnerSyncPipeline(String workspaceId) async {
    sheetsService.setSpreadsheetId(null);

    // 1. مرحلة الرفع (Push)
    final hasPending = await _db.countPendingChanges(workspaceId) > 0;
    if (hasPending) {
      final rowMap = await sheetsService.fetchEntryIdToRowMap(
        createIfMissing: true,
      );
      await _syncEditEntries(workspaceId, rowMap);
      await _syncDeleteEntries(workspaceId, rowMap);
      await _syncNewEntries(workspaceId, rowMap);
    }

    // 2. مرحلة السحب والدمج (Pull & Reconcile)
    final cloudEntries = await sheetsService.fetchActiveRows(
      createIfMissing: true,
    );

    if (cloudEntries != null) {
      await _db.reconcileWithCloud(workspaceId, cloudEntries);

      // 3. حفظ نسخة احتياطية إضافية في Google Drive
      unawaited(driveService.uploadEntries(cloudEntries));
    }
  }

  // ==========================================
  // دوال الرفع لـ Google Sheets (Idempotent & Safe)
  // ==========================================

  Future<void> _syncNewEntries(
    String workspaceId,
    Map<String, int> rowMap,
  ) async {
    final newPendingEntries = await _db.getNewPendingEntries(workspaceId);
    if (newPendingEntries.isEmpty) return;

    for (final entry in newPendingEntries) {
      final existingRow = rowMap[entry.id];
      int? rowNumber;

      if (existingRow != null && existingRow > 0) {
        final ok = await sheetsService.updateEntryRow(existingRow, entry);
        if (!ok) throw Exception('فشل تحديث صف موجود أثناء الرفع');
        rowNumber = existingRow;
      } else {
        rowNumber = await sheetsService.appendEntry(entry);
        if (rowNumber == null) {
          throw Exception('فشل إضافة صف جديد إلى Google Sheets');
        }
        rowMap[entry.id] = rowNumber;
      }

      await _db.markAsSynced(workspaceId, entry.id, rowNumber: rowNumber);
    }
  }

  Future<void> _syncEditEntries(
    String workspaceId,
    Map<String, int> rowMap,
  ) async {
    final entries = await _db.getEditPendingEntries(workspaceId);
    if (entries.isEmpty) return;

    for (final entry in entries) {
      final targetRow = rowMap[entry.id] ?? entry.rowNumber;
      int? finalRow;

      if (targetRow > 0) {
        final ok = await sheetsService.updateEntryRow(targetRow, entry);
        if (!ok) throw Exception('فشل تحديث القيد في Google Sheets');
        finalRow = targetRow;
      } else {
        finalRow = await sheetsService.appendEntry(entry);
        if (finalRow == null) throw Exception('فشل رفع القيد المعدّل');
        rowMap[entry.id] = finalRow;
      }

      await _db.markAsSynced(workspaceId, entry.id, rowNumber: finalRow);
    }
  }

  Future<void> _syncDeleteEntries(
    String workspaceId,
    Map<String, int> rowMap,
  ) async {
    final entries = await _db.getDeletedEntries(workspaceId);
    if (entries.isEmpty) return;

    for (final entry in entries) {
      final targetRow = rowMap[entry.id] ?? entry.rowNumber;

      if (targetRow > 0) {
        final ok = await sheetsService.updateRowStatus(targetRow, -1);
        if (!ok) throw Exception('فشل حذف القيد من Google Sheets');
      }

      // حذف نهائي محلياً بعد نجاح الحذف السحابي
      await _db.hardDeleteEntry(workspaceId, entry.id);
    }
  }

  // ==========================================
  // دوال الحذف السحابي والاستعادة (Delete & Restore)
  // ==========================================

  Future<bool> deleteAllCloudData(String workspaceId) async {
    final auth = Get.find<AuthService>();
    if (!auth.isOwner) {
      showMsgDialog(
        message: 'هذه العملية متاحة لمالك الحساب فقط.',
        type: MsgType.warning,
      );
      return false;
    }

    try {
      syncState.value = SyncState.syncing;
      syncMessage.value = 'جاري حذف البيانات السحابية...';

      final sheetCleared = await _executeWithTokenRefresh(
        () => sheetsService.clearAllEntries(),
      );
      final driveDeleted = await driveService.deleteAllData();

      syncState.value = SyncState.synced;
      syncMessage.value = 'تم حذف البيانات السحابية';
      Future.delayed(const Duration(seconds: 3), () {
        if (syncState.value == SyncState.synced) {
          syncMessage.value = '';
        }
      });
      return sheetCleared || driveDeleted;
    } catch (e) {
      syncState.value = SyncState.error;
      syncMessage.value = 'فشل حذف البيانات السحابية';
      return false;
    }
  }

  Future<void> restoreBackup(String workspaceId) async {
    if (!_connectivity.isOnline) {
      showMsgDialog(
        message: 'لا يوجد اتصال بالإنترنت لاستعادة البيانات.',
        type: MsgType.warning,
      );
      return;
    }

    showLoadingDialog(
      message: 'جاري استعادة البيانات من السحابة...',
      buttonText: 'إغلاق',
    );

    bool isSuccess = false;

    try {
      final auth = Get.find<AuthService>();
      List<EntryModel>? entries;

      if (auth.isInvited) {
        final stillValid = await auth.revalidateInvitedSession();
        if (!stillValid) {
          hideDialog();
          return;
        }
        final sheetId = auth.user.value?.spreadsheetId ?? '';
        if (sheetId.isNotEmpty) {
          entries = await sheetsService.fetchPublicActiveRows(sheetId);
        }
      } else {
        entries = await _executeWithTokenRefresh(
          () => sheetsService.fetchActiveRows(createIfMissing: false),
        );

        // خطة بديلة للمالك من نسخة Google Drive الاحتياطية
        if (entries == null || entries.isEmpty) {
          final driveEntries = await driveService.downloadEntries();
          if (driveEntries != null && driveEntries.isNotEmpty) {
            entries = driveEntries;
          }
        }
      }

      if (entries != null) {
        await _db.clearUserData(workspaceId);
        for (final entry in entries) {
          await _db.insertEntry(workspaceId, entry.copyWith(syncStatus: 0));
        }
        pendingChanges.value = 0;
        isSuccess = true;
      }
    } catch (e) {
      isSuccess = false;
      if (kDebugMode) debugPrint('حدث خطأ أثناء الاستعادة: $e');
    } finally {
      hideDialog();
      try {
        await Get.find<EntriesController>().loadEntries(workspaceId);
      } catch (_) {}
    }

    if (isSuccess) {
      showMsgDialog(
        message: 'تم استعادة البيانات السحابية بنجاح.',
        type: MsgType.success,
      );
    } else {
      showMsgDialog(
        message:
            'فشل في استعادة البيانات، يرجى التأكد من الاتصال والمحاولة لاحقاً.',
        type: MsgType.error,
      );
    }
  }
}
