import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models/invoice.dart';
import '../models/payment.dart';
import '../providers/factory_provider.dart';

class CustomerDetailScreen extends StatelessWidget {
  final int customerId;
  const CustomerDetailScreen({super.key, required this.customerId});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<FactoryProvider>();
    final customer = provider.customers.firstWhere((c) => c.id == customerId);

    return Scaffold(
      appBar: AppBar(title: Text('حساب ${customer.name}')),
      body: FutureBuilder(
        future: Future.wait([
          provider.getCustomerInvoices(customerId),
          provider.getCustomerPayments(customerId),
        ]),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final invoices = snapshot.data![0] as List<Invoice>;
          final payments = snapshot.data![1] as List<Payment>;

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                color: const Color(0xFF0F172A),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _stat('إجمالي الفواتير', customer.totalDebt, Colors.white),
                      _stat('المدفوع', customer.totalPaid,
                          const Color(0xFF10B981)),
                      _stat('المتبقي', customer.remainingBalance,
                          const Color(0xFFF59E0B)),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF10B981)),
                icon: const Icon(Icons.payments_outlined),
                label: const Text('تسجيل دفعة جديدة من العميل'),
                onPressed: () =>
                    _showPaymentDialog(context, provider, customer.id!),
              ),
              const SizedBox(height: 20),
              const Text('الفواتير المسجلة',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              ...invoices.map((inv) => Card(
                    child: ExpansionTile(
                      title: Text(
                        '${inv.invoiceType.labelAr} • ${inv.totalAmount.toStringAsFixed(0)} ج.م',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      subtitle: Text(
                        '${inv.stage.labelAr} • ${DateFormat('yyyy/MM/dd').format(inv.createdAt)}',
                      ),
                      children: [
                        ...inv.items.map((item) => ListTile(
                              dense: true,
                              title: Text(item.name),
                              trailing: Text(
                                '${item.quantity} × ${item.unitPrice.toStringAsFixed(0)} = ${item.totalPrice.toStringAsFixed(0)} ج.م',
                              ),
                            )),
                      ],
                    ),
                  )),
              const SizedBox(height: 20),
              const Text('سجل الدفعات والتحصيلات',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              ...payments.map((p) => Card(
                    child: ListTile(
                      leading: const Icon(Icons.arrow_downward,
                          color: Color(0xFF10B981)),
                      title: Text('${p.amount.toStringAsFixed(0)} ج.م'),
                      subtitle: Text(
                        '${p.method} • ${DateFormat('yyyy/MM/dd').format(p.createdAt)}',
                      ),
                    ),
                  )),
            ],
          );
        },
      ),
    );
  }

  Widget _stat(String label, double val, Color color) {
    return Column(
      children: [
        Text(label, style: const TextStyle(color: Colors.white70, fontSize: 12)),
        const SizedBox(height: 4),
        Text(
          '${val.toStringAsFixed(0)} ج.م',
          style: TextStyle(
              color: color, fontWeight: FontWeight.bold, fontSize: 16),
        ),
      ],
    );
  }

  void _showPaymentDialog(
      BuildContext context, FactoryProvider provider, int customerId) {
    final amountCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('تسجيل دفعة مالية'),
        content: TextField(
          controller: amountCtrl,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'المبلغ المدفوع (جنيه)',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('إلغاء')),
          FilledButton(
            onPressed: () {
              final amt = double.tryParse(amountCtrl.text) ?? 0;
              if (amt > 0) {
                provider.addPayment(customerId: customerId, amount: amt);
              }
              Navigator.pop(context);
            },
            child: const Text('خصم من الرصيد'),
          ),
        ],
      ),
    );
  }
}
