import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models/reminder.dart';
import '../providers/factory_provider.dart';

class RemindersScreen extends StatelessWidget {
  const RemindersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<FactoryProvider>();
    final reminders = provider.reminders;

    if (reminders.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.check_circle_outline,
                  size: 64, color: Color(0xFF10B981)),
              SizedBox(height: 12),
              Text(
                'مفيش تذكيرات متابعة حالياً',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              SizedBox(height: 6),
              Text(
                'اضغط على "كلم فاكتوري" لتسجيل أول طلبية.',
                style: TextStyle(color: Colors.black54),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
      itemCount: reminders.length,
      itemBuilder: (context, index) {
        final task = reminders[index];
        return _ReminderCard(task: task);
      },
    );
  }
}

class _ReminderCard extends StatelessWidget {
  final ReminderTask task;
  const _ReminderCard({required this.task});

  @override
  Widget build(BuildContext context) {
    final provider = context.read<FactoryProvider>();
    final dateStr = DateFormat('yyyy/MM/dd').format(task.dueDate);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Chip(
                  label: Text(
                    task.type.titleAr,
                    style: const TextStyle(fontSize: 12, color: Colors.white),
                  ),
                  backgroundColor: task.isDueNow
                      ? const Color(0xFFF59E0B)
                      : const Color(0xFF334155),
                ),
                const Spacer(),
                Text(
                  'موعد التذكير: $dateStr',
                  style: const TextStyle(fontSize: 12, color: Colors.black54),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              task.promptText,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF10B981),
                    ),
                    icon: const Icon(Icons.check),
                    label: Text(_confirmLabel(task.type)),
                    onPressed: () {
                      if (task.type == ReminderType.checkCustomerInstallment) {
                        _showInstallmentDialog(context, provider, task);
                      } else {
                        provider.handleReminderAction(
                            task: task, confirmed: true);
                      }
                    },
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: () => _showDelayDialog(context, provider, task),
                  child: const Text('لسه / تأجيل'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _confirmLabel(ReminderType type) {
    switch (type) {
      case ReminderType.checkShipped:
        return 'أيوه شحنت';
      case ReminderType.checkDelivered:
        return 'أيوه اتسلمت';
      case ReminderType.checkShippingCollection:
        return 'تم التحصيل';
      case ReminderType.checkCustomerInstallment:
        return 'جاب فلوس';
    }
  }

  void _showInstallmentDialog(
      BuildContext context, FactoryProvider provider, ReminderTask task) {
    final amountCtrl = TextEditingController();
    final daysCtrl = TextEditingController(text: '${task.intervalDays}');

    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('تسجيل دفعة من ${task.customerName}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: amountCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'المبلغ اللي وصلك (جنيه)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: daysCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'التذكير الجاي بعد كام يوم؟',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () {
              final amt = double.tryParse(amountCtrl.text) ?? 0;
              final days = int.tryParse(daysCtrl.text) ?? task.intervalDays;
              Navigator.pop(context);
              provider.handleReminderAction(
                task: task,
                confirmed: true,
                collectedInstallmentAmount: amt,
                customNextDays: days,
              );
            },
            child: const Text('تأكيد وخصم من الحساب'),
          ),
        ],
      ),
    );
  }

  void _showDelayDialog(
      BuildContext context, FactoryProvider provider, ReminderTask task) {
    final daysCtrl = TextEditingController(text: '3');
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('تأجيل التذكير'),
        content: TextField(
          controller: daysCtrl,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'أفكرك تاني بعد كام يوم؟',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () {
              final days = int.tryParse(daysCtrl.text) ?? 3;
              Navigator.pop(context);
              provider.handleReminderAction(
                task: task,
                confirmed: false,
                customNextDays: days,
              );
            },
            child: const Text('حفظ التذكير'),
          ),
        ],
      ),
    );
  }
}
