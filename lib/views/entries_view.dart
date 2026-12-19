import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import '../controllers/entries_controller.dart';
import '../models/entry_model.dart';
import '../services/auth_service.dart';
import '../services/sync_service.dart';
import '../theme/app_theme.dart';
import '../widgets/card_entry.dart';
import 'add_entry_view.dart';

class EntriesView extends StatefulWidget {
  const EntriesView({super.key});

  @override
  State<EntriesView> createState() => _EntriesViewState();
}

class _EntriesViewState extends State<EntriesView> {
  final TextEditingController _searchController = TextEditingController();
  final amountFormatter = NumberFormat('#,##0', 'en_US');
  final dateFormatter = DateFormat('dd/MM/yyyy', 'en_US');

  @override
  void initState() {
    super.initState();
    final entriesController = Get.find<EntriesController>();
    _searchController.text = entriesController.searchQuery.value;
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final entriesController = Get.find<EntriesController>();
    final authService = Get.find<AuthService>();
    final syncService = Get.find<SyncService>();
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Directionality(
      textDirection: ui.TextDirection.rtl,
      child: Column(
        children: [
          // ===== شريط البحث الشامل في القيود =====
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
            child: Obx(() {
              final hasQuery = entriesController.searchQuery.value.isNotEmpty;
              if (!hasQuery && _searchController.text.isNotEmpty) {
                _searchController.clear();
              }
              return TextField(
                controller: _searchController,
                onChanged: entriesController.setSearchQuery,
                style: TextStyle(
                  fontSize: 13.5,
                  color: isDark
                      ? AppColors.darkTextPrimary
                      : AppColors.textPrimary,
                ),
                decoration: InputDecoration(
                  hintText: 'ابحث بالعميل، الصنف، المبلغ، الدفع، الملاحظة...',
                  hintStyle: TextStyle(
                    fontSize: 12.5,
                    color: isDark
                        ? AppColors.darkTextSecondary
                        : AppColors.textSubtitle,
                  ),
                  prefixIcon: Icon(
                    Icons.search_rounded,
                    color: isDark
                        ? AppColors.primaryLight
                        : AppColors.primaryMedium,
                    size: 21,
                  ),
                  suffixIcon: hasQuery
                      ? IconButton(
                          tooltip: 'مسح البحث',
                          onPressed: () {
                            _searchController.clear();
                            entriesController.clearSearch();
                          },
                          icon: Icon(
                            Icons.close_rounded,
                            size: 19,
                            color: isDark
                                ? AppColors.darkTextSecondary
                                : AppColors.mediumGray,
                          ),
                        )
                      : null,
                  filled: true,
                  fillColor: isDark ? AppColors.darkCard : Colors.white,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 11,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(13),
                    borderSide: BorderSide(
                      color:
                          isDark ? AppColors.darkDivider : AppColors.lightGray,
                    ),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(13),
                    borderSide: BorderSide(
                      color:
                          isDark ? AppColors.darkDivider : AppColors.lightGray,
                    ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(13),
                    borderSide: const BorderSide(
                      color: AppColors.primaryMedium,
                      width: 1.5,
                    ),
                  ),
                ),
              );
            }),
          ),

          // ===== قائمة القيود =====
          Expanded(
            child: Obx(() {
              final canWrite = authService.canWrite;
              final hasQuery =
                  entriesController.searchQuery.value.trim().isNotEmpty;

              if (entriesController.isLoading.value) {
                return const Center(
                  child: CircularProgressIndicator(
                    color: AppColors.primaryMedium,
                  ),
                );
              }

              if (entriesController.entries.isEmpty) {
                return RefreshIndicator(
                  color: AppColors.primaryMedium,
                  onRefresh: () async {
                    entriesController.resetPagination();
                    final workspaceId = authService.activeWorkspaceId;
                    if (workspaceId.isNotEmpty) {
                      await syncService.syncNow(workspaceId);
                    }
                  },
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.only(top: 50),
                    children: [_buildEmptyState(canWrite: canWrite)],
                  ),
                );
              }

              final filtered = entriesController.filteredEntries;
              if (filtered.isEmpty && hasQuery) {
                return _buildNoSearchResults(
                  isDark: isDark,
                  onClear: () {
                    _searchController.clear();
                    entriesController.clearSearch();
                  },
                );
              }

              final visible = entriesController.visibleEntries;
              final hasMore = entriesController.hasMoreEntries;
              final totalCount = filtered.length;
              final remaining = entriesController.remainingEntriesCount;
              final showFooter =
                  hasMore || totalCount > EntriesController.pageSize;

              return RefreshIndicator(
                color: AppColors.primaryMedium,
                onRefresh: () async {
                  entriesController.resetPagination();
                  final workspaceId = authService.activeWorkspaceId;
                  if (workspaceId.isNotEmpty) {
                    await syncService.syncNow(workspaceId);
                  }
                },
                child: ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 2, 16, 100),
                  itemCount: visible.length + (showFooter ? 1 : 0),
                  itemBuilder: (context, index) {
                    if (index == visible.length) {
                      return _buildPaginationFooter(
                        isDark: isDark,
                        shownCount: visible.length,
                        totalCount: totalCount,
                        remainingCount: remaining,
                        hasMore: hasMore,
                        onLoadMore: entriesController.loadMoreEntries,
                      );
                    }

                    return _buildEntryTile(
                      context,
                      isDark,
                      visible[index],
                      index == 0 ? null : visible[index - 1],
                      canWrite: canWrite,
                    );
                  },
                ),
              );
            }),
          ),
        ],
      ),
    );
  }

  Widget _buildNoSearchResults({
    required bool isDark,
    required VoidCallback onClear,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.search_off_rounded,
              size: 56,
              color: isDark ? Colors.grey.shade600 : Colors.grey.shade400,
            ),
            const SizedBox(height: 12),
            Text(
              'لا توجد قيود مطابقة للبحث',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: isDark ? AppColors.darkTextPrimary : AppColors.mediumGray,
              ),
            ),
            const SizedBox(height: 10),
            TextButton.icon(
              onPressed: onClear,
              icon: const Icon(Icons.close_rounded, size: 18),
              label: const Text('مسح البحث'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPaginationFooter({
    required bool isDark,
    required int shownCount,
    required int totalCount,
    required int remainingCount,
    required bool hasMore,
    required VoidCallback onLoadMore,
  }) {
    final nextBatch = remainingCount < EntriesController.pageSize
        ? remainingCount
        : EntriesController.pageSize;

    return Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 16),
      child: Column(
        children: [
          Text(
            'عرض $shownCount من أصل $totalCount قيد',
            style: TextStyle(
              fontSize: 12,
              color:
                  isDark ? AppColors.darkTextSecondary : AppColors.mediumGray,
            ),
          ),
          if (hasMore) ...[
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              height: 46,
              child: OutlinedButton.icon(
                onPressed: onLoadMore,
                icon: const Icon(Icons.expand_more_rounded, size: 22),
                label: Text(
                  'عرض المزيد (+$nextBatch قيد • متبقي $remainingCount)',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13.5,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: isDark
                      ? AppColors.primaryLight
                      : AppColors.primaryMedium,
                  side: BorderSide(
                    color: isDark
                        ? AppColors.primaryLight.withOpacity(0.5)
                        : AppColors.primaryMedium.withOpacity(0.5),
                    width: 1.4,
                  ),
                  backgroundColor: isDark
                      ? AppColors.darkCard
                      : AppColors.primaryMedium.withOpacity(0.05),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(13),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildEmptyState({required bool canWrite}) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.start,
        children: [
          Container(
            width: 90,
            height: 90,
            decoration: BoxDecoration(
              color: AppColors.primaryDark.withOpacity(0.06),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.receipt_long_rounded,
              size: 44,
              color: AppColors.primaryDark.withOpacity(0.3),
            ),
          ),
          const SizedBox(height: 18),
          const Text(
            'لا توجد قيود بعد',
            style: TextStyle(
              fontSize: 17,
              color: AppColors.mediumGray,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            canWrite
                ? 'اضغط على (+) لإضافة قيد جديد'
                : 'اسحب للأسفل لتحديث البيانات من السحابة',
            style: const TextStyle(
              fontSize: 13,
              color: AppColors.textSubtitle,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEntryTile(
    BuildContext context,
    bool isDark,
    EntryModel entry,
    EntryModel? lastEntry, {
    required bool canWrite,
  }) {
    final currentItem = entry;
    bool showDateHeader = false;
    final entriesController = Get.find<EntriesController>();

    if (lastEntry == null) {
      showDateHeader = true;
    } else {
      final previousItem = lastEntry;
      if (currentItem.date.toString().split(' ').first !=
          previousItem.date.toString().split(' ').first) {
        showDateHeader = true;
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        if (showDateHeader)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
            child: Text(
              currentItem.date.toString().split(' ').first,
              textAlign: ui.TextAlign.left,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        CardEntryTile(
          entry: entry,
          showDelete: canWrite,
          onDelete:
              canWrite ? () => entriesController.confirmDelete(entry) : null,
          onTap: canWrite
              ? () => Get.to(() => AddEntryView(editEntry: entry))
              : () => _showReadOnlyDetails(context, isDark, entry),
        ),
      ],
    );
  }

  void _showReadOnlyDetails(
    BuildContext context,
    bool isDark,
    EntryModel entry,
  ) {
    final mainColor = entry.isCredit ? AppColors.success : AppColors.error;
    Get.dialog(
      Directionality(
        textDirection: ui.TextDirection.rtl,
        child: AlertDialog(
          backgroundColor: isDark ? AppColors.darkCard : Colors.white,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: Row(
            children: [
              Icon(
                entry.isCredit
                    ? Icons.arrow_upward_rounded
                    : Icons.arrow_downward_rounded,
                color: mainColor,
              ),
              const SizedBox(width: 8),
              Text(
                'تفاصيل القيد (قراءة فقط)',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: isDark
                      ? AppColors.darkTextPrimary
                      : AppColors.textPrimary,
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _detailRow(isDark, 'النوع', entry.isCredit ? 'دخل' : 'خرج'),
              if (entry.itemName.isNotEmpty)
                _detailRow(isDark, 'الصنف', entry.itemName),
              _detailRow(
                isDark,
                'الكمية',
                '${entry.quantity > 0 ? entry.quantity : 1}',
              ),
              _detailRow(isDark, 'المبلغ', amountFormatter.format(entry.amount)),
              if (entry.paymentType.isNotEmpty)
                _detailRow(isDark, 'نوع الدفع', entry.paymentType),
              _detailRow(
                isDark,
                'العميل',
                entry.customerName.isEmpty ? 'بدون اسم' : entry.customerName,
              ),
              _detailRow(isDark, 'التاريخ', dateFormatter.format(entry.date)),
              if (entry.note.isNotEmpty)
                _detailRow(isDark, 'الملاحظة', entry.note),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Get.back(),
              child: const Text('إغلاق'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _detailRow(bool isDark, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$label: ',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 13,
              color:
                  isDark ? AppColors.darkTextSecondary : AppColors.mediumGray,
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 13,
                color:
                    isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
