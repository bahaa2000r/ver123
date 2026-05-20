import 'package:flutter/material.dart';
import '../core/app_colors.dart';
import '../database/local_database.dart';
import '../models/bank_operation_model.dart';
import '../widgets/section_box.dart';
import '../widgets/action_bar.dart';

class BankAccountsAuditScreen extends StatefulWidget {
  const BankAccountsAuditScreen({super.key});

  @override
  State<BankAccountsAuditScreen> createState() => _BankAccountsAuditScreenState();
}

class _BankAccountsAuditScreenState extends State<BankAccountsAuditScreen> {
  final nameController = TextEditingController();
  final accountController = TextEditingController(text: 'بنك فلسطين');
  final typeController = TextEditingController(text: 'بيع يومي');
  final originalController = TextEditingController(text: '0');
  final transferredController = TextEditingController(text: '0');
  final notesController = TextEditingController();
  final searchController = TextEditingController();

  int? editingOperationId;

  bool get isEditing => editingOperationId != null;

  @override
  void dispose() {
    nameController.dispose();
    accountController.dispose();
    typeController.dispose();
    originalController.dispose();
    transferredController.dispose();
    notesController.dispose();
    searchController.dispose();
    super.dispose();
  }

  void _clearForm() {
    setState(() {
      editingOperationId = null;
      nameController.clear();
      accountController.text = 'بنك فلسطين';
      typeController.text = 'بيع يومي';
      originalController.text = '0';
      transferredController.text = '0';
      notesController.clear();
    });
  }

  void _startEdit(BankOperationModel op) {
    setState(() {
      editingOperationId = op.id;
      nameController.text = op.name;
      accountController.text = op.account;
      typeController.text = op.type;
      originalController.text = '${op.originalAmount}';
      transferredController.text = '${op.transferredAmount}';
      notesController.text = op.notes;
    });
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تم تحميل العملية للتعديل: ${op.name}')));
  }

