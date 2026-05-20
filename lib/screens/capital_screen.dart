import 'package:flutter/material.dart';
import '../core/app_colors.dart';
import '../core/helpers.dart';
import '../database/local_database.dart';
import '../widgets/stat_card.dart';
import '../widgets/responsive_grid.dart';
import '../widgets/section_box.dart';
import '../widgets/action_bar.dart';

class CapitalScreen extends StatefulWidget {
  const CapitalScreen({super.key});

  @override
  State<CapitalScreen> createState() => _CapitalScreenState();
}

class _CapitalScreenState extends State<CapitalScreen> {
  String adjType = 'زيادة';
  final amountController = TextEditingController();
  final reasonController = TextEditingController();
  final searchController = TextEditingController();
  int? editingId;

  bool get isEditing => editingId != null;

  @override
  void dispose() {
    amountController.dispose();
    reasonController.dispose();
    searchController.dispose();
    super.dispose();
  }

  void _clearForm() {
    setState(() {
      editingId = null;
      adjType = 'زيادة';
      amountController.clear();
      reasonController.clear();
    });
  }

  void _startEdit(Map<String, dynamic> row) {
    setState(() {
      editingId = (row['id'] as num).toInt();
      adjType = '${row['adj_type'] ?? 'زيادة'}';
      amountController.text = '${row['amount'] ?? ''}';
      reasonController.text = '${row['reason'] ?? ''}';
    });
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم تحميل تسوية رأس المال للتعديل')));
  }

