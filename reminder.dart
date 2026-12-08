enum ReminderType {
  checkShipped,
  checkDelivered,
  checkShippingCollection,
  checkCustomerInstallment,
}

extension ReminderTypeExt on ReminderType {
  String get titleAr {
    switch (this) {
      case ReminderType.checkShipped:
        return 'تأكيد الشحن';
      case ReminderType.checkDelivered:
        return 'تأكيد التسليم للعميل';
      case ReminderType.checkShippingCollection:
        return 'التحصيل من شركة الشحن';
      case ReminderType.checkCustomerInstallment:
        return 'متابعة تحصيل القسط';
    }
  }
}

class ReminderTask {
  final int? id;
  final int invoiceId;
  final int customerId;
  final String customerName;
  final ReminderType type;
  final String promptText;
  final DateTime dueDate;
  final int intervalDays;
  final bool isCompleted;

  ReminderTask({
    this.id,
    required this.invoiceId,
    required this.customerId,
    required this.customerName,
    required this.type,
    required this.promptText,
    required this.dueDate,
    this.intervalDays = 7,
    this.isCompleted = false,
  });

  bool get isDueNow => !isCompleted && !dueDate.isAfter(DateTime.now());

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'invoice_id': invoiceId,
      'customer_id': customerId,
      'customer_name': customerName,
      'type': type.name,
      'prompt_text': promptText,
      'due_date': dueDate.toIso8601String(),
      'interval_days': intervalDays,
      'is_completed': isCompleted ? 1 : 0,
    };
  }

  factory ReminderTask.fromMap(Map<String, dynamic> map) {
    return ReminderTask(
      id: map['id'] as int?,
      invoiceId: map['invoice_id'] as int,
      customerId: map['customer_id'] as int,
      customerName: map['customer_name'] as String,
      type: ReminderType.values.byName(map['type'] as String),
      promptText: map['prompt_text'] as String,
      dueDate: DateTime.parse(map['due_date'] as String),
      intervalDays: (map['interval_days'] as int?) ?? 7,
      isCompleted: (map['is_completed'] as int) == 1,
    );
  }
}
