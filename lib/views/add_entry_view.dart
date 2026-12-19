import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import '../controllers/dialog_helper.dart';
import '../core/exts.dart';
import '../services/auth_service.dart';
import '../theme/app_theme.dart';
import '../controllers/add_entry_controller.dart';
import '../models/entry_model.dart';
import '../widgets/custom_inpus.dart';

// ignore: must_be_immutable
class AddEntryView extends StatelessWidget {
  final EntryModel? editEntry;
  final String? presetCustomerName;

  AddEntryView({super.key, this.editEntry, this.presetCustomerName});
  var isDark = false;

  @override
  Widget build(BuildContext context) {
    isDark = Theme.of(context).brightness == Brightness.dark;
    final authService = Get.find<AuthService>();

    if (!authService.canWrite) {
      return Directionality(
        textDirection: ui.TextDirection.rtl,
        child: Scaffold(
          backgroundColor:
              isDark ? AppColors.darkBackground : AppColors.background,
          appBar: AppBar(
            backgroundColor: AppColors.primaryMedium,
            foregroundColor: Colors.white,
            title: const Text('صلاحية محدودة'),
          ),
          body: const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.lock_outline_rounded,
                      size: 64, color: Colors.orange),
                  SizedBox(height: 16),
                  Text(
                    'وضع القراءة فقط',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  SizedBox(height: 8),
                  Text(
                    'لا تملك صلاحية إضافة أو تعديل القيود في هذا الحساب.',
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final controller = Get.put(
      AddEntryController(
        editEntry: editEntry,
        presetCustomerName: presetCustomerName,
      ),
    );

    return Directionality(
      textDirection: ui.TextDirection.rtl,
      child: Scaffold(
        backgroundColor:
            isDark ? AppColors.darkBackground : AppColors.background,
        appBar: AppBar(
          backgroundColor: AppColors.primaryMedium,
          foregroundColor: Colors.white,
          elevation: 0,
          title: Text(
            controller.isEditing ? 'تعديل القيد' : 'إضافة قيد جديد',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        ),
        body: SingleChildScrollView(
          child: Column(
            children: [
              // ===== دخل / خرج Toggle =====
              Container(
                width: double.infinity,
                color: AppColors.primaryMedium,
                padding: const EdgeInsets.only(bottom: 24, left: 16, right: 16),
                child: Obx(() => Container(
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      padding: const EdgeInsets.all(4),
                      child: Row(
                        children: [
                          Expanded(
                            child: GestureDetector(
                              onTap: () => controller.isCredit.value = true,
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 250),
                                padding:
                                    const EdgeInsets.symmetric(vertical: 14),
                                decoration: BoxDecoration(
                                  color: controller.isCredit.value
                                      ? AppColors.success
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      Icons.arrow_upward_rounded,
                                      color: controller.isCredit.value
                                          ? Colors.white
                                          : Colors.white60,
                                      size: 20,
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      'دخل',
                                      style: TextStyle(
                                        color: controller.isCredit.value
                                            ? Colors.white
                                            : Colors.white60,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 15,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          Expanded(
                            child: GestureDetector(
                              onTap: () => controller.isCredit.value = false,
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 250),
                                padding:
                                    const EdgeInsets.symmetric(vertical: 14),
                                decoration: BoxDecoration(
                                  color: !controller.isCredit.value
                                      ? AppColors.error
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      Icons.arrow_downward_rounded,
                                      color: !controller.isCredit.value
                                          ? Colors.white
                                          : Colors.white60,
                                      size: 20,
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      'خرج',
                                      style: TextStyle(
                                        color: !controller.isCredit.value
                                            ? Colors.white
                                            : Colors.white60,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 15,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    )),
              ),

              Padding(
                padding: const EdgeInsets.all(16),
                child: Form(
                  key: controller.formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // ===== الصنف + الكمية في نفس السطر =====
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            flex: 3,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _buildLabel('الصنف'),
                                const SizedBox(height: 8),
                                CustomSuggestionField(
                                  controller: controller.itemNameController,
                                  hintText: 'أدخل الصنف',
                                  prefixIcon: Icons.category_rounded,
                                  suggestions: controller.itemNameSuggestions,
                                  isDark: isDark,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            flex: 2,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _buildLabel('الكمية'),
                                const SizedBox(height: 8),
                                TextFormField(
                                  controller: controller.quantityController,
                                  keyboardType: TextInputType.number,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                  ),
                                  inputFormatters: [
                                    FilteringTextInputFormatter.digitsOnly,
                                  ],
                                  decoration: InputDecoration(
                                    hintText: '1',
                                    hintStyle:
                                        TextStyle(color: Colors.grey.shade400),
                                    contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 14,
                                    ),
                                    prefixIcon: const Icon(
                                      Icons.numbers_rounded,
                                      color: AppColors.primaryLight,
                                      size: 20,
                                    ),
                                    filled: true,
                                    fillColor: isDark
                                        ? AppColors.darkCard
                                        : Colors.white,
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12),
                                      borderSide: BorderSide.none,
                                    ),
                                    enabledBorder: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12),
                                      borderSide: BorderSide(
                                        color: isDark
                                            ? AppColors.darkDivider
                                            : Colors.grey.shade200,
                                      ),
                                    ),
                                    focusedBorder: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12),
                                      borderSide: const BorderSide(
                                        color: Color(0xFF1565C0),
                                        width: 2,
                                      ),
                                    ),
                                  ),
                                  validator: (value) {
                                    if (value == null || value.trim().isEmpty) {
                                      return 'أدخل الكمية';
                                    }
                                    final qty = int.tryParse(value.trim());
                                    if (qty == null || qty <= 0) {
                                      return 'كمية غير صحيحة';
                                    }
                                    return null;
                                  },
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 18),

                      // ===== المبلغ + نوع الدفع في نفس السطر =====
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            flex: 2,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _buildLabel('المبلغ *'),
                                const SizedBox(height: 8),
                                Obx(() => TextFormField(
                                      controller: controller.amountController,
                                      keyboardType: TextInputType.number,
                                      style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                      ),
                                      textDirection: ui.TextDirection.ltr,
                                      textAlign: ui.TextAlign.left,
                                      inputFormatters: [
                                        ThousandsSeparatorInputFormatter(),
                                      ],
                                      decoration: InputDecoration(
                                        hintText: 'المبلغ',
                                        hintStyle: TextStyle(
                                          color: Colors.grey.shade400,
                                        ),
                                        contentPadding:
                                            const EdgeInsets.symmetric(
                                          horizontal: 14,
                                          vertical: 14,
                                        ),
                                        suffixIconConstraints:
                                            const BoxConstraints(
                                          minWidth: 36,
                                          minHeight: 48,
                                        ),
                                        suffixIcon: Container(
                                          width: 36,
                                          alignment: Alignment.center,
                                          child: Text(
                                            '\$',
                                            style: TextStyle(
                                              fontSize: 17,
                                              fontWeight: FontWeight.bold,
                                              color: controller.isCredit.value
                                                  ? AppColors.success
                                                  : AppColors.error,
                                            ),
                                          ),
                                        ),
                                        filled: true,
                                        fillColor: isDark
                                            ? AppColors.darkCard
                                            : Colors.white,
                                        border: OutlineInputBorder(
                                          borderRadius:
                                              BorderRadius.circular(12),
                                          borderSide: BorderSide.none,
                                        ),
                                        enabledBorder: OutlineInputBorder(
                                          borderRadius:
                                              BorderRadius.circular(12),
                                          borderSide: BorderSide(
                                            color: isDark
                                                ? AppColors.darkDivider
                                                : Colors.grey.shade200,
                                          ),
                                        ),
                                        focusedBorder: OutlineInputBorder(
                                          borderRadius:
                                              BorderRadius.circular(12),
                                          borderSide: const BorderSide(
                                            color: Color(0xFF1565C0),
                                            width: 2,
                                          ),
                                        ),
                                      ),
                                      validator: (value) {
                                        if (value == null || value.isEmpty) {
                                          return 'أدخل المبلغ';
                                        }
                                        final amount = parseFormattedInt(value);
                                        if (amount == null || amount <= 0) {
                                          return 'مبلغ غير صحيح';
                                        }
                                        return null;
                                      },
                                    )),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            flex: 2,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _buildLabel('نوع الدفع'),
                                const SizedBox(height: 8),
                                CustomSuggestionField(
                                  controller: controller.paymentTypeController,
                                  hintText: 'نقدي، تحويل...',
                                  prefixIcon: Icons.payment_rounded,
                                  suggestions:
                                      controller.paymentTypeSuggestions,
                                  isDark: isDark,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 18),

                      // ===== اسم العميل =====
                      _buildLabel('اسم العميل'),
                      const SizedBox(height: 8),
                      CustomSuggestionField(
                        controller: controller.customerController,
                        hintText: 'أدخل اسم العميل',
                        prefixIcon: Icons.person_rounded,
                        suggestions: controller.customerSuggestions,
                        isDark: isDark,
                      ),

                      const SizedBox(height: 18),

                      // ===== التاريخ والوقت =====
                      _buildLabel('التاريخ والوقت *'),
                      const SizedBox(height: 8),
                      Obx(() => CustomDateTimePicker(
                            selectedDate: controller.selectedDate.value,
                            isDark: isDark,
                            includeTime: true,
                            onChanged: (newDate) {
                              controller.selectedDate.value = newDate;
                            },
                          )),

                      const SizedBox(height: 18),

                      // ===== الملاحظة =====
                      _buildLabel('الملاحظة'),
                      const SizedBox(height: 8),
                      CustomSuggestionField(
                        controller: controller.noteController,
                        hintText: 'أدخل ملاحظة',
                        prefixIcon: Icons.note_rounded,
                        suggestions: controller.noteSuggestions,
                        isDark: isDark,
                        maxLines: 2,
                      ),
                      const SizedBox(height: 30),

                      // ===== زر الحفظ =====
                      SizedBox(
                        width: double.infinity,
                        height: 54,
                        child: Obx(() => ElevatedButton(
                              onPressed: controller.isSaving.value
                                  ? null
                                  : () async {
                                      final success =
                                          await controller.saveEntry(editEntry);
                                      if (success) {
                                        Get.back();
                                        showMsgDialog(
                                          message: controller.isEditing
                                              ? 'تم تحديث القيد'
                                              : 'تم إضافة القيد',
                                          type: MsgType.success,
                                        );
                                      }
                                    },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: controller.isCredit.value
                                    ? AppColors.success
                                    : AppColors.error,
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                elevation: 2,
                              ),
                              child: controller.isSaving.value
                                  ? const SizedBox(
                                      width: 24,
                                      height: 24,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.5,
                                        valueColor:
                                            AlwaysStoppedAnimation<Color>(
                                                Colors.white),
                                      ),
                                    )
                                  : Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          controller.isEditing
                                              ? Icons.save_rounded
                                              : Icons.add_rounded,
                                          size: 22,
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          controller.isEditing
                                              ? 'حفظ التعديلات'
                                              : 'إضافة القيد',
                                          style: const TextStyle(
                                            fontSize: 17,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ],
                                    ),
                            )),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLabel(String label) {
    return Text(
      label,
      style: const TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w600,
      ),
    );
  }
}