  Future<void> _save() async {
    try {
      final amount = double.tryParse(amountController.text) ?? 0;
      if (isEditing) {
        await LocalDatabase.instance.updateCapitalAdjustment(
          id: editingId!,
          adjType: adjType,
          amount: amount,
          reason: reasonController.text,
        );
        _clearForm();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم تحديث تسوية رأس المال')));
      } else {
        await LocalDatabase.instance.addCapitalAdjustment(
          adjType: adjType,
          amount: amount,
          reason: reasonController.text,
        );
        _clearForm();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم حفظ تسوية رأس المال')));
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
          content: Text('هل تريد حذف التسوية رقم ${row['id']}؟'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('إلغاء')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('حذف')),
          ],
        ),
      ),
    );
    if (ok != true) return;
    await LocalDatabase.instance.deleteCapitalAdjustment((row['id'] as num).toInt());
    if (editingId == (row['id'] as num).toInt()) _clearForm();
    if (!mounted) return;
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم حذف التسوية')));
  }

  @override
  Widget build(BuildContext context) {
    final db = LocalDatabase.instance;
    const openingCapital = 0.0;
    const cashNet = 0.0;
    final q = searchController.text.trim().toLowerCase();

    return SingleChildScrollView(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionBox(
            title: isEditing ? 'تعديل تسوية رأس المال رقم $editingId' : 'الفلترة والتحكم برأس المال',
            child: Column(children: [
              if (isEditing)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  margin: const EdgeInsets.only(bottom: 10),
                  decoration: BoxDecoration(color: AppColors.bgCard, border: Border.all(color: AppColors.gold)),
                  child: const Text('أنت الآن في وضع التعديل. عدّل التسوية ثم اضغط تحديث.', textAlign: TextAlign.right),
                ),
              Row(children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    value: adjType,
                    decoration: const InputDecoration(labelText: 'نوع التسوية'),
                    items: const [
                      DropdownMenuItem(value: 'زيادة', child: Text('زيادة رأس مال')),
                      DropdownMenuItem(value: 'نقصان', child: Text('نقصان رأس مال')),
                    ],
                    onChanged: (v) => setState(() => adjType = v ?? adjType),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(child: TextField(controller: amountController, keyboardType: TextInputType.number, textAlign: TextAlign.right, decoration: const InputDecoration(labelText: 'المبلغ'))),
              ]),
              const SizedBox(height: 10),
              TextField(controller: reasonController, textAlign: TextAlign.right, decoration: const InputDecoration(labelText: 'السبب / الملاحظة')),
              const SizedBox(height: 12),
              ActionBar(children: [
                FilledButton.icon(onPressed: _save, icon: Icon(isEditing ? Icons.save_as : Icons.add), label: Text(isEditing ? 'تحديث التسوية' : 'إضافة تسوية')),
                OutlinedButton.icon(onPressed: _clearForm, icon: const Icon(Icons.clear), label: const Text('تفريغ الحقول')),
                OutlinedButton.icon(onPressed: () => setState(() {}), icon: const Icon(Icons.refresh), label: const Text('تحديث')),
                OutlinedButton.icon(onPressed: () {}, icon: const Icon(Icons.flag), label: const Text('حفظ الافتتاحي')),
                OutlinedButton.icon(onPressed: () {}, icon: const Icon(Icons.file_download), label: const Text('Excel')),
              ]),
            ]),
          ),
          FutureBuilder<List<Map<String, dynamic>>>(
            future: db.capitalRows(),
            builder: (context, snap) {
              final allRows = snap.data ?? [];
              final rows = allRows.where((r) {
                if (q.isEmpty) return true;
                return '${r['adj_type']}'.toLowerCase().contains(q) || '${r['reason']}'.toLowerCase().contains(q);
              }).toList();
              double adjustmentsNet = 0;
              for (final r in allRows) {
                final amount = (r['amount'] as num?)?.toDouble() ?? 0;
                final type = '${r['adj_type']}';
                adjustmentsNet += type.contains('نقص') ? -amount : amount;
              }
              final realCapital = openingCapital + cashNet + adjustmentsNet + db.inventoryPurchaseValue;
              return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                ResponsiveGrid(
                  children: [
                    StatCard(title: 'رأس المال الافتتاحي', value: Formatters.money(openingCapital), icon: Icons.flag),
                    StatCard(title: 'صافي الحركة النقدية', value: Formatters.money(cashNet), icon: Icons.payments),
                    StatCard(title: 'صافي التسويات', value: Formatters.money(adjustmentsNet), icon: Icons.tune),
                    StatCard(title: 'قيمة المخزون شراء', value: Formatters.money(db.inventoryPurchaseValue), icon: Icons.inventory),
                    StatCard(title: 'قيمة المخزون جملة', value: Formatters.money(db.inventoryWholesaleValue), icon: Icons.store),
                    StatCard(title: 'ربح متوقع بالمخزون', value: Formatters.money(db.expectedStockProfit), icon: Icons.trending_up),
                    StatCard(title: 'رأس المال الحقيقي', value: Formatters.money(realCapital), icon: Icons.account_balance_wallet),
                  ],
                ),
                SectionBox(
                  title: 'جدول تسويات رأس المال',
                  child: Column(children: [
                    TextField(controller: searchController, onChanged: (_) => setState(() {}), textAlign: TextAlign.right, decoration: const InputDecoration(labelText: 'بحث في التسويات')),
                    const SizedBox(height: 12),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: DataTable(
                        headingRowColor: WidgetStateProperty.all(AppColors.bgCard),
                        columns: const [
                          DataColumn(label: Text('تحكم')),
                          DataColumn(label: Text('الرقم')),
                          DataColumn(label: Text('النوع')),
                          DataColumn(label: Text('المبلغ')),
                          DataColumn(label: Text('التاريخ')),
                          DataColumn(label: Text('السبب')),
                        ],
                        rows: [
                          for (final r in rows)
                            DataRow(cells: [
                              DataCell(Row(mainAxisSize: MainAxisSize.min, children: [
                                IconButton(tooltip: 'تعديل', onPressed: () => _startEdit(r), icon: const Icon(Icons.edit, color: AppColors.accent)),
                                IconButton(tooltip: 'حذف', onPressed: () => _delete(r), icon: const Icon(Icons.delete, color: AppColors.danger)),
                              ])),
                              DataCell(Text('${r['id']}')),
                              DataCell(Text('${r['adj_type']}')),
                              DataCell(Text('${r['amount']}')),
                              DataCell(Text('${r['tx_date']}')),
                              DataCell(Text('${r['reason']}')),
                            ]),
                        ],
                      ),
                    ),
                  ]),
                ),
              ]);
            },
          ),
        ],
      ),
    );
  }
}
