import 'package:flutter/material.dart';
import '../core/app_colors.dart';
import '../database/local_database.dart';
import '../models/item_model.dart';
import '../models/person_model.dart';
import '../services/telegram_service.dart';
import '../widgets/smart_item_search.dart';
import '../widgets/section_box.dart';
import '../widgets/action_bar.dart';
import 'barcode_scanner_screen.dart';

enum InvoiceType { sales, purchases }

class InvoiceScreen extends StatefulWidget {
  final InvoiceType type;
  const InvoiceScreen({super.key, required this.type});

  @override
  State<InvoiceScreen> createState() => _InvoiceScreenState();
}

class _InvoiceScreenState extends State<InvoiceScreen> {
  ItemModel? selectedItem;
  int? selectedPartyId;
  String lastScannedBarcode = '';

  final partyController = TextEditingController();
  final partyFocusNode = FocusNode();
  final itemNameController = TextEditingController();
  final itemBarcodeController = TextEditingController();
  final qtyController = TextEditingController(text: '1');
  final priceController = TextEditingController(text: '0');
  final paidController = TextEditingController(text: '0');
  final remainingController = TextEditingController(text: '0');
  final notesController = TextEditingController();
  final List<Map<String, dynamic>> rows = [];
  int? editingRowIndex;
  bool _syncingPaymentFields = false;

