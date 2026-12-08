import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/factory_provider.dart';
import '../widgets/voice_assistant_sheet.dart';
import 'customers_ledger_screen.dart';
import 'new_order_screen.dart';
import 'reminders_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _selectedIndex = 0;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<FactoryProvider>();

    final screens = [
      const RemindersScreen(),
      const CustomersLedgerScreen(),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'فاكتوري • المساعد المالي والصوتي',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),
        actions: [
          IconButton(
            tooltip: 'إضافة فاتورة يدوياً',
            icon: const Icon(Icons.add_circle_outline),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const NewOrderScreen()),
              );
            },
          ),
        ],
      ),
      body: Column(
        children: [
          _buildSummaryHeader(provider),
          Expanded(child: screens[_selectedIndex]),
        ],
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: const Color(0xFF10B981),
        foregroundColor: Colors.white,
        icon: const Icon(Icons.mic, size: 28),
        label: const Text(
          'كلم فاكتوري',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
        ),
        onPressed: () {
          showModalBottomSheet(
            context: context,
            isScrollControlled: true,
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            builder: (_) => const VoiceAssistantSheet(),
          );
        },
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (idx) => setState(() => _selectedIndex = idx),
        destinations: [
          NavigationDestination(
            icon: Badge(
              isLabelVisible: provider.reminders.isNotEmpty,
              label: Text('${provider.reminders.length}'),
              child: const Icon(Icons.notifications_active_outlined),
            ),
            label: 'دورة المتابعة',
          ),
          const NavigationDestination(
            icon: Icon(Icons.account_balance_wallet_outlined),
            label: 'الحسابات المفتوحة',
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryHeader(FactoryProvider provider) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      decoration: const BoxDecoration(
        color: Color(0xFF0F172A),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(24)),
      ),
      child: Row(
        children: [
          Expanded(
            child: _kpiCard(
              title: 'إجمالي المديونيات',
              value: '${provider.totalOpenDebt.toStringAsFixed(0)} ج.م',
              color: const Color(0xFF10B981),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _kpiCard(
              title: 'مهام المتابعة',
              value: '${provider.reminders.length} مهمة',
              color: const Color(0xFFF59E0B),
            ),
          ),
        ],
      ),
    );
  }

  Widget _kpiCard({
    required String title,
    required String value,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withOpacity(0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style: const TextStyle(color: Colors.white70, fontSize: 12)),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              color: color,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}
