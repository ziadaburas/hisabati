import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:hisabati/controllers/dialog_helper.dart';
import 'package:hisabati/core/exts.dart';
import 'package:hisabati/services/sync_service.dart';
import '../models/entry_model.dart';
import '../services/auth_service.dart';
import '../services/database_service.dart';
import '../theme/app_theme.dart';

class EntriesController extends GetxController {
  final DatabaseService _db = DatabaseService();

  static const int pageSize = 25;

  final RxList<EntryModel> entries = <EntryModel>[].obs;
  final RxString searchQuery = ''.obs;
  final RxInt visibleCount = pageSize.obs;
  final RxBool isLoading = false.obs;
  final RxString error = ''.obs;

  List<EntryModel> get filteredEntries {
    final q = searchQuery.value.trim().toLowerCase();
    if (q.isEmpty) return entries;
    final qCleanNumber = normalizeDigits(q).replaceAll(',', '');

    return entries.where((e) {
      final dateIso = e.date.toString().split(' ').first.toLowerCase();
      final dateDmy =
          '${e.date.day.toString().padLeft(2, '0')}/${e.date.month.toString().padLeft(2, '0')}/${e.date.year}';
      return e.customerName.toLowerCase().contains(q) ||
          e.itemName.toLowerCase().contains(q) ||
          e.amount.toString().contains(qCleanNumber) ||
          e.amount.formatAmount.contains(q) ||
          e.note.toLowerCase().contains(q) ||
          e.paymentType.toLowerCase().contains(q) ||
          e.typeLabel.toLowerCase().contains(q) ||
          e.quantity.toString().contains(qCleanNumber) ||
          dateIso.contains(q) ||
          dateDmy.contains(q);
    }).toList();
  }

  List<EntryModel> get visibleEntries {
    final source = filteredEntries;
    final end = visibleCount.value < source.length
        ? visibleCount.value
        : source.length;
    return source.sublist(0, end);
  }

  bool get hasMoreEntries => filteredEntries.length > visibleCount.value;

  int get remainingEntriesCount {
    final total = filteredEntries.length;
    return total > visibleCount.value ? total - visibleCount.value : 0;
  }

  void setSearchQuery(String query) {
    searchQuery.value = query;
    resetPagination();
  }

  void clearSearch() {
    searchQuery.value = '';
    resetPagination();
  }

  void loadMoreEntries() {
    visibleCount.value += pageSize;
  }

  void resetPagination() {
    visibleCount.value = pageSize;
  }

  AuthService get _authService => Get.find<AuthService>();

  bool _ensureWritePermission() {
    if (!_authService.canWrite) {
      showMsgDialog(
        message: 'حسابك في وضع القراءة فقط، لا تملك صلاحية الإضافة أو التعديل أو الحذف.',
        type: MsgType.warning,
      );
      return false;
    }
    return true;
  }

  // Computed values
  double get totalCredit =>
      entries.where((e) => e.isCredit).fold(0.0, (sum, e) => sum + e.amount);

  double get totalDebit =>
      entries.where((e) => !e.isCredit).fold(0.0, (sum, e) => sum + e.amount);

  double get totalBalance => totalCredit - totalDebit;

  List<EntryModel> getCustomerEntries(String customerName) {
    return entries.where((e) => e.customerName == customerName).toList()
      ..sort((a, b) => b.date.compareTo(a.date));
  }

  List<MapEntry<String, CustomerSummary>> get customerSummaries {
    final Map<String, CustomerSummary> customers = {};

    for (final entry in entries) {
      if (entry.customerName.isNotEmpty) {
        if (!customers.containsKey(entry.customerName)) {
          customers[entry.customerName] = CustomerSummary(
            name: entry.customerName,
            totalCredit: 0,
            totalDebit: 0,
            entryCount: 0,
          );
        }
        final summary = customers[entry.customerName]!;
        customers[entry.customerName] = CustomerSummary(
          name: entry.customerName,
          totalCredit: summary.totalCredit + (entry.isCredit ? entry.amount : 0),
          totalDebit: summary.totalDebit + (!entry.isCredit ? entry.amount : 0),
          entryCount: summary.entryCount + 1,
        );
      }
    }

    final sorted = customers.entries.toList()
      ..sort((a, b) => b.value.entryCount.compareTo(a.value.entryCount));

    return sorted;
  }

  List<String> get customerNames {
    final Map<String, int> frequency = {};
    for (final e in entries) {
      if (e.customerName.isNotEmpty) {
        frequency[e.customerName] = (frequency[e.customerName] ?? 0) + 1;
      }
    }
    final sorted = frequency.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return sorted.map((e) => e.key).toList();
  }

