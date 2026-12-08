import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/factory_provider.dart';
import 'customer_detail_screen.dart';

class CustomersLedgerScreen extends StatelessWidget {
  const CustomersLedgerScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final customers = context.watch<FactoryProvider>().customers;

    if (customers.isEmpty) {
      return const Center(
        child: Text(
          'مفيش عملاء مسجلين لسه.',
          style: TextStyle(fontSize: 16, color: Colors.black54),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
      itemCount: customers.length,
      itemBuilder: (context, index) {
        final c = customers[index];
        return Card(
          margin: const EdgeInsets.only(bottom: 10),
          child: ListTile(
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            leading: CircleAvatar(
              backgroundColor: const Color(0xFF0F172A),
              foregroundColor: Colors.white,
              child: Text(c.name.isNotEmpty ? c.name[0] : 'ع'),
            ),
            title: Text(
              c.name,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            subtitle: Text(
              'إجمالي الفواتير: ${c.totalDebt.toStringAsFixed(0)} | سدد: ${c.totalPaid.toStringAsFixed(0)} ج.م',
              style: const TextStyle(fontSize: 12),
            ),
            trailing: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                const Text('المتبقي',
                    style: TextStyle(fontSize: 11, color: Colors.black54)),
                Text(
                  '${c.remainingBalance.toStringAsFixed(0)} ج.م',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                    color: c.remainingBalance > 0
                        ? const Color(0xFFDC2626)
                        : const Color(0xFF10B981),
                  ),
                ),
              ],
            ),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => CustomerDetailScreen(customerId: c.id!),
                ),
              );
            },
          ),
        );
      },
    );
  }
}
