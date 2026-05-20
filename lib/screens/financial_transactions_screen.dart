import 'package:flutter/material.dart';
import '../core/app_colors.dart';
import '../database/local_database.dart';
import '../widgets/action_bar.dart';
import '../widgets/section_box.dart';

class FinancialTransactionsScreen extends StatefulWidget {
  const FinancialTransactionsScreen({super.key});

  @override
  State<FinancialTransactionsScreen> createState() => _FinancialTransactionsScreenState();
}

class _FinancialTransactionsScreenState extends State<FinancialTransactionsScreen> {
  String type = 'مدفوعة مالية';
  final amountController = TextEditingController();
  final categoryController = TextEditingController(text: 'عام');
  final executorController = TextEditingController(text: 'mobile');
  final notesController = TextEditingController();
  final searchController = TextEditingController();

  int? editingId;
  String? editingTable;

  bool get isEditing => editingId != null && editingTable != null;

  @override
  void dispose() {
    amountController.dispose();
    categoryController.dispose();
    executorController.dispose();
    notesController.dispose();
    searchController.dispose();
    super.dispose();
  }

  void _clearForm() {
    setState(() {
      editingId = null;
      editingTable = null;
      type = 'مدفوعة مالية';
      amountController.clear();
      categoryController.text = 'عام';
      executorController.text = 'mobile';
      notesController.clear();
    });
  }

  void _startEdit(Map<String, dynamic> row) {
    setState(() {
      editingId = (row['id'] as num).toInt();
      editingTable = '${row['table_name']}';
      type = '${row['kind']}';
      amountController.text = '${row['amount']}';
      categoryController.text = '${row['category']}';
      executorController.text = '${row['executor']}';
      notesController.text = '${row['notes']}';
    });
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم تحميل الحركة للتعديل')));
  }

