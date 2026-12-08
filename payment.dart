class Payment {
  final int? id;
  final int customerId;
  final int? invoiceId;
  final double amount;
  final String method;
  final String? note;
  final DateTime createdAt;

  Payment({
    this.id,
    required this.customerId,
    this.invoiceId,
    required this.amount,
    this.method = 'نقدي',
    this.note,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'customer_id': customerId,
      'invoice_id': invoiceId,
      'amount': amount,
      'method': method,
      'note': note,
      'created_at': createdAt.toIso8601String(),
    };
  }

  factory Payment.fromMap(Map<String, dynamic> map) {
    return Payment(
      id: map['id'] as int?,
      customerId: map['customer_id'] as int,
      invoiceId: map['invoice_id'] as int?,
      amount: (map['amount'] as num).toDouble(),
      method: (map['method'] as String?) ?? 'نقدي',
      note: map['note'] as String?,
      createdAt: DateTime.parse(map['created_at'] as String),
    );
  }
}