  Future<void> _save() async {
    if (nameController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('الاسم مطلوب')));
      return;
    }
    if (isEditing) {
      await LocalDatabase.instance.updateBankOperation(
        id: editingOperationId!,
        name: nameController.text.trim(),
        account: accountController.text.trim(),
        type: typeController.text.trim(),
        original: double.tryParse(originalController.text) ?? 0,
        transferred: double.tryParse(transferredController.text) ?? 0,
        notes: notesController.text.trim(),
      );
      _clearForm();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم تحديث العملية البنكية')));
    } else {
      await LocalDatabase.instance.addBankOperation(
        name: nameController.text.trim(),
        account: accountController.text.trim(),
        type: typeController.text.trim(),
        original: double.tryParse(originalController.text) ?? 0,
        transferred: double.tryParse(transferredController.text) ?? 0,
        notes: notesController.text.trim(),
      );
      _clearForm();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم إضافة العملية البنكية')));
    }
  }

  Future<void> _delete(BankOperationModel op) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('تأكيد الحذف'),
          content: Text('هل تريد حذف عملية ${op.name}؟'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('إلغاء')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('حذف')),
          ],
        ),
      ),
    );
    if (ok != true) return;
    await LocalDatabase.instance.deleteBankOperation(op.id);
    if (editingOperationId == op.id) _clearForm();
    if (!mounted) return;
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم حذف العملية')));
  }

  @override
  Widget build(BuildContext context) {
    final q = searchController.text.trim().toLowerCase();
    final ops = LocalDatabase.instance.bankOperations.where((o) {
      if (q.isEmpty) return true;
      return o.name.toLowerCase().contains(q) || o.account.toLowerCase().contains(q) || o.type.toLowerCase().contains(q) || o.notes.toLowerCase().contains(q);
    }).toList();
    final totalOriginal = ops.fold<double>(0, (s, o) => s + o.originalAmount);
    final totalTransferred = ops.fold<double>(0, (s, o) => s + o.transferredAmount);
    final totalRemaining = ops.fold<double>(0, (s, o) => s + o.remaining);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionBox(
            title: isEditing ? 'تعديل عملية جرد بنكي رقم $editingOperationId' : 'إضافة عملية جرد بنكي',
            child: Column(
              children: [
                if (isEditing)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    margin: const EdgeInsets.only(bottom: 10),
                    decoration: BoxDecoration(color: AppColors.bgCard, border: Border.all(color: AppColors.gold)),
                    child: const Text('أنت الآن في وضع التعديل. عدّل العملية ثم اضغط تحديث.', textAlign: TextAlign.right),
                  ),
                TextField(controller: nameController, textAlign: TextAlign.right, decoration: const InputDecoration(labelText: 'الاسم')),
                const SizedBox(height: 10),
                Row(children: [
                  Expanded(child: TextField(controller: accountController, textAlign: TextAlign.right, decoration: const InputDecoration(labelText: 'الحساب / البنك'))),
                  const SizedBox(width: 8),
                  Expanded(child: TextField(controller: typeController, textAlign: TextAlign.right, decoration: const InputDecoration(labelText: 'نوع العملية'))),
                ]),
                const SizedBox(height: 10),
                Row(children: [
                  Expanded(child: TextField(controller: originalController, keyboardType: TextInputType.number, textAlign: TextAlign.right, decoration: const InputDecoration(labelText: 'الأصل'))),
                  const SizedBox(width: 8),
                  Expanded(child: TextField(controller: transferredController, keyboardType: TextInputType.number, textAlign: TextAlign.right, decoration: const InputDecoration(labelText: 'المحول'))),
                ]),
                const SizedBox(height: 10),
                TextField(controller: notesController, textAlign: TextAlign.right, decoration: const InputDecoration(labelText: 'ملاحظات')),
                const SizedBox(height: 12),
                ActionBar(children: [
                  FilledButton.icon(onPressed: _save, icon: Icon(isEditing ? Icons.save_as : Icons.add), label: Text(isEditing ? 'تحديث العملية' : 'إضافة وحفظ')),
                  OutlinedButton.icon(onPressed: _clearForm, icon: const Icon(Icons.clear), label: const Text('تفريغ الحقول')),
                  OutlinedButton.icon(onPressed: () => setState(() {}), icon: const Icon(Icons.refresh), label: const Text('تحديث القائمة')),
                ]),
              ],
            ),
          ),
          SectionBox(
            title: 'التحكم بجرد الحسابات البنكية',
            child: Column(
              children: [
                ActionBar(children: [
                  OutlinedButton.icon(onPressed: () => setState(() {}), icon: const Icon(Icons.table_view), label: const Text('فتح جدول جميع العمليات')),
                  OutlinedButton.icon(onPressed: () {}, icon: const Icon(Icons.today), label: const Text('اليوم')),
                  OutlinedButton.icon(onPressed: () {}, icon: const Icon(Icons.view_week), label: const Text('الأسبوع')),
                  OutlinedButton.icon(onPressed: () {}, icon: const Icon(Icons.calendar_month), label: const Text('الشهر')),
                  OutlinedButton.icon(onPressed: () {}, icon: const Icon(Icons.file_download), label: const Text('تصدير Excel')),
                ]),
                const SizedBox(height: 12),
                TextField(controller: searchController, onChanged: (_) => setState(() {}), textAlign: TextAlign.right, decoration: const InputDecoration(labelText: 'بحث بالاسم أو البنك أو نوع العملية')),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: AppColors.bgCard, border: Border.all(color: AppColors.accent)),
                  child: Text(
                    'الأصل: $totalOriginal | المحول: $totalTransferred | المتبقي: $totalRemaining',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          ),
          SectionBox(
            title: 'جدول العمليات',
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                headingRowColor: WidgetStateProperty.all(AppColors.bgCard),
                columns: const [
                  DataColumn(label: Text('تحكم')),
                  DataColumn(label: Text('الرقم')),
                  DataColumn(label: Text('الاسم')),
                  DataColumn(label: Text('الحساب')),
                  DataColumn(label: Text('النوع')),
                  DataColumn(label: Text('الأصل')),
                  DataColumn(label: Text('المحول')),
                  DataColumn(label: Text('المتبقي')),
                  DataColumn(label: Text('الحالة')),
                  DataColumn(label: Text('ملاحظات')),
                ],
                rows: [
                  for (final o in ops)
                    DataRow(cells: [
                      DataCell(Row(mainAxisSize: MainAxisSize.min, children: [
                        IconButton(tooltip: 'تعديل', onPressed: () => _startEdit(o), icon: const Icon(Icons.edit, color: AppColors.accent)),
                        IconButton(tooltip: 'حذف', onPressed: () => _delete(o), icon: const Icon(Icons.delete, color: AppColors.danger)),
                      ])),
                      DataCell(Text('${o.id}')),
                      DataCell(Text(o.name)),
                      DataCell(Text(o.account)),
                      DataCell(Text(o.type)),
                      DataCell(Text('${o.originalAmount}')),
                      DataCell(Text('${o.transferredAmount}')),
                      DataCell(Text('${o.remaining}')),
                      DataCell(Text(o.status)),
                      DataCell(Text(o.notes)),
                    ]),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
