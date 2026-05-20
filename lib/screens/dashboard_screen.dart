import 'package:flutter/material.dart';
import '../core/helpers.dart';
import '../database/local_database.dart';
import '../widgets/stat_card.dart';
import '../widgets/responsive_grid.dart';
import '../widgets/section_box.dart';
import '../widgets/action_bar.dart';

class DashboardScreen extends StatelessWidget {
  final ValueChanged<String> onNavigate;

  const DashboardScreen({super.key, required this.onNavigate});

  @override
  Widget build(BuildContext context) {
    final db = LocalDatabase.instance;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionBox(
            title: 'لوحة العرض الأولى',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'مرحبًا بك في النسخة النهائية لسوبر ماركت ريتا',
                  textAlign: TextAlign.right,
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                const Text(
                  'اختر بيع أو شراء مباشرة، وسيتم فتح شاشة الفاتورة مع العميل/المورد الافتراضي وخيار البحث الذكي بالاسم أو أول حرف.',
                  textAlign: TextAlign.right,
                ),
                const SizedBox(height: 14),
                ActionBar(children: [
                  FilledButton.icon(
                    onPressed: () => onNavigate('sales'),
                    icon: const Icon(Icons.point_of_sale),
                    label: const Text('بيع'),
                  ),
                  FilledButton.icon(
                    onPressed: () => onNavigate('purchases'),
                    icon: const Icon(Icons.shopping_cart_checkout),
                    label: const Text('شراء'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => onNavigate('items'),
                    icon: const Icon(Icons.qr_code_scanner),
                    label: const Text('تعريف باركود صنف'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => onNavigate('sync_center'),
                    icon: const Icon(Icons.sync),
                    label: const Text('المزامنة'),
                  ),
                ]),
              ],
            ),
          ),
          ResponsiveGrid(
            children: [
              StatCard(title: 'عدد الأصناف', value: '${db.items.length}', icon: Icons.inventory),
              StatCard(title: 'العملاء', value: '${db.customers.length}', icon: Icons.people),
              StatCard(title: 'قيمة المخزون شراء', value: Formatters.money(db.inventoryPurchaseValue), icon: Icons.store),
              StatCard(title: 'ربح متوقع', value: Formatters.money(db.expectedStockProfit), icon: Icons.trending_up),
            ],
          ),
        ],
      ),
    );
  }
}