  bool get isSales => widget.type == InvoiceType.sales;
  List<PersonModel> get parties => isSales ? LocalDatabase.instance.customers : LocalDatabase.instance.suppliers;
  String get partyTable => isSales ? 'customers' : 'suppliers';
  String get defaultPartyName => isSales ? 'عميل افتراضي' : 'مورد افتراضي';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _prepareDefaultParty());
  }

  @override
  void dispose() {
    partyController.dispose();
    partyFocusNode.dispose();
    itemNameController.dispose();
    itemBarcodeController.dispose();
    qtyController.dispose();
    priceController.dispose();
    paidController.dispose();
    remainingController.dispose();
    notesController.dispose();
    super.dispose();
  }


  double _parseMoney(String value) {
    return double.tryParse(value.trim().replaceAll(',', '.')) ?? 0;
  }

  String _formatMoney(double value) {
    final safe = value.abs() < 0.0001 ? 0.0 : value;
    return safe.toStringAsFixed(2);
  }

  void _syncRemainingFromPaid({bool refresh = true}) {
    if (_syncingPaymentFields) return;
    _syncingPaymentFields = true;
    final paid = _parseMoney(paidController.text);
    final remaining = total - paid;
    remainingController.text = _formatMoney(remaining < 0 ? 0 : remaining);
    _syncingPaymentFields = false;
    if (refresh && mounted) setState(() {});
  }

  void _syncPaidFromRemaining({bool refresh = true}) {
    if (_syncingPaymentFields) return;
    _syncingPaymentFields = true;
    final remaining = _parseMoney(remainingController.text);
    final paid = total - remaining;
    paidController.text = _formatMoney(paid < 0 ? 0 : paid);
    _syncingPaymentFields = false;
    if (refresh && mounted) setState(() {});
  }

  double _paidAmountForSave() {
    final remaining = _parseMoney(remainingController.text);
    if (remaining < -0.0001) {
      throw Exception('المتبقي لا يجوز أن يكون أقل من صفر');
    }
    if (remaining > total + 0.0001) {
      throw Exception('المتبقي أكبر من إجمالي الفاتورة');
    }
    final paid = total - remaining;
    if (paid < -0.0001) {
      throw Exception('المدفوع غير صحيح');
    }
    return paid < 0 ? 0 : paid;
  }

  Future<void> _prepareDefaultParty() async {
    final person = await LocalDatabase.instance.ensureDefaultPerson(isSales: isSales);
    if (!mounted) return;
    setState(() {
      selectedPartyId = person.id;
      partyController.text = person.name;
    });
  }

  bool _isDefaultPartyText(String text) {
    final value = text.trim().replaceAll(' ', '').toLowerCase();
    if (isSales) {
      return value.isEmpty || value == 'عميل_افتراضي'.replaceAll('_', '').toLowerCase() || value == 'زبونافتراضي';
    }
    return value.isEmpty || value == 'موردافتراضي';
  }

  void _selectItem(ItemModel item) {
    setState(() {
      selectedItem = item;
      itemNameController.text = item.name;
      itemBarcodeController.text = item.barcode;
      lastScannedBarcode = item.barcode;
      priceController.text = isSales ? '${item.retailPrice}' : '${item.purchasePrice}';
    });
  }

  void _onItemNameChanged(String value) {
    if (selectedItem != null && value.trim() != selectedItem!.name) {
      setState(() => selectedItem = null);
    }
  }

  void _onItemBarcodeChanged(String value) {
    final code = value.trim();
    setState(() {
      lastScannedBarcode = code;
      if (selectedItem != null && selectedItem!.barcode != code) selectedItem = null;
    });
  }

  Future<void> _scanBarcode() async {
    final code = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const BarcodeScannerScreen()),
    );
    if (code == null || code.trim().isEmpty) return;
    final clean = code.trim();
    final item = await LocalDatabase.instance.findItemByBarcode(clean);
    if (!mounted) return;
    setState(() {
      lastScannedBarcode = clean;
      itemBarcodeController.text = clean;
    });
    if (item == null) {
      setState(() => selectedItem = null);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('الباركود $clean غير موجود. اكتب اسم الصنف والسعر ثم اضغط إضافة السطر وسيتم حفظه تلقائيًا في الأصناف.')),
      );
      return;
    }
    _selectItem(item);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('تم اختيار الصنف: ${item.name}')),
    );
  }

  Future<void> _addPartyDialog() async {
    final nameController = TextEditingController(text: partyController.text.trim());
    final phoneController = TextEditingController();
    final notesController = TextEditingController();

    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: Text(isSales ? 'إضافة عميل جديد' : 'إضافة مورد جديد'),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: nameController, textAlign: TextAlign.right, decoration: const InputDecoration(labelText: 'الاسم')),
                const SizedBox(height: 10),
                TextField(controller: phoneController, textAlign: TextAlign.right, decoration: const InputDecoration(labelText: 'الهاتف')),
                const SizedBox(height: 10),
                TextField(controller: notesController, textAlign: TextAlign.right, decoration: const InputDecoration(labelText: 'ملاحظات')),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('إلغاء')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('حفظ')),
          ],
        ),
      ),
    );

    if (saved != true) return;
    final name = nameController.text.trim();
    if (name.isEmpty || _isDefaultPartyText(name)) {
      await _prepareDefaultParty();
      return;
    }
    final id = await LocalDatabase.instance.addPerson(
      partyTable,
      name: name,
      phone: phoneController.text.trim(),
      notes: notesController.text.trim(),
    );
    if (!mounted) return;
    setState(() {
      selectedPartyId = id;
      partyController.text = name;
    });
  }

  Future<int> _resolvePartyForSave() async {
    final defaultPerson = await LocalDatabase.instance.ensureDefaultPerson(isSales: isSales);
    final typedName = partyController.text.trim();
    if (_isDefaultPartyText(typedName)) return defaultPerson.id;

    for (final person in parties) {
      if (person.name.trim().toLowerCase() == typedName.toLowerCase()) {
        return person.id;
      }
    }

    final id = await LocalDatabase.instance.addPerson(
      partyTable,
      name: typedName,
      notes: isSales ? 'تمت إضافته تلقائيًا من فاتورة بيع' : 'تمت إضافته تلقائيًا من فاتورة شراء',
    );
    return id;
  }

  Future<ItemModel?> _findExistingItem({required String name, required String barcode}) async {
    if (barcode.isNotEmpty) {
      final byBarcode = await LocalDatabase.instance.findItemByBarcode(barcode);
      if (byBarcode != null) return byBarcode;
    }
    final exactName = LocalDatabase.instance.items.where((i) => i.name.trim().toLowerCase() == name.trim().toLowerCase()).toList();
    if (exactName.isNotEmpty) return exactName.first;
    return null;
  }

  Future<ItemModel> _resolveItemForRow({required double qty, required double price}) async {
    if (selectedItem != null) return selectedItem!;

    final name = itemNameController.text.trim();
    final barcode = itemBarcodeController.text.trim().isNotEmpty ? itemBarcodeController.text.trim() : lastScannedBarcode.trim();
    if (name.isEmpty) {
      throw Exception('اكتب اسم الصنف الجديد أو اختر صنفًا من البحث');
    }

    final existing = await _findExistingItem(name: name, barcode: barcode);
    if (existing != null) return existing;

    final id = await LocalDatabase.instance.addItem(
      name: name,
      quantity: 0,
      purchasePrice: isSales ? 0 : price,
      wholesalePrice: price,
      retailPrice: isSales ? price : price,
      location: 'أضيف من الفاتورة',
      barcode: barcode,
      notes: isSales ? 'أضيف تلقائيًا من فاتورة بيع' : 'أضيف تلقائيًا من فاتورة شراء',
    );
    return LocalDatabase.instance.items.firstWhere((i) => i.id == id);
  }

  void _clearCurrentItemFields() {
    setState(() {
      selectedItem = null;
      editingRowIndex = null;
      itemNameController.clear();
      itemBarcodeController.clear();
      lastScannedBarcode = '';
      qtyController.text = '1';
      priceController.text = '0';
    });
  }

  Future<void> addRow() async {
    final qty = double.tryParse(qtyController.text) ?? 0;
    final price = double.tryParse(priceController.text) ?? 0;
    if (qty <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('الكمية يجب أن تكون أكبر من صفر')));
      return;
    }
    if (price < 0) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('السعر غير صحيح')));
      return;
    }

    try {
      final item = await _resolveItemForRow(qty: qty, price: price);
      if (!mounted) return;
      setState(() {
        final row = {'item': item, 'qty': qty, 'price': price, 'barcode': item.barcode.isNotEmpty ? item.barcode : itemBarcodeController.text.trim()};
        if (editingRowIndex != null && editingRowIndex! >= 0 && editingRowIndex! < rows.length) {
          rows[editingRowIndex!] = row;
          editingRowIndex = null;
        } else {
          rows.add(row);
        }
        selectedItem = null;
        itemNameController.clear();
        itemBarcodeController.clear();
        lastScannedBarcode = '';
        qtyController.text = '1';
        priceController.text = '0';
      });
      _syncRemainingFromPaid(refresh: false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تمت إضافة السطر: ${item.name}')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('خطأ: $e')));
    }
  }

  void _editInvoiceRow(int index) {
    final row = rows[index];
    final item = row['item'] as ItemModel;
    setState(() {
      editingRowIndex = index;
      selectedItem = item;
      itemNameController.text = item.name;
      itemBarcodeController.text = '${row['barcode'] ?? item.barcode}';
      qtyController.text = '${row['qty']}';
      priceController.text = '${row['price']}';
      lastScannedBarcode = '${row['barcode'] ?? ''}';
    });
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تم تحميل السطر للتعديل: ${item.name}')));
  }

  void _deleteInvoiceRow(int index) {
    setState(() {
      rows.removeAt(index);
      if (editingRowIndex == index) editingRowIndex = null;
    });
    _syncRemainingFromPaid(refresh: false);
  }

  Future<void> saveInvoice() async {
    try {
      if (rows.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('أضف صنفًا واحدًا على الأقل قبل حفظ الفاتورة')));
        return;
      }
      final fallbackParty = await _resolvePartyForSave();
      final paid = _paidAmountForSave();
      final remaining = total - paid;
      paidController.text = _formatMoney(paid);
      remainingController.text = _formatMoney(remaining);
      final id = await LocalDatabase.instance.createInvoice(
        isSales: isSales,
        rows: rows,
        partyId: fallbackParty,
        paidAmount: paid,
        paymentMethod: 'كاش',
        notes: notesController.text.trim(),
      );
      await TelegramService.sendMessage(
        '🧾 ${isSales ? 'فاتورة مبيعات من الهاتف' : 'فاتورة مشتريات من الهاتف'}\n'
        'رقم داخلي: $id\n'
        'الجهة: ${partyController.text.trim().isEmpty ? defaultPartyName : partyController.text.trim()}\n'
        'الإجمالي: $total\n'
        'المدفوع: $paid\n'
        'المتبقي: $remaining',
      );
      if (!mounted) return;
      setState(() {
        rows.clear();
        paidController.text = '0';
        remainingController.text = '0';
        notesController.clear();
        editingRowIndex = null;
      });
      await _prepareDefaultParty();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(remaining > 0 ? 'تم حفظ الفاتورة وإظهار المتبقي في شاشة الديون' : 'تم حفظ الفاتورة محليًا وإضافتها للمزامنة')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('خطأ: $e')));
    }
  }

  double get total => rows.fold(0, (s, r) => s + (r['qty'] as double) * (r['price'] as double));

  Widget _partyField() {
    final label = isSales ? 'العميل' : 'المورد';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: RawAutocomplete<PersonModel>(
                textEditingController: partyController,
                focusNode: partyFocusNode,
                displayStringForOption: (option) => option.name,
                optionsBuilder: (TextEditingValue value) {
                  final q = value.text.trim().toLowerCase();
                  if (q.isEmpty) return parties.take(12);
                  return parties.where((p) {
                    final name = p.name.toLowerCase();
                    final phone = p.phone.toLowerCase();
                    return name.startsWith(q) || name.contains(q) || phone.contains(q);
                  }).take(12);
                },
                onSelected: (person) {
                  setState(() {
                    selectedPartyId = person.id;
                    partyController.text = person.name;
                  });
                },
                fieldViewBuilder: (context, controller, focusNode, onFieldSubmitted) {
                  return TextField(
                    controller: controller,
                    focusNode: focusNode,
                    textAlign: TextAlign.right,
                    decoration: InputDecoration(
                      labelText: '$label - اكتب أول حرف أو الاسم',
                      helperText: 'إذا كتبت اسمًا جديدًا سيتم حفظه تلقائيًا، أما $defaultPartyName فلن يضاف كاسم جديد.',
                      prefixIcon: const Icon(Icons.search),
                    ),
                    onChanged: (value) {
                      final exact = parties.where((p) => p.name == value.trim()).toList();
                      if (exact.isNotEmpty) {
                        selectedPartyId = exact.first.id;
                      } else {
                        selectedPartyId = null;
                      }
                    },
                  );
                },
                optionsViewBuilder: (context, onSelected, options) {
                  final list = options.toList();
                  return Align(
                    alignment: Alignment.topRight,
                    child: Material(
                      color: AppColors.bgSurface,
                      elevation: 8,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: 240, maxWidth: 520),
                        child: ListView.separated(
                          padding: EdgeInsets.zero,
                          shrinkWrap: true,
                          itemCount: list.length,
                          separatorBuilder: (_, __) => const Divider(height: 1),
                          itemBuilder: (context, index) {
                            final person = list[index];
                            return ListTile(
                              title: Text(person.name, textAlign: TextAlign.right),
                              subtitle: person.phone.isEmpty ? null : Text(person.phone, textAlign: TextAlign.right),
                              onTap: () => onSelected(person),
                            );
                          },
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(width: 8),
            OutlinedButton.icon(
              onPressed: _addPartyDialog,
              icon: const Icon(Icons.person_add_alt_1),
              label: Text('إضافة $label'),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          selectedPartyId == null ? 'إذا كان الاسم جديدًا سيتم إضافته تلقائيًا عند حفظ الفاتورة.' : 'تم تحديد $label للفاتورة.',
          textAlign: TextAlign.right,
          style: const TextStyle(color: AppColors.textMuted),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final remaining = _parseMoney(remainingController.text);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionBox(
            title: isSales ? 'إدخال فاتورة بيع' : 'إدخال فاتورة شراء',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _partyField(),
                const SizedBox(height: 10),
                SmartItemSearch(
                  controller: itemNameController,
                  onChanged: _onItemNameChanged,
                  onSelected: _selectItem,
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: itemBarcodeController,
                        textAlign: TextAlign.right,
                        decoration: const InputDecoration(labelText: 'باركود الصنف / خطوط المنتج', prefixIcon: Icon(Icons.qr_code_2)),
                        onChanged: _onItemBarcodeChanged,
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      onPressed: _scanBarcode,
                      icon: const Icon(Icons.qr_code_scanner),
                      label: const Text('قراءة'),
                    ),
                  ],
                ),
                if (selectedItem != null || lastScannedBarcode.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(color: AppColors.bgCard, border: Border.all(color: AppColors.accent)),
                    child: Text(
                      selectedItem == null
                          ? 'صنف جديد: سيتم حفظه في شاشة الأصناف عند إضافة السطر.'
                          : 'الصنف المحدد: ${selectedItem!.name}${lastScannedBarcode.isEmpty ? '' : ' | آخر باركود: $lastScannedBarcode'}',
                      textAlign: TextAlign.right,
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(child: TextField(controller: qtyController, keyboardType: TextInputType.number, textAlign: TextAlign.right, decoration: const InputDecoration(labelText: 'الكمية'))),
                    const SizedBox(width: 8),
                    Expanded(child: TextField(controller: priceController, keyboardType: TextInputType.number, textAlign: TextAlign.right, decoration: const InputDecoration(labelText: 'السعر'))),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: paidController,
                        keyboardType: TextInputType.number,
                        textAlign: TextAlign.right,
                        decoration: const InputDecoration(
                          labelText: 'المدفوع',
                          helperText: 'عند تعديل المدفوع يتغير المتبقي تلقائيًا',
                        ),
                        onChanged: (_) => _syncRemainingFromPaid(),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: remainingController,
                        keyboardType: TextInputType.number,
                        textAlign: TextAlign.right,
                        decoration: const InputDecoration(
                          labelText: 'المتبقي قابل للتعديل',
                          helperText: 'عند تعديل المتبقي يتغير المدفوع تلقائيًا',
                        ),
                        onChanged: (_) => _syncPaidFromRemaining(),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(controller: notesController, textAlign: TextAlign.right, decoration: const InputDecoration(labelText: 'ملاحظات')),
                const SizedBox(height: 12),
                ActionBar(children: [
                  FilledButton.icon(onPressed: addRow, icon: Icon(editingRowIndex == null ? Icons.add : Icons.save_as), label: Text(editingRowIndex == null ? 'إضافة السطر / صنف آخر' : 'تحديث السطر')),
                  OutlinedButton.icon(onPressed: _clearCurrentItemFields, icon: const Icon(Icons.add_box_outlined), label: const Text('تجهيز صنف آخر')),
                  if (editingRowIndex != null) OutlinedButton.icon(onPressed: _clearCurrentItemFields, icon: const Icon(Icons.close), label: const Text('إلغاء تعديل السطر')),
                  OutlinedButton.icon(onPressed: saveInvoice, icon: const Icon(Icons.save), label: const Text('حفظ الفاتورة')),
                  OutlinedButton.icon(onPressed: () {}, icon: const Icon(Icons.print), label: const Text('طباعة')),
                ]),
              ],
            ),
          ),
          SectionBox(
            title: 'جدول الفاتورة',
            child: Column(
              children: [
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: DataTable(
                    headingRowColor: WidgetStateProperty.all(AppColors.bgCard),
                    columns: const [
                      DataColumn(label: Text('تحكم')),
                      DataColumn(label: Text('الصنف')),
                      DataColumn(label: Text('الباركود')),
                      DataColumn(label: Text('الكمية')),
                      DataColumn(label: Text('السعر')),
                      DataColumn(label: Text('الإجمالي')),
                    ],
                    rows: [
                      for (int index = 0; index < rows.length; index++)
                        DataRow(cells: [
                          DataCell(Row(mainAxisSize: MainAxisSize.min, children: [
                            IconButton(tooltip: 'تعديل', onPressed: () => _editInvoiceRow(index), icon: const Icon(Icons.edit, color: AppColors.accent)),
                            IconButton(tooltip: 'حذف', onPressed: () => _deleteInvoiceRow(index), icon: const Icon(Icons.delete, color: AppColors.danger)),
                          ])),
                          DataCell(Text((rows[index]['item'] as ItemModel).name)),
                          DataCell(Text('${rows[index]['barcode'] ?? ''}')),
                          DataCell(Text('${rows[index]['qty']}')),
                          DataCell(Text('${rows[index]['price']}')),
                          DataCell(Text('${(rows[index]['qty'] as double) * (rows[index]['price'] as double)}')),
                        ]),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(color: AppColors.bgCard, border: Border.all(color: AppColors.accent)),
                  child: Text(
                    'الإجمالي: ${total.toStringAsFixed(2)} | المتبقي: ${remaining.toStringAsFixed(2)}${remaining > 0 ? ' | سيظهر في الديون بعد الحفظ' : ''}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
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
