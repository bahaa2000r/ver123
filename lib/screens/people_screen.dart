import 'package:flutter/material.dart';
import '../core/app_colors.dart';
import '../database/local_database.dart';
import '../models/person_model.dart';
import '../widgets/action_bar.dart';
import '../widgets/section_box.dart';

enum PeopleKind { customers, suppliers }

class PeopleScreen extends StatefulWidget {
  final PeopleKind kind;
  const PeopleScreen({super.key, required this.kind});

  @override
  State<PeopleScreen> createState() => _PeopleScreenState();
}

class _PeopleScreenState extends State<PeopleScreen> {
  final nameController = TextEditingController();
  final phoneController = TextEditingController();
  final notesController = TextEditingController();
  final searchController = TextEditingController();

  int? editingPersonId;

  String get tableName => widget.kind == PeopleKind.customers ? 'customers' : 'suppliers';
  String get singleName => widget.kind == PeopleKind.customers ? 'العميل' : 'المورد';
  String get listName => widget.kind == PeopleKind.customers ? 'العملاء' : 'الموردين';
  bool get isEditing => editingPersonId != null;

  @override
  void dispose() {
    nameController.dispose();
    phoneController.dispose();
    notesController.dispose();
    searchController.dispose();
    super.dispose();
  }

  void _clearForm() {
    setState(() {
      editingPersonId = null;
      nameController.clear();
      phoneController.clear();
      notesController.clear();
    });
  }

  void _startEdit(PersonModel person) {
    setState(() {
      editingPersonId = person.id;
      nameController.text = person.name;
      phoneController.text = person.phone;
      notesController.text = person.notes;
    });
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تم تحميل $singleName للتعديل: ${person.name}')));
  }

  Future<void> _save() async {
    final name = nameController.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('اسم $singleName مطلوب')));
      return;
    }
    if (isEditing) {
      await LocalDatabase.instance.updatePerson(
        tableName,
        id: editingPersonId!,
        name: name,
        phone: phoneController.text.trim(),
        notes: notesController.text.trim(),
      );
      _clearForm();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تم تحديث $singleName')));
    } else {
      await LocalDatabase.instance.addPerson(
        tableName,
        name: name,
        phone: phoneController.text.trim(),
        notes: notesController.text.trim(),
      );
      _clearForm();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تم إضافة $singleName')));
    }
  }

  Future<void> _delete(PersonModel person) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('تأكيد الحذف'),
          content: Text('هل تريد حذف $singleName: ${person.name}؟'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('إلغاء')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('حذف')),
          ],
        ),
      ),
    );
    if (ok != true) return;
    await LocalDatabase.instance.deletePerson(tableName, person.id);
    if (editingPersonId == person.id) _clearForm();
    if (!mounted) return;
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تم حذف $singleName')));
  }

  @override
  Widget build(BuildContext context) {
    final List<PersonModel> source = widget.kind == PeopleKind.customers
        ? LocalDatabase.instance.customers
        : LocalDatabase.instance.suppliers;
    final q = searchController.text.trim().toLowerCase();
    final data = source.where((p) {
      if (q.isEmpty) return true;
      return p.name.toLowerCase().contains(q) || p.phone.toLowerCase().contains(q) || p.notes.toLowerCase().contains(q);
    }).toList();

    return SingleChildScrollView(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionBox(
            title: isEditing ? 'تعديل $singleName رقم $editingPersonId' : 'بيانات $singleName',
            child: Column(
              children: [
                if (isEditing)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    margin: const EdgeInsets.only(bottom: 10),
                    decoration: BoxDecoration(color: AppColors.bgCard, border: Border.all(color: AppColors.gold)),
                    child: Text('أنت الآن في وضع تعديل $singleName. عدّل البيانات ثم اضغط تحديث.', textAlign: TextAlign.right),
                  ),
                TextField(controller: nameController, textAlign: TextAlign.right, decoration: InputDecoration(labelText: 'اسم $singleName')),
                const SizedBox(height: 10),
                TextField(controller: phoneController, textAlign: TextAlign.right, decoration: const InputDecoration(labelText: 'الجوال')),
                const SizedBox(height: 10),
                TextField(controller: notesController, textAlign: TextAlign.right, decoration: const InputDecoration(labelText: 'ملاحظات')),
                const SizedBox(height: 12),
                ActionBar(children: [
                  FilledButton.icon(onPressed: _save, icon: Icon(isEditing ? Icons.save_as : Icons.add), label: Text(isEditing ? 'تحديث $singleName' : 'إضافة وحفظ')),
                  OutlinedButton.icon(onPressed: _clearForm, icon: const Icon(Icons.clear), label: const Text('تفريغ الحقول')),
                  OutlinedButton.icon(onPressed: () => setState(() {}), icon: const Icon(Icons.refresh), label: const Text('تحديث القائمة')),
                  OutlinedButton.icon(onPressed: () {}, icon: const Icon(Icons.upload_file), label: const Text('استقبال Excel')),
                  OutlinedButton.icon(onPressed: () {}, icon: const Icon(Icons.file_download), label: const Text('تصدير Excel')),
                ]),
              ],
            ),
          ),
          SectionBox(
            title: 'جدول $listName',
            child: Column(
              children: [
                TextField(controller: searchController, onChanged: (_) => setState(() {}), textAlign: TextAlign.right, decoration: InputDecoration(labelText: 'بحث في $listName بالاسم أو الجوال')),
                const SizedBox(height: 12),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: DataTable(
                    headingRowColor: WidgetStateProperty.all(AppColors.bgCard),
                    columns: const [
                      DataColumn(label: Text('تحكم')),
                      DataColumn(label: Text('الرقم')),
                      DataColumn(label: Text('الاسم')),
                      DataColumn(label: Text('الجوال')),
                      DataColumn(label: Text('ملاحظات')),
                    ],
                    rows: [
                      for (final p in data)
                        DataRow(cells: [
                          DataCell(Row(mainAxisSize: MainAxisSize.min, children: [
                            IconButton(tooltip: 'تعديل', onPressed: () => _startEdit(p), icon: const Icon(Icons.edit, color: AppColors.accent)),
                            IconButton(tooltip: 'حذف', onPressed: () => _delete(p), icon: const Icon(Icons.delete, color: AppColors.danger)),
                          ])),
                          DataCell(Text('${p.id}')),
                          DataCell(Text(p.name)),
                          DataCell(Text(p.phone)),
                          DataCell(Text(p.notes)),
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
