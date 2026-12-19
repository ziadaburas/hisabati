import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:hisabati/controllers/dialog_helper.dart';
import 'package:hisabati/core/exts.dart';
import 'package:hisabati/services/auth_service.dart';
import '../models/entry_model.dart';
import 'entries_controller.dart';

class AddEntryController extends GetxController {
  AddEntryController({this.editEntry, this.presetCustomerName});
  final String? presetCustomerName;
  final formKey = GlobalKey<FormState>();

  final itemNameController = TextEditingController();
  final quantityController = TextEditingController(text: '1');
  final amountController = TextEditingController();
  final paymentTypeController = TextEditingController();
  final noteController = TextEditingController();
  final customerController = TextEditingController();

  final RxBool isCredit = true.obs; // true = دخل, false = خرج
  final Rx<DateTime> selectedDate = DateTime.now().obs;
  final RxBool isSaving = false.obs;
  final RxBool showCustomerSuggestions = false.obs;
  final RxBool showNoteSuggestions = false.obs;

  EntryModel? editEntry;
  bool get isEditing => editEntry != null;
  bool get canWrite => Get.find<AuthService>().canWrite;

  final RxList<String> filteredCustomers = <String>[].obs;
  final RxList<String> filteredNotes = <String>[].obs;

  @override
  void onInit() {
    super.onInit();
    if (editEntry != null) {
      initForEdit(editEntry);
    } else if (presetCustomerName != null) {
      initForCustomer(presetCustomerName!);
    }
    Future.microtask(() {
      filteredCustomers.assignAll(customerSuggestions);
      filteredNotes.assignAll(noteSuggestions);
    });
  }

  void updateFilteredCustomers(String text) {
    if (text.isEmpty) {
      filteredCustomers.assignAll(customerSuggestions);
    } else {
      filteredCustomers.assignAll(
        customerSuggestions.where(
          (s) => s.toLowerCase().contains(text.toLowerCase()),
        ),
      );
    }
  }

  void updateFilteredNotes(String text) {
    if (text.isEmpty) {
      filteredNotes.assignAll(noteSuggestions);
    } else {
      filteredNotes.assignAll(
        noteSuggestions.where(
          (s) => s.toLowerCase().contains(text.toLowerCase()),
        ),
      );
    }
  }

  void initForEdit(EntryModel? entry) {
    editEntry = entry;
    if (entry != null) {
      itemNameController.text = entry.itemName;
      quantityController.text =
          (entry.quantity > 0 ? entry.quantity : 1).toString();
      amountController.text = entry.amount.formatAmount;
      paymentTypeController.text = entry.paymentType;
      isCredit.value = entry.isCredit;
      selectedDate.value = entry.date;
      noteController.text = entry.note;
      customerController.text = entry.customerName;
    }
  }

  void initForCustomer(String customerName) {
    customerController.text = customerName;
  }

  List<String> get customerSuggestions =>
      Get.find<EntriesController>().customerNames;

  List<String> get noteSuggestions =>
      Get.find<EntriesController>().notesSuggestions;

  List<String> get itemNameSuggestions =>
      Get.find<EntriesController>().itemNameSuggestions;

  List<String> get paymentTypeSuggestions =>
      Get.find<EntriesController>().paymentTypeSuggestions;

  Future<bool> saveEntry(EntryModel? e) async {
    final authService = Get.find<AuthService>();
    if (!authService.canWrite) {
      showMsgDialog(
        message: 'حسابك في وضع القراءة فقط، لا يمكنك إضافة أو تعديل القيود.',
        type: MsgType.warning,
      );
      return false;
    }

    if (!formKey.currentState!.validate()) return false;

    final parsedQuantity = int.tryParse(quantityController.text.trim()) ?? 1;
    final safeQuantity = parsedQuantity > 0 ? parsedQuantity : 1;

    isSaving.value = true;

    final entriesController = Get.find<EntriesController>();
    final workspaceId = authService.activeWorkspaceId;
    if (workspaceId.isEmpty) {
      isSaving.value = false;
      return false;
    }

    final parsedAmount = parseFormattedInt(amountController.text);
    if (parsedAmount == null || parsedAmount <= 0) {
      isSaving.value = false;
      return false;
    }

    var entry = EntryModel(
      id: isEditing ? editEntry!.id : '',
      amount: parsedAmount,
      isCredit: isCredit.value,
      date: selectedDate.value,
      note: noteController.text.trim(),
      customerName: customerController.text.trim(),
      itemName: itemNameController.text.trim(),
      quantity: safeQuantity,
      paymentType: paymentTypeController.text.trim(),
    );

    if (e != null) {
      entry = e.copyWith(
        id: isEditing ? editEntry!.id : '',
        amount: parsedAmount,
        isCredit: isCredit.value,
        date: selectedDate.value,
        note: noteController.text.trim(),
        customerName: customerController.text.trim(),
        itemName: itemNameController.text.trim(),
        quantity: safeQuantity,
        paymentType: paymentTypeController.text.trim(),
      );
    }

    bool success;
    if (isEditing) {
      success = await entriesController.updateEntry(workspaceId, entry);
    } else {
      success = await entriesController.addEntry(workspaceId, entry);
    }

    isSaving.value = false;
    return success;
  }

  String getRelativeDate(DateTime date) {
    final now = DateTime.now();
    final diff = now.difference(date).inDays;
    if (diff == 0) return 'اليوم';
    if (diff == 1) return 'أمس';
    if (diff == -1) return 'غداً';
    return '';
  }

  @override
  void onClose() {
    itemNameController.dispose();
    quantityController.dispose();
    amountController.dispose();
    paymentTypeController.dispose();
    noteController.dispose();
    customerController.dispose();
    super.onClose();
  }
}
