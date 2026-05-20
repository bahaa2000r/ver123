import 'package:flutter/material.dart';
import '../core/app_colors.dart';
import '../database/local_database.dart';
import '../models/person_model.dart';
import '../widgets/action_bar.dart';
import '../widgets/section_box.dart';

class DebtsScreen extends StatefulWidget {
  const DebtsScreen({super.key});

  @override
  State<DebtsScreen> createState() => _DebtsScreenState();
}

class _DebtsScreenState extends State<DebtsScreen> {
  int? selectedCustomerId;
  final amountController = TextEditingController();
  final methodController = TextEditingController(text: 'نقدي');
  final notesController = TextEditingController();
  final searchController = TextEditingController();
  bool loading = false;
  int? editingTxId;
  String editingTxType = 'دين';

  List<PersonModel> get customers => LocalDatabase.instance.customers;
  bool get isEditing => editingTxId != null;

  @override
  void dispose() {
    amountController.dispose();
    methodController.dispose();
    notesController.dispose();
    searchController.dispose();
    super.dispose();
  }

  void _clearForm() {
    setState(() {
      editingTxId = null;
      editingTxType = 'دين';
      amountController.clear();
      methodController.text = 'نقدي';
      notesController.clear();
    });
  }

  Future<void> _addDebt() async => _run(() => LocalDatabase.instance.addCustomerDebt(
        customerId: selectedCustomerId!,
        amount: double.tryParse(amountController.text) ?? 0,
        notes: notesController.text.trim(),
      ), 'تم إضافة الدين');

  Future<void> _payDebt() async => _run(() => LocalDatabase.instance.payCustomerDebt(
        customerId: selectedCustomerId!,
        amount: double.tryParse(amountController.text) ?? 0,
        paymentMethod: methodController.text.trim(),
        notes: notesController.text.trim(),
      ), 'تم تسجيل التسديد');

  Future<void> _updateManualTx() async => _run(() => LocalDatabase.instance.updateCustomerDebtTransaction(
        id: editingTxId!,
        customerId: selectedCustomerId!,
        txType: editingTxType,
        amount: double.tryParse(amountController.text) ?? 0,
        paymentMethod: methodController.text.trim(),
        notes: notesController.text.trim(),
      ), 'تم تحديث حركة الدين');

