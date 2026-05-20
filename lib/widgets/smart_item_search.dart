import 'package:flutter/material.dart';
import '../core/app_colors.dart';
import '../database/local_database.dart';
import '../models/item_model.dart';

class SmartItemSearch extends StatefulWidget {
  final ValueChanged<ItemModel> onSelected;
  final TextEditingController? controller;
  final ValueChanged<String>? onChanged;

  const SmartItemSearch({
    super.key,
    required this.onSelected,
    this.controller,
    this.onChanged,
  });

  @override
  State<SmartItemSearch> createState() => _SmartItemSearchState();
}

class _SmartItemSearchState extends State<SmartItemSearch> {
  late final TextEditingController controller;
  late final bool _ownsController;
  List<ItemModel> suggestions = [];

  @override
  void initState() {
    super.initState();
    _ownsController = widget.controller == null;
    controller = widget.controller ?? TextEditingController();
  }

  @override
  void dispose() {
    if (_ownsController) controller.dispose();
    super.dispose();
  }

  void _search(String value) {
    widget.onChanged?.call(value);
    final text = value.trim().toLowerCase();
    setState(() {
      suggestions = text.isEmpty
          ? []
          : LocalDatabase.instance.items
              .where((i) => i.name.toLowerCase().contains(text) || i.barcode.toLowerCase().contains(text))
              .take(8)
              .toList();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        TextField(
          controller: controller,
          textAlign: TextAlign.right,
          decoration: const InputDecoration(
            labelText: 'الصنف',
            hintText: 'اكتب اسم صنف موجود أو اسم صنف جديد',
            prefixIcon: Icon(Icons.search),
          ),
          onChanged: _search,
        ),
        if (suggestions.isNotEmpty)
          Container(
            margin: const EdgeInsets.only(top: 6),
            decoration: BoxDecoration(
              color: AppColors.bgSurface,
              border: Border.all(color: AppColors.accent),
              borderRadius: BorderRadius.circular(10),
            ),
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: suggestions.length,
              itemBuilder: (context, index) {
                final item = suggestions[index];
                return ListTile(
                  title: Text(item.name, textAlign: TextAlign.right),
                  subtitle: Text(
                    'الكمية: ${item.quantity} | مفرق: ${item.retailPrice} | جملة: ${item.wholesalePrice}${item.barcode.isEmpty ? '' : ' | باركود: ${item.barcode}'}',
                    textAlign: TextAlign.right,
                    style: const TextStyle(color: AppColors.textMuted),
                  ),
                  onTap: () {
                    controller.text = item.name;
                    setState(() => suggestions = []);
                    widget.onSelected(item);
                  },
                );
              },
            ),
          ),
      ],
    );
  }
}
