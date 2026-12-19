import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:printing/printing.dart';
import '../controllers/dialog_helper.dart';
import '../controllers/entries_controller.dart';
import '../models/entry_model.dart';
import '../services/auth_service.dart';
import '../services/pdf_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_bar.dart';
import '../widgets/balance_header.dart';
import '../widgets/card_entry.dart';
import 'add_entry_view.dart';

class CustomerEntriesView extends StatefulWidget {
  final String customerName;

  const CustomerEntriesView({super.key, required this.customerName});

  @override
  State<CustomerEntriesView> createState() => _CustomerEntriesViewState();
}

class _CustomerEntriesViewState extends State<CustomerEntriesView> {
  static const int _pageSize = 25;
  int _visibleCount = _pageSize;

  @override
  Widget build(BuildContext context) {
    final entriesController = Get.find<EntriesController>();
    final authService = Get.find<AuthService>();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final customerName = widget.customerName;

    return Directionality(
      textDirection: ui.TextDirection.rtl,
      child: Obx(() {
        final canWrite = authService.canWrite;
        final entries = entriesController.getCustomerEntries(customerName);

        double totalCredit = 0;
        double totalDebit = 0;
        for (final entry in entries) {
          if (entry.isCredit) {
            totalCredit += entry.amount;
          } else {
            totalDebit += entry.amount;
          }
        }

        final shownCount =
            _visibleCount < entries.length ? _visibleCount : entries.length;
        final visibleEntries = entries.sublist(0, shownCount);
        final hasMore = entries.length > shownCount;
        final remaining = entries.length - shownCount;
        final showFooter = hasMore || entries.length > _pageSize;

        return Scaffold(
          backgroundColor:
              isDark ? AppColors.darkBackground : AppColors.background,
          body: Column(
            children: [
              CustomAppBar(
                onDrawerPressed: () => Get.back(),
                drawerIcon: Icons.arrow_forward_ios_rounded,
                drawerTooltip: 'رجوع',
                profileWidget: Container(
                  color: Colors.white.withOpacity(0.2),
                  alignment: Alignment.center,
                  child: Text(
                    customerName.isNotEmpty
                        ? customerName[0].toUpperCase()
                        : '?',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                ),
                welcomeText: customerName,
                emailText: canWrite ? null : 'وضع القراءة فقط',
                actionIcon: Icons.share_rounded,
                actionTooltip: 'مشاركة تقرير PDF',
                onActionPressed: () => _shareCustomerPdf(entries, customerName),
                isActionLoading: false,
                balanceHeader: BalanceHeader(
                  totalCredit: totalCredit,
                  totalDebit: totalDebit,
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'القيود (${entries.length})',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: isDark
                            ? AppColors.darkTextPrimary
                            : const Color(0xFF37474F),
                      ),
                    ),
                    if (entries.length > _pageSize)
                      Text(
                        'معروض $shownCount من ${entries.length}',
                        style: TextStyle(
                          fontSize: 12,
                          color: isDark
                              ? AppColors.darkTextSecondary
                              : AppColors.mediumGray,
                        ),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: entries.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.receipt_long_rounded,
                              size: 64,
                              color: isDark
                                  ? Colors.grey.shade700
                                  : Colors.grey.shade300,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'لا توجد قيود لهذا العميل',
                              style: TextStyle(
                                fontSize: 16,
                                color: isDark
                                    ? AppColors.darkTextSecondary
                                    : Colors.grey.shade500,
                              ),
                            ),
                          ],
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 90),
                        itemCount:
                            visibleEntries.length + (showFooter ? 1 : 0),
                        itemBuilder: (context, index) {
                          if (index == visibleEntries.length) {
                            final nextBatch =
                                remaining < _pageSize ? remaining : _pageSize;
                            return Padding(
                              padding:
                                  const EdgeInsets.only(top: 12, bottom: 16),
                              child: Column(
                                children: [
                                  Text(
                                    'عرض $shownCount من أصل ${entries.length} قيد',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: isDark
                                          ? AppColors.darkTextSecondary
                                          : AppColors.mediumGray,
                                    ),
                                  ),
                                  if (hasMore) ...[
                                    const SizedBox(height: 10),
                                    SizedBox(
                                      width: double.infinity,
                                      height: 46,
                                      child: OutlinedButton.icon(
                                        onPressed: () {
                                          setState(() {
                                            _visibleCount += _pageSize;
                                          });
                                        },
                                        icon: const Icon(
                                          Icons.expand_more_rounded,
                                          size: 22,
                                        ),
                                        label: Text(
                                          'عرض المزيد (+$nextBatch قيد • متبقي $remaining)',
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
                                                ? AppColors.primaryLight
                                                    .withOpacity(0.5)
                                                : AppColors.primaryMedium
                                                    .withOpacity(0.5),
                                            width: 1.4,
                                          ),
                                          backgroundColor: isDark
                                              ? AppColors.darkCard
                                              : AppColors.primaryMedium
                                                  .withOpacity(0.05),
                                          shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(13),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            );
                          }

                          return _buildEntryTile(
                            visibleEntries[index],
                            index == 0 ? null : visibleEntries[index - 1],
                            canWrite: canWrite,
                          );
                        },
                      ),
              ),
            ],
          ),
          floatingActionButton: canWrite
              ? FloatingActionButton(
                  onPressed: () => Get.to(
                    () => AddEntryView(presetCustomerName: customerName),
                  ),
                  backgroundColor: AppColors.primaryMedium,
                  foregroundColor: Colors.white,
                  child: const Icon(Icons.add_rounded),
                )
              : null,
        );
      }),
    );
  }

  Future<void> _shareCustomerPdf(
    List<EntryModel> entries,
    String customerName,
  ) async {
    if (entries.isEmpty) {
      showMsgDialog(message: 'لا توجد قيود لمشاركتها', type: MsgType.warning);
      return;
    }

    try {
      final pdfBytes = await PdfService.generateReport(
        entries: entries,
        reportTitle: 'تقرير العميل: $customerName',
        customerName: customerName,
      );

      await Printing.sharePdf(
        bytes: pdfBytes,
        filename: 'حساباتي_${customerName}_${DateTime.now()}.pdf',
      );
    } catch (e) {
      showMsgDialog(message: 'فشل إنشاء التقرير: $e', type: MsgType.error);
    }
  }

  Widget _buildEntryTile(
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
              : null,
        ),
      ],
    );
  }
}