  Future<void> _run(Future<dynamic> Function() action, String msg) async {
    if (selectedCustomerId == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('اختر العميل أولًا')));
      return;
    }
    setState(() => loading = true);
    try {
      await action();
      _clearForm();
      if (!mounted) return;
      setState(() => loading = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$msg وستظهر في المزامنة')));
    } catch (e) {
      if (!mounted) return;
      setState(() => loading = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('خطأ: $e')));
    }
  }

  void _startEditManualTx(Map<String, dynamic> row) {
    setState(() {
      editingTxId = (row['id'] as num).toInt();
      selectedCustomerId = (row['customer_id'] as num).toInt();
      editingTxType = '${row['tx_type']}';
      amountController.text = '${row['amount']}';
      methodController.text = '${row['payment_method'] ?? ''}'.isEmpty ? 'نقدي' : '${row['payment_method']}';
      notesController.text = '${row['notes'] ?? ''}';
    });
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم تحميل حركة الدين للتعديل')));
  }

  Future<void> _deleteManualTx(Map<String, dynamic> row) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('تأكيد الحذف'),
          content: Text('هل تريد حذف حركة ${row['tx_type']} بمبلغ ${row['amount']}؟'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('إلغاء')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('حذف')),
          ],
        ),
      ),
    );
    if (ok != true) return;
    await LocalDatabase.instance.deleteCustomerDebtTransaction((row['id'] as num).toInt());
    if (editingTxId == (row['id'] as num).toInt()) _clearForm();
    if (!mounted) return;
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم حذف حركة الدين')));
  }

  Future<void> _payInvoice(Map<String, dynamic> row) async {
    final controller = TextEditingController(text: '${row['remaining'] ?? 0}');
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('تسديد دين فاتورة'),
          content: TextField(controller: controller, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'مبلغ التسديد')),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('إلغاء')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('تسديد')),
          ],
        ),
      ),
    );
    if (ok != true) return;
    try {
      await LocalDatabase.instance.payInvoiceDebt(
        isSales: '${row['kind']}'.contains('عميل'),
        invoiceId: (row['ref_id'] as num).toInt(),
        amount: double.tryParse(controller.text) ?? 0,
        notes: 'تسديد من شاشة الذمم في الهاتف',
      );
      if (!mounted) return;
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم التسديد وسيظهر في المزامنة')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('خطأ: $e')));
    }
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
            title: isEditing ? 'تعديل حركة دين رقم $editingTxId' : 'إضافة دين / تسديد دين عميل',
            child: Column(
              children: [
                if (isEditing)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    margin: const EdgeInsets.only(bottom: 10),
                    decoration: BoxDecoration(color: AppColors.bgCard, border: Border.all(color: AppColors.gold)),
                    child: const Text('أنت الآن في وضع التعديل. عدّل حركة الدين ثم اضغط تحديث.', textAlign: TextAlign.right),
                  ),
                DropdownButtonFormField<int>(
                  value: selectedCustomerId,
                  decoration: const InputDecoration(labelText: 'العميل'),
                  items: [for (final c in customers) DropdownMenuItem(value: c.id, child: Text(c.name))],
                  onChanged: (v) => setState(() => selectedCustomerId = v),
                ),
                if (isEditing) ...[
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    value: editingTxType,
                    decoration: const InputDecoration(labelText: 'نوع الحركة'),
                    items: const [
                      DropdownMenuItem(value: 'دين', child: Text('دين')),
                      DropdownMenuItem(value: 'تسديد', child: Text('تسديد')),
                    ],
                    onChanged: (v) => setState(() => editingTxType = v ?? editingTxType),
                  ),
                ],
                const SizedBox(height: 10),
                Row(children: [
                  Expanded(child: TextField(controller: amountController, keyboardType: TextInputType.number, textAlign: TextAlign.right, decoration: const InputDecoration(labelText: 'المبلغ'))),
                  const SizedBox(width: 8),
                  Expanded(child: TextField(controller: methodController, textAlign: TextAlign.right, decoration: const InputDecoration(labelText: 'طريقة الدفع'))),
                ]),
                const SizedBox(height: 10),
                TextField(controller: notesController, textAlign: TextAlign.right, decoration: const InputDecoration(labelText: 'ملاحظات')),
                const SizedBox(height: 12),
                ActionBar(children: [
                  if (!isEditing) FilledButton.icon(onPressed: loading ? null : _addDebt, icon: const Icon(Icons.add), label: const Text('إضافة دين')),
                  if (!isEditing) OutlinedButton.icon(onPressed: loading ? null : _payDebt, icon: const Icon(Icons.payments), label: const Text('تسديد دين')),
                  if (isEditing) FilledButton.icon(onPressed: loading ? null : _updateManualTx, icon: const Icon(Icons.save_as), label: const Text('تحديث الحركة')),
                  OutlinedButton.icon(onPressed: _clearForm, icon: const Icon(Icons.clear), label: const Text('تفريغ الحقول')),
                  OutlinedButton.icon(onPressed: () => setState(() {}), icon: const Icon(Icons.refresh), label: const Text('تحديث القائمة')),
                ]),
              ],
            ),
          ),
          SectionBox(
            title: 'كشف الدين',
            child: FutureBuilder<List<Map<String, dynamic>>>(
              future: LocalDatabase.instance.debtRows(),
              builder: (context, snap) {
                final rows = snap.data ?? [];
                if (snap.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: DataTable(
                    headingRowColor: WidgetStateProperty.all(AppColors.bgCard),
                    columns: const [
                      DataColumn(label: Text('النوع')),
                      DataColumn(label: Text('الجهة')),
                      DataColumn(label: Text('المرجع')),
                      DataColumn(label: Text('التاريخ')),
                      DataColumn(label: Text('الأصل')),
                      DataColumn(label: Text('المدفوع')),
                      DataColumn(label: Text('المتبقي')),
                      DataColumn(label: Text('تسديد')),
                    ],
                    rows: [
                      for (final r in rows)
                        DataRow(cells: [
                          DataCell(Text('${r['kind']}')),
                          DataCell(Text('${r['party']}')),
                          DataCell(Text('${r['ref_no']}')),
                          DataCell(Text('${r['tx_date']}')),
                          DataCell(Text('${(r['total'] as num?)?.toDouble().toStringAsFixed(2) ?? '0'}')),
                          DataCell(Text('${(r['paid'] as num?)?.toDouble().toStringAsFixed(2) ?? '0'}')),
                          DataCell(Text('${(r['remaining'] as num?)?.toDouble().toStringAsFixed(2) ?? '0'}')),
                          DataCell('${r['kind']}'.contains('فاتورة') ? TextButton(onPressed: () => _payInvoice(r), child: const Text('تسديد')) : const Text('-')),
                        ]),
                    ],
                  ),
                );
              },
            ),
          ),
          SectionBox(
            title: 'تفاصيل حركات الدين اليدوية',
            child: Column(children: [
              TextField(controller: searchController, onChanged: (_) => setState(() {}), textAlign: TextAlign.right, decoration: const InputDecoration(labelText: 'بحث باسم العميل أو نوع الحركة')),
              const SizedBox(height: 12),
              FutureBuilder<List<Map<String, dynamic>>>(
                future: LocalDatabase.instance.customerDebtTransactionRows(),
                builder: (context, snap) {
                  final rows = (snap.data ?? []).where((r) {
                    if (q.isEmpty) return true;
                    return '${r['customer_name']}'.toLowerCase().contains(q) || '${r['tx_type']}'.toLowerCase().contains(q) || '${r['notes']}'.toLowerCase().contains(q);
                  }).toList();
                  return SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: DataTable(
                      headingRowColor: WidgetStateProperty.all(AppColors.bgCard),
                      columns: const [
                        DataColumn(label: Text('تحكم')),
                        DataColumn(label: Text('الرقم')),
                        DataColumn(label: Text('العميل')),
                        DataColumn(label: Text('النوع')),
                        DataColumn(label: Text('المبلغ')),
                        DataColumn(label: Text('الطريقة')),
                        DataColumn(label: Text('التاريخ')),
                        DataColumn(label: Text('ملاحظات')),
                      ],
                      rows: [
                        for (final r in rows)
                          DataRow(cells: [
                            DataCell(Row(mainAxisSize: MainAxisSize.min, children: [
                              IconButton(tooltip: 'تعديل', onPressed: () => _startEditManualTx(r), icon: const Icon(Icons.edit, color: AppColors.accent)),
                              IconButton(tooltip: 'حذف', onPressed: () => _deleteManualTx(r), icon: const Icon(Icons.delete, color: AppColors.danger)),
                            ])),
                            DataCell(Text('${r['id']}')),
                            DataCell(Text('${r['customer_name']}')),
                            DataCell(Text('${r['tx_type']}')),
                            DataCell(Text('${r['amount']}')),
                            DataCell(Text('${r['payment_method']}')),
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
