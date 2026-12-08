import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/invoice.dart';
import '../providers/factory_provider.dart';

class NewOrderScreen extends StatefulWidget {
  const NewOrderScreen({super.key});

  @override
  State<NewOrderScreen> createState() => _NewOrderScreenState();
}

class _NewOrderScreenState extends State<NewOrderScreen> {
  final _customerCtrl = TextEditingController();
  final _intervalCtrl = TextEditingController(text: '7');
  final List<_ItemRow> _rows = [_ItemRow()];

  InvoiceType _invoiceType = InvoiceType.customerCredit;
  CashSubType _cashSubType = CashSubType.cash;

  double get _total => _rows.fold(0.0, (s, r) => s + r.total);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('تسجيل فاتورة جديدة (بدون مخزون)')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _customerCtrl,
            decoration: const InputDecoration(
              labelText: 'اسم العميل',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<InvoiceType>(
            value: _invoiceType,
            decoration: const InputDecoration(
              labelText: 'تصنيف الفاتورة',
              border: OutlineInputBorder(),
            ),
            items: InvoiceType.values
                .map((t) => DropdownMenuItem(value: t, child: Text(t.labelAr)))
                .toList(),
            onChanged: (v) => setState(() => _invoiceType = v!),
          ),
          if (_invoiceType == InvoiceType.cash) ...[
            const SizedBox(height: 12),
            DropdownButtonFormField<CashSubType>(
              value: _cashSubType,
              decoration: const InputDecoration(
                labelText: 'طريقة الدفع الكاش',
                border: OutlineInputBorder(),
              ),
              items: CashSubType.values
                  .map(
                      (s) => DropdownMenuItem(value: s, child: Text(s.labelAr)))
                  .toList(),
              onChanged: (v) => setState(() => _cashSubType = v!),
            ),
          ],
          if (_invoiceType == InvoiceType.customerCredit) ...[
            const SizedBox(height: 12),
            TextField(
              controller: _intervalCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'تكرار التذكير بالتحصيل (كل كام يوم؟)',
                border: OutlineInputBorder(),
              ),
            ),
          ],
          const SizedBox(height: 20),
          Row(
            children: [
              const Text('الأصناف (للحساب والفاتورة فقط)',
                  style: TextStyle(fontWeight: FontWeight.bold)),
              const Spacer(),
              TextButton.icon(
                icon: const Icon(Icons.add),
                label: const Text('صنف آخر'),
                onPressed: () => setState(() => _rows.add(_ItemRow())),
              ),
            ],
          ),
          ..._rows.map((r) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: TextField(
                        controller: r.nameCtrl,
                        decoration: const InputDecoration(
                            labelText: 'الصنف', border: OutlineInputBorder()),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      flex: 2,
                      child: TextField(
                        controller: r.qtyCtrl,
                        keyboardType: TextInputType.number,
                        onChanged: (_) => setState(() {}),
                        decoration: const InputDecoration(
                            labelText: 'الكمية', border: OutlineInputBorder()),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      flex: 2,
                      child: TextField(
                        controller: r.priceCtrl,
                        keyboardType: TextInputType.number,
                        onChanged: (_) => setState(() {}),
                        decoration: const InputDecoration(
                            labelText: 'السعر', border: OutlineInputBorder()),
                      ),
                    ),
                  ],
                ),
              )),
          const SizedBox(height: 16),
          Text(
            'الإجمالي: ${_total.toStringAsFixed(0)} جنيه',
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF0F172A),
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
            onPressed: _save,
            child: const Text('حفظ الفاتورة وتفعيل المتابعة',
                style: TextStyle(fontSize: 16)),
          ),
        ],
      ),
    );
  }

  Future<void> _save() async {
    final name = _customerCtrl.text.trim();
    if (name.isEmpty || _total <= 0) return;

    final items = _rows
        .where((r) => r.total > 0)
        .map((r) => InvoiceItem(
              name: r.nameCtrl.text.trim().isEmpty
                  ? 'صنف'
                  : r.nameCtrl.text.trim(),
              quantity: double.tryParse(r.qtyCtrl.text) ?? 1,
              unitPrice: double.tryParse(r.priceCtrl.text) ?? 0,
            ))
        .toList();

    await context.read<FactoryProvider>().addInvoice(
          customerName: name,
          items: items,
          totalAmount: _total,
          invoiceType: _invoiceType,
          cashSubType:
              _invoiceType == InvoiceType.cash ? _cashSubType : null,
          reminderIntervalDays: int.tryParse(_intervalCtrl.text) ?? 7,
        );

    if (mounted) Navigator.pop(context);
  }
}

class _ItemRow {
  final nameCtrl = TextEditingController();
  final qtyCtrl = TextEditingController(text: '1');
  final priceCtrl = TextEditingController();

  double get total {
    final q = double.tryParse(qtyCtrl.text) ?? 0;
    final p = double.tryParse(priceCtrl.text) ?? 0;
    return q * p;
  }
}