  Future<void> _save() async {
    try {
      final amount = double.tryParse(amountController.text) ?? 0;
      if (isEditing) {
        await LocalDatabase.instance.updateFinancial(
          table: editingTable!,
          id: editingId!,
          amount: amount,
          category: categoryController.text,
          executor: executorController.text,
          notes: notesController.text,
        );
        _clearForm();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم تحديث الحركة المالية')));
      } else {
        if (type == 'مدفوعة مالية') {
          await LocalDatabase.instance.addFinancialPayment(amount: amount, category: categoryController.text, executor: executorController.text, notes: notesController.text);
        } else {
          await LocalDatabase.instance.addFinancialWithdrawal(amount: amount, category: categoryController.text, executor: executorController.text, notes: notesController.text);
        }
        _clearForm();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم الحفظ محليًا وسيتم تضمينه في المزامنة')));
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('خطأ: $e')));
    }
  }

  Future<void> _delete(Map<String, dynamic> row) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('تأكيد الحذف'),
          content: Text('هل تريد حذف حركة ${row['kind']} بمبلغ ${row['amount']}؟'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('إلغاء')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('حذف')),
          ],
        ),
      ),
    );
    if (ok != true) return;
    await LocalDatabase.instance.deleteFinancial(table: '${row['table_name']}', id: (row['id'] as num).toInt());
    if (editingId == (row['id'] as num).toInt()) _clearForm();
    if (!mounted) return;
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم حذف الحركة المالية')));
  }

  @override
  Widget build(BuildContext context) {
    final q = searchController.text.trim().toLowerCase();
    return SingleChildScrollView(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionBox(
            title: isEditing ? 'تعديل حركة مالية رقم $editingId' : 'مدفوعات وسحوبات مالية',
            child: Column(children: [
              if (isEditing)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  margin: const EdgeInsets.only(bottom: 10),
                  decoration: BoxDecoration(color: AppColors.bgCard, border: Border.all(color: AppColors.gold)),
                  child: const Text('أنت الآن في وضع التعديل. عدّل الحركة ثم اضغط تحديث.', textAlign: TextAlign.right),
                ),
              DropdownButtonFormField<String>(
                value: type,
                decoration: const InputDecoration(labelText: 'نوع العملية'),
                items: const [
                  DropdownMenuItem(value: 'مدفوعة مالية', child: Text('مدفوعة مالية / داخل')),
                  DropdownMenuItem(value: 'سحبة مالية', child: Text('سحبة مالية / خارج')),
                ],
                onChanged: isEditing ? null : (v) => setState(() => type = v ?? type),
              ),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(child: TextField(controller: amountController, keyboardType: TextInputType.number, textAlign: TextAlign.right, decoration: const InputDecoration(labelText: 'المبلغ'))),
                const SizedBox(width: 8),
                Expanded(child: TextField(controller: categoryController, textAlign: TextAlign.right, decoration: const InputDecoration(labelText: 'التصنيف'))),
              ]),
              const SizedBox(height: 10),
              TextField(controller: executorController, textAlign: TextAlign.right, decoration: const InputDecoration(labelText: 'المنفذ')),
              const SizedBox(height: 10),
              TextField(controller: notesController, textAlign: TextAlign.right, decoration: const InputDecoration(labelText: 'ملاحظات')),
              const SizedBox(height: 12),
              ActionBar(children: [
                FilledButton.icon(onPressed: _save, icon: Icon(isEditing ? Icons.save_as : Icons.save), label: Text(isEditing ? 'تحديث الحركة' : 'حفظ العملية')),
                OutlinedButton.icon(onPressed: _clearForm, icon: const Icon(Icons.clear), label: const Text('تفريغ الحقول')),
                OutlinedButton.icon(onPressed: () => setState(() {}), icon: const Icon(Icons.refresh), label: const Text('تحديث القائمة')),
              ]),
            ]),
          ),
          SectionBox(
            title: 'كشف الحركات المالية',
            child: Column(children: [
              TextField(controller: searchController, onChanged: (_) => setState(() {}), textAlign: TextAlign.right, decoration: const InputDecoration(labelText: 'بحث بالنوع أو التصنيف أو المنفذ')),
              const SizedBox(height: 12),
              FutureBuilder<List<Map<String, dynamic>>>(
                future: LocalDatabase.instance.financialRows(),
                builder: (context, snap) {
                  final rows = (snap.data ?? []).where((r) {
                    if (q.isEmpty) return true;
                    return '${r['kind']}'.toLowerCase().contains(q) || '${r['category']}'.toLowerCase().contains(q) || '${r['executor']}'.toLowerCase().contains(q) || '${r['notes']}'.toLowerCase().contains(q);
                  }).toList();
                  return SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: DataTable(
                      headingRowColor: WidgetStateProperty.all(AppColors.bgCard),
                      columns: const [
                        DataColumn(label: Text('تحكم')),
                        DataColumn(label: Text('الرقم')),
                        DataColumn(label: Text('النوع')),
                        DataColumn(label: Text('المبلغ')),
                        DataColumn(label: Text('التصنيف')),
                        DataColumn(label: Text('المنفذ')),
                        DataColumn(label: Text('التاريخ')),
                        DataColumn(label: Text('ملاحظات')),
                      ],
                      rows: [
                        for (final r in rows)
                          DataRow(cells: [
                            DataCell(Row(mainAxisSize: MainAxisSize.min, children: [
                              IconButton(tooltip: 'تعديل', onPressed: () => _startEdit(r), icon: const Icon(Icons.edit, color: AppColors.accent)),
                              IconButton(tooltip: 'حذف', onPressed: () => _delete(r), icon: const Icon(Icons.delete, color: AppColors.danger)),
                            ])),
                            DataCell(Text('${r['id']}')),
                            DataCell(Text('${r['kind']}')),
                            DataCell(Text('${r['amount']}')),
                            DataCell(Text('${r['category']}')),
                            DataCell(Text('${r['executor']}')),
                            DataCell(Text('${r['tx_date']}')),
                            DataCell(Text('${r['notes']}')),
                          ]),
                      ],
                    ),
                  );
                },
              ),
            ]),
          ),
        ],
      ),
    );
  }
}
