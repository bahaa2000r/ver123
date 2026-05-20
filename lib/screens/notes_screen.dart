import 'package:flutter/material.dart';
import '../core/app_colors.dart';
import '../database/local_database.dart';
import '../widgets/section_box.dart';
import '../widgets/action_bar.dart';

class NotesScreen extends StatefulWidget {
  const NotesScreen({super.key});

  @override
  State<NotesScreen> createState() => _NotesScreenState();
}

class _NotesScreenState extends State<NotesScreen> {
  final titleController = TextEditingController();
  final categoryController = TextEditingController(text: 'عام');
  final contentController = TextEditingController();
  final searchController = TextEditingController();
  int? editingNoteId;

  bool get isEditing => editingNoteId != null;

  @override
  void dispose() {
    titleController.dispose();
    categoryController.dispose();
    contentController.dispose();
    searchController.dispose();
    super.dispose();
  }

  void _clearForm() {
    setState(() {
      editingNoteId = null;
      titleController.clear();
      categoryController.text = 'عام';
      contentController.clear();
    });
  }

  void _startEdit(Map<String, dynamic> row) {
    setState(() {
      editingNoteId = (row['id'] as num).toInt();
      titleController.text = '${row['title'] ?? ''}';
      categoryController.text = '${row['category'] ?? 'عام'}';
      contentController.text = '${row['content'] ?? ''}';
    });
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم تحميل الملاحظة للتعديل')));
  }

  Future<void> _save() async {
    try {
      if (isEditing) {
        await LocalDatabase.instance.updateNote(
          id: editingNoteId!,
          title: titleController.text,
          category: categoryController.text,
          content: contentController.text,
        );
        _clearForm();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم تحديث الملاحظة')));
      } else {
        await LocalDatabase.instance.addNote(
          title: titleController.text,
          category: categoryController.text,
          content: contentController.text,
        );
        _clearForm();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم حفظ الملاحظة')));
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
          content: Text('هل تريد حذف الملاحظة: ${row['title']}؟'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('إلغاء')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('حذف')),
          ],
        ),
      ),
    );
    if (ok != true) return;
    await LocalDatabase.instance.deleteNote((row['id'] as num).toInt());
    if (editingNoteId == (row['id'] as num).toInt()) _clearForm();
    if (!mounted) return;
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم حذف الملاحظة')));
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
            title: isEditing ? 'تعديل ملاحظة رقم $editingNoteId' : 'ملاحظات وتدوينات',
            child: Column(
              children: [
                if (isEditing)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    margin: const EdgeInsets.only(bottom: 10),
                    decoration: BoxDecoration(color: AppColors.bgCard, border: Border.all(color: AppColors.gold)),
                    child: const Text('أنت الآن في وضع التعديل. عدّل الملاحظة ثم اضغط تحديث.', textAlign: TextAlign.right),
                  ),
                TextField(controller: titleController, textAlign: TextAlign.right, decoration: const InputDecoration(labelText: 'عنوان الملاحظة')),
                const SizedBox(height: 10),
                TextField(controller: categoryController, textAlign: TextAlign.right, decoration: const InputDecoration(labelText: 'التصنيف')),
                const SizedBox(height: 10),
                TextField(
                  controller: contentController,
                  textAlign: TextAlign.right,
                  minLines: 5,
                  maxLines: 10,
                  decoration: const InputDecoration(labelText: 'اكتب الملاحظة هنا'),
                ),
                const SizedBox(height: 12),
                ActionBar(children: [
                  FilledButton.icon(onPressed: _save, icon: Icon(isEditing ? Icons.save_as : Icons.save), label: Text(isEditing ? 'تحديث' : 'حفظ')),
                  OutlinedButton.icon(onPressed: _clearForm, icon: const Icon(Icons.clear), label: const Text('تفريغ الحقول')),
                  OutlinedButton.icon(onPressed: () => setState(() {}), icon: const Icon(Icons.refresh), label: const Text('تحديث القائمة')),
                  OutlinedButton.icon(onPressed: () {}, icon: const Icon(Icons.file_download), label: const Text('Excel')),
                ]),
              ],
            ),
          ),
          SectionBox(
            title: 'جدول الملاحظات',
            child: Column(children: [
              TextField(controller: searchController, onChanged: (_) => setState(() {}), textAlign: TextAlign.right, decoration: const InputDecoration(labelText: 'بحث في الملاحظات')),
              const SizedBox(height: 12),
              FutureBuilder<List<Map<String, dynamic>>>(
                future: LocalDatabase.instance.notesRows(),
                builder: (context, snap) {
                  final rows = (snap.data ?? []).where((r) {
                    if (q.isEmpty) return true;
                    return '${r['title']}'.toLowerCase().contains(q) || '${r['category']}'.toLowerCase().contains(q) || '${r['content']}'.toLowerCase().contains(q);
                  }).toList();
                  return SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: DataTable(
                      headingRowColor: WidgetStateProperty.all(AppColors.bgCard),
                      columns: const [
                        DataColumn(label: Text('تحكم')),
                        DataColumn(label: Text('الرقم')),
                        DataColumn(label: Text('العنوان')),
                        DataColumn(label: Text('التصنيف')),
                        DataColumn(label: Text('الملاحظة')),
                        DataColumn(label: Text('آخر تحديث')),
                      ],
                      rows: [
                        for (final r in rows)
                          DataRow(cells: [
                            DataCell(Row(mainAxisSize: MainAxisSize.min, children: [
                              IconButton(tooltip: 'تعديل', onPressed: () => _startEdit(r), icon: const Icon(Icons.edit, color: AppColors.accent)),
                              IconButton(tooltip: 'حذف', onPressed: () => _delete(r), icon: const Icon(Icons.delete, color: AppColors.danger)),
                            ])),
                            DataCell(Text('${r['id']}')),
                            DataCell(Text('${r['title']}')),
                            DataCell(Text('${r['category']}')),
                            DataCell(SizedBox(width: 260, child: Text('${r['content']}', overflow: TextOverflow.ellipsis))),
                            DataCell(Text('${r['updated_at']}')),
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