  List<String> get notesSuggestions {
    final Map<String, int> frequency = {};
    for (final e in entries) {
      if (e.note.isNotEmpty) {
        frequency[e.note] = (frequency[e.note] ?? 0) + 1;
      }
    }
    final sorted = frequency.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return sorted.map((e) => e.key).toList();
  }

  List<String> get itemNameSuggestions {
    final Map<String, int> frequency = {};
    for (final e in entries) {
      if (e.itemName.isNotEmpty) {
        frequency[e.itemName] = (frequency[e.itemName] ?? 0) + 1;
      }
    }
    final sorted = frequency.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return sorted.map((e) => e.key).toList();
  }

  List<String> get paymentTypeSuggestions {
    final Map<String, int> frequency = {};
    for (final e in entries) {
      if (e.paymentType.isNotEmpty) {
        frequency[e.paymentType] = (frequency[e.paymentType] ?? 0) + 1;
      }
    }
    final sorted = frequency.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return sorted.map((e) => e.key).toList();
  }

  Future<void> loadEntries(String workspaceId) async {
    if (workspaceId.isEmpty) return;
    isLoading.value = true;
    try {
      final result = await _db.getEntries(workspaceId);
      entries.assignAll(result);
      error.value = '';
    } catch (e) {
      error.value = e.toString();
    }
    isLoading.value = false;
  }

  Future<bool> addEntry(String workspaceId, EntryModel entry) async {
    if (!_ensureWritePermission()) return false;
    try {
      final actor = _authService.user.value?.email ?? '';
      final now = DateTime.now();
      final newEntry = entry.copyWith(
        id: entry.id.isEmpty
            ? '${now.microsecondsSinceEpoch}'
            : entry.id,
        syncStatus: 1,
        isActive: 1,
        updatedBy: actor,
        updatedAt: now,
      );
      await _db.insertEntry(workspaceId, newEntry);
      await loadEntries(workspaceId);

      _notifySyncNeeded(workspaceId);
      return true;
    } catch (e) {
      error.value = e.toString();
      return false;
    }
  }

  Future<bool> updateEntry(String workspaceId, EntryModel entry) async {
    if (!_ensureWritePermission()) return false;
    try {
      final actor = _authService.user.value?.email ?? '';
      await _db.updateEntry(
        workspaceId,
        entry.copyWith(
          syncStatus: 1,
          updatedBy: actor,
          updatedAt: DateTime.now(),
        ),
      );
      await loadEntries(workspaceId);
      _notifySyncNeeded(workspaceId);
      return true;
    } catch (e) {
      error.value = e.toString();
      return false;
    }
  }

  Future<bool> deleteEntry(String workspaceId, String entryId) async {
    if (!_ensureWritePermission()) return false;
    try {
      await _db.softDeleteEntry(workspaceId, entryId);
      await loadEntries(workspaceId);
      _notifySyncNeeded(workspaceId);
      return true;
    } catch (e) {
      error.value = e.toString();
      return false;
    }
  }

  void _notifySyncNeeded(String workspaceId) {
    try {
      final syncController = Get.find<SyncService>();
      syncController.checkPendingChanges(workspaceId);
    } catch (_) {}
  }

  void clearEntries() {
    entries.clear();
    searchQuery.value = '';
    resetPagination();
  }

  void confirmDelete(EntryModel entry) {
    if (!_ensureWritePermission()) return;

    final workspaceId = _authService.activeWorkspaceId;
    if (workspaceId.isEmpty) return;

    final isDark = Theme.of(Get.context!).brightness == Brightness.dark;

    Get.defaultDialog(
      title: 'حذف القيد',
      titleStyle: TextStyle(
        fontWeight: FontWeight.bold,
        color: isDark ? AppColors.darkTextPrimary : null,
      ),
      middleText:
          'هل أنت متأكد من حذف هذا القيد؟\n\n${entry.isCredit ? "دخل" : "خرج"} - ${entry.amount.formatAmount}',
      middleTextStyle: TextStyle(
        color: isDark ? AppColors.darkTextSecondary : null,
      ),
      backgroundColor: isDark ? AppColors.darkCard : Colors.white,
      textConfirm: 'حذف',
      textCancel: 'إلغاء',
      confirmTextColor: Colors.white,
      buttonColor: Colors.red,
      cancelTextColor: AppColors.primaryMedium,
      onConfirm: () async {
        Get.back();
        final ok = await deleteEntry(workspaceId, entry.id);
        if (ok) {
          showMsgDialog(message: 'تم حذف القيد بنجاح', type: MsgType.success);
        }
      },
    );
  }
}
