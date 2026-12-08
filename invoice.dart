enum InvoiceType {
  cash,
  shippingPolicy,
  customerCredit,
}

enum CashSubType {
  cash,
  vodafoneCash,
  bankTransfer,
}

enum OrderStage {
  pendingShipment,
  shipped,
  delivered,
  collectingFromShipping,
  collectingInstallments,
  closed,
}

extension InvoiceTypeExt on InvoiceType {
  String get labelAr {
    switch (this) {
      case InvoiceType.cash:
        return 'كاش';
      case InvoiceType.shippingPolicy:
        return 'بوليصة شحن';
      case InvoiceType.customerCredit:
        return 'مديونية على العميل';
    }
  }
}

extension CashSubTypeExt on CashSubType {
  String get labelAr {
    switch (this) {
      case CashSubType.cash:
        return 'كاش نقدي';
      case CashSubType.vodafoneCash:
        return 'فودافون كاش';
      case CashSubType.bankTransfer:
        return 'تحويل بنكي';
    }
  }
}

extension OrderStageExt on OrderStage {
  String get labelAr {
    switch (this) {
      case OrderStage.pendingShipment:
        return 'في انتظار الشحن';
      case OrderStage.shipped:
        return 'تم الشحن (مع شركة الشحن)';
      case OrderStage.delivered:
        return 'تم التسليم للعميل';
      case OrderStage.collectingFromShipping:
        return 'متابعة التحصيل من شركة الشحن';
      case OrderStage.collectingInstallments:
        return 'متابعة تحصيل الأقساط';
      case OrderStage.closed:
        return 'مكتملة ومقفولة';
    }
  }
}

class InvoiceItem {
  final int? id;
  final int? invoiceId;
  final String name;
  final double quantity;
  final double unitPrice;

  InvoiceItem({
    this.id,
    this.invoiceId,
    required this.name,
    required this.quantity,
    required this.unitPrice,
  });

  double get totalPrice => quantity * unitPrice;

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'invoice_id': invoiceId,
      'name': name,
      'quantity': quantity,
      'unit_price': unitPrice,
      'total_price': totalPrice,
    };
  }

  factory InvoiceItem.fromMap(Map<String, dynamic> map) {
    return InvoiceItem(
      id: map['id'] as int?,
      invoiceId: map['invoice_id'] as int?,
      name: map['name'] as String,
      quantity: (map['quantity'] as num).toDouble(),
      unitPrice: (map['unit_price'] as num).toDouble(),
    );
  }
}

class Invoice {
  final int? id;
  final int customerId;
  final String customerName;
  final List<InvoiceItem> items;
  final double totalAmount;
  final double paidAmount;
  final InvoiceType invoiceType;
  final CashSubType? cashSubType;
  final OrderStage stage;
  final int reminderIntervalDays;
  final DateTime? nextReminderDate;
  final DateTime createdAt;
  final String? notes;

  Invoice({
    this.id,
    required this.customerId,
    required this.customerName,
    this.items = const [],
    required this.totalAmount,
    this.paidAmount = 0.0,
    required this.invoiceType,
    this.cashSubType,
    this.stage = OrderStage.pendingShipment,
    this.reminderIntervalDays = 7,
    this.nextReminderDate,
    DateTime? createdAt,
    this.notes,
  }) : createdAt = createdAt ?? DateTime.now();

  double get remainingAmount =>
      (totalAmount - paidAmount).clamp(0.0, double.infinity);

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'customer_id': customerId,
      'customer_name': customerName,
      'total_amount': totalAmount,
      'paid_amount': paidAmount,
      'invoice_type': invoiceType.name,
      'cash_sub_type': cashSubType?.name,
      'stage': stage.name,
      'reminder_interval_days': reminderIntervalDays,
      'next_reminder_date': nextReminderDate?.toIso8601String(),
      'created_at': createdAt.toIso8601String(),
      'notes': notes,
    };
  }

  factory Invoice.fromMap(Map<String, dynamic> map,
      {List<InvoiceItem> items = const []}) {
    return Invoice(
      id: map['id'] as int?,
      customerId: map['customer_id'] as int,
      customerName: map['customer_name'] as String,
      items: items,
      totalAmount: (map['total_amount'] as num).toDouble(),
      paidAmount: (map['paid_amount'] as num?)?.toDouble() ?? 0.0,
      invoiceType: InvoiceType.values.byName(map['invoice_type'] as String),
      cashSubType: map['cash_sub_type'] != null
          ? CashSubType.values.byName(map['cash_sub_type'] as String)
          : null,
      stage: OrderStage.values.byName(map['stage'] as String),
      reminderIntervalDays: (map['reminder_interval_days'] as int?) ?? 7,
      nextReminderDate: map['next_reminder_date'] != null
          ? DateTime.parse(map['next_reminder_date'] as String)
          : null,
      createdAt: DateTime.parse(map['created_at'] as String),
      notes: map['notes'] as String?,
    );
  }
}
