import 'package:flutter/material.dart';
import '../core/app_colors.dart';
import '../database/local_database.dart';
import '../models/item_model.dart';
import '../widgets/action_bar.dart';
import '../widgets/section_box.dart';
import 'barcode_scanner_screen.dart';

class ItemsScreen extends StatefulWidget {
  const ItemsScreen({super.key});

  @override
  State<ItemsScreen> createState() => _ItemsScreenState();
}

class _ItemsScreenState extends State<ItemsScreen> {
  final nameController = TextEditingController();
  final barcodeController = TextEditingController();
  final qtyController = TextEditingController(text: '0');
  final purchaseController = TextEditingController(text: '0');
  final wholesaleController = TextEditingController(text: '0');
  final retailController = TextEditingController(text: '0');
  final locationController = TextEditingController();
  final searchController = TextEditingController();

  int? editingItemId;

  bool get isEditing => editingItemId != null;

  @override
  void dispose() {
    nameController.dispose();
    barcodeController.dispose();
    qtyController.dispose();
    purchaseController.dispose();
    wholesaleController.dispose();
    retailController.dispose();
    locationController.dispose();
    searchController.dispose();
    super.dispose();
  }

  Future<void> _scanBarcodeIntoField() async {
    final code = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const BarcodeScannerScreen()),
    );
    if (code == null || code.trim().isEmpty) return;
    setState(() => barcodeController.text = code.trim());
  }

  void _clearForm() {
    setState(() {
      editingItemId = null;
      nameController.clear();
      barcodeController.clear();
      qtyController.text = '0';
      purchaseController.text = '0';
      wholesaleController.text = '0';
      retailController.text = '0';
      locationController.clear();
    });
  }

  void _startEdit(ItemModel item) {
    setState(() {
      editingItemId = item.id;
      nameController.text = item.name;
      barcodeController.text = item.barcode;
      qtyController.text = '${item.quantity}';
      purchaseController.text = '${item.purchasePrice}';
      wholesaleController.text = '${item.wholesalePrice}';
      retailController.text = '${item.retailPrice}';
      locationController.text = item.storagePlace;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('تم تحميل الصنف للتعديل: ${item.name}')),
    );
  }

  Future<void> _save() async {
    final name = nameController.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('اسم الصنف مطلوب')));
      return;
    }

    if (isEditing) {
      await LocalDatabase.instance.updateItem(
        id: editingItemId!,
        name: name,
        quantity: double.tryParse(qtyController.text) ?? 0,
        purchasePrice: double.tryParse(purchaseController.text) ?? 0,
        wholesalePrice: double.tryParse(wholesaleController.text) ?? 0,
        retailPrice: double.tryParse(retailController.text) ?? 0,
        location: locationController.text.trim(),
        barcode: barcodeController.text.trim(),
      );
      _clearForm();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم تحديث الصنف')));
    } else {
      await LocalDatabase.instance.addItem(
        name: name,
        quantity: double.tryParse(qtyController.text) ?? 0,
        purchasePrice: double.tryParse(purchaseController.text) ?? 0,
        wholesalePrice: double.tryParse(wholesaleController.text) ?? 0,
        retailPrice: double.tryParse(retailController.text) ?? 0,
        location: locationController.text.trim(),
        barcode: barcodeController.text.trim(),
      );
      _clearForm();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم إضافة الصنف')));
    }
  }

  Future<void> _delete(ItemModel item) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('تأكيد الحذف'),
          content: Text('هل تريد حذف الصنف: ${item.name}؟'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('إلغاء')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('حذف')),
          ],
        ),
      ),
    );
    if (ok != true) return;
    await LocalDatabase.instance.deleteItem(item.id);
    if (editingItemId == item.id) _clearForm();
    if (!mounted) return;
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم حذف الصنف')));
  }

  @override
  Widget build(BuildContext context) {
    final filter = searchController.text.trim().toLowerCase();
    final items = LocalDatabase.instance.items.where((i) {
      if (filter.isEmpty) return true;
      return i.name.toLowerCase().contains(filter) || i.barcode.toLowerCase().contains(filter) || i.storagePlace.toLowerCase().contains(filter);
    }).toList();

    return SingleChildScrollView(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionBox(
            title: isEditing ? 'تعديل الصنف رقم $editingItemId' : 'بيانات الصنف',
            child: Column(
              children: [
                if (isEditing)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    margin: const EdgeInsets.only(bottom: 10),
                    decoration: BoxDecoration(color: AppColors.bgCard, border: Border.all(color: AppColors.gold)),
                    child: const Text('أنت الآن في وضع التعديل. عدّل البيانات ثم اضغط تحديث الصنف.', textAlign: TextAlign.right),
                  ),
                TextField(controller: nameController, textAlign: TextAlign.right, decoration: const InputDecoration(labelText: 'اسم الصنف')),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: barcodeController,
                        textAlign: TextAlign.right,
                        decoration: const InputDecoration(labelText: 'الباركود', prefixIcon: Icon(Icons.qr_code_2)),
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      onPressed: _scanBarcodeIntoField,
                      icon: const Icon(Icons.qr_code_scanner),
                      label: const Text('قراءة'),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(child: TextField(controller: qtyController, textAlign: TextAlign.right, decoration: const InputDecoration(labelText: 'الكمية'), keyboardType: TextInputType.number)),
                    const SizedBox(width: 8),
                    Expanded(child: TextField(controller: purchaseController, textAlign: TextAlign.right, decoration: const InputDecoration(labelText: 'سعر الشراء'), keyboardType: TextInputType.number)),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(child: TextField(controller: wholesaleController, textAlign: TextAlign.right, decoration: const InputDecoration(labelText: 'سعر البيع جملة'), keyboardType: TextInputType.number)),
                    const SizedBox(width: 8),
                    Expanded(child: TextField(controller: retailController, textAlign: TextAlign.right, decoration: const InputDecoration(labelText: 'سعر البيع مفرق'), keyboardType: TextInputType.number)),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(controller: locationController, textAlign: TextAlign.right, decoration: const InputDecoration(labelText: 'مكان المخزون')),
                const SizedBox(height: 12),
                ActionBar(
                  children: [
                    FilledButton.icon(onPressed: _save, icon: Icon(isEditing ? Icons.save_as : Icons.add), label: Text(isEditing ? 'تحديث الصنف' : 'إضافة وحفظ')),
                    OutlinedButton.icon(onPressed: _clearForm, icon: const Icon(Icons.clear), label: const Text('تفريغ الحقول')),
                    OutlinedButton.icon(onPressed: () => setState(() {}), icon: const Icon(Icons.refresh), label: const Text('تحديث القائمة')),
                  ],
                ),
              ],
            ),
          ),
          SectionBox(
            title: 'جدول الأصناف',
            child: Column(
              children: [
                ActionBar(children: [
                  OutlinedButton.icon(onPressed: () {}, icon: const Icon(Icons.upload_file), label: const Text('استقبال Excel')),
                  OutlinedButton.icon(onPressed: () {}, icon: const Icon(Icons.file_download), label: const Text('تصدير Excel')),
                ]),
                const SizedBox(height: 10),
                TextField(controller: searchController, onChanged: (_) => setState(() {}), textAlign: TextAlign.right, decoration: const InputDecoration(labelText: 'بحث بالاسم أو الباركود أو المخزن')),
                const SizedBox(height: 12),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: DataTable(
                    headingRowColor: WidgetStateProperty.all(AppColors.bgCard),
                    columns: const [
                      DataColumn(label: Text('تحكم')),
                      DataColumn(label: Text('الرقم')),
                      DataColumn(label: Text('الصنف')),
                      DataColumn(label: Text('الباركود')),
                      DataColumn(label: Text('الكمية')),
                      DataColumn(label: Text('شراء')),
                      DataColumn(label: Text('جملة')),
                      DataColumn(label: Text('مفرق')),
                      DataColumn(label: Text('المخزن')),
                    ],
                    rows: [
                      for (final item in items)
                        DataRow(cells: [
                          DataCell(Row(mainAxisSize: MainAxisSize.min, children: [
                            IconButton(tooltip: 'تعديل', onPressed: () => _startEdit(item), icon: const Icon(Icons.edit, color: AppColors.accent)),
                            IconButton(tooltip: 'حذف', onPressed: () => _delete(item), icon: const Icon(Icons.delete, color: AppColors.danger)),
                          ])),
                          DataCell(Text('${item.id}')),
                          DataCell(Text(item.name)),
                          DataCell(Text(item.barcode)),
                          DataCell(Text('${item.quantity}')),
                          DataCell(Text('${item.purchasePrice}')),
                          DataCell(Text('${item.wholesalePrice}')),
                          DataCell(Text('${item.retailPrice}')),
                          DataCell(Text(item.storagePlace)),
                        ]),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
