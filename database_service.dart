import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import '../models/customer.dart';
import '../models/invoice.dart';
import '../models/payment.dart';
import '../models/reminder.dart';
import 'notification_service.dart';

class DatabaseService {
  DatabaseService._();
  static final DatabaseService instance = DatabaseService._();

  Database? _db;

  Future<Database> get database async {
    if (_db != null) return _db!;
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, 'factory_ledger.db');
    _db = await openDatabase(
      path,
      version: 1,
      onCreate: _onCreate,
    );
    return _db!;
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE customers (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        phone TEXT,
        total_debt REAL NOT NULL DEFAULT 0,
        total_paid REAL NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE invoices (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        customer_id INTEGER NOT NULL,
        customer_name TEXT NOT NULL,
        total_amount REAL NOT NULL,
        paid_amount REAL NOT NULL DEFAULT 0,
        invoice_type TEXT NOT NULL,
        cash_sub_type TEXT,
        stage TEXT NOT NULL,
        reminder_interval_days INTEGER NOT NULL DEFAULT 7,
        next_reminder_date TEXT,
        created_at TEXT NOT NULL,
        notes TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE invoice_items (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        invoice_id INTEGER NOT NULL,
        name TEXT NOT NULL,
        quantity REAL NOT NULL,
        unit_price REAL NOT NULL,
        total_price REAL NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE payments (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        customer_id INTEGER NOT NULL,
        invoice_id INTEGER,
        amount REAL NOT NULL,
        method TEXT NOT NULL,
        note TEXT,
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE reminders (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        invoice_id INTEGER NOT NULL,
        customer_id INTEGER NOT NULL,
        customer_name TEXT NOT NULL,
        type TEXT NOT NULL,
        prompt_text TEXT NOT NULL,
        due_date TEXT NOT NULL,
        interval_days INTEGER NOT NULL DEFAULT 7,
        is_completed INTEGER NOT NULL DEFAULT 0
      )
    ''');
  }

  String _normalizeArabic(String input) {
    return input
        .trim()
        .replaceAll(RegExp(r'[أإآ]'), 'ا')
        .replaceAll('ة', 'ه')
        .replaceAll('ى', 'ي')
        .replaceAll(RegExp(r'\s+'), ' ');
  }

  Future<Customer> getOrCreateCustomer(String rawName) async {
    final db = await database;
    final cleanName = rawName.trim();
    final normTarget = _normalizeArabic(cleanName);

    final allRows = await db.query('customers');
    for (final row in allRows) {
      final c = Customer.fromMap(row);
      if (_normalizeArabic(c.name) == normTarget ||
          _normalizeArabic(c.name).contains(normTarget) ||
          normTarget.contains(_normalizeArabic(c.name))) {
        return c;
      }
    }

    final now = DateTime.now();
    final customer = Customer(
      name: cleanName,
      createdAt: now,
      updatedAt: now,
    );
    final id = await db.insert('customers', customer.toMap());
    return customer.copyWith(id: id);
  }

  Future<Customer?> findCustomerByName(String rawName) async {
    final db = await database;
    final normTarget = _normalizeArabic(rawName);
    final allRows = await db.query('customers');
    for (final row in allRows) {
      final c = Customer.fromMap(row);
      if (_normalizeArabic(c.name) == normTarget ||
          _normalizeArabic(c.name).contains(normTarget)) {
        return c;
      }
    }
    return null;
  }

  /// إنشاء فاتورة جديدة وإضافتها للحساب الجاري المفتوح بدون خصم أي مخزون
  Future<Invoice> createInvoice({
    required String customerName,
    required List<InvoiceItem> items,
    required double totalAmount,
    required InvoiceType invoiceType,
    CashSubType? cashSubType,
    int reminderIntervalDays = 7,
    String? notes,
  }) async {
    final db = await database;
    final customer = await getOrCreateCustomer(customerName);
    final now = DateTime.now();

    final initialPaid =
        invoiceType == InvoiceType.cash ? totalAmount : 0.0;

    final firstDue = now.add(const Duration(days: 1));
    final invoice = Invoice(
      customerId: customer.id!,
      customerName: customer.name,
      items: items,
      totalAmount: totalAmount,
      paidAmount: initialPaid,
      invoiceType: invoiceType,
      cashSubType: cashSubType,
      stage: OrderStage.pendingShipment,
      reminderIntervalDays: reminderIntervalDays,
      nextReminderDate: firstDue,
      createdAt: now,
      notes: notes,
    );

    final invoiceId = await db.insert('invoices', invoice.toMap());

    for (final item in items) {
      await db.insert(
        'invoice_items',
        InvoiceItem(
          invoiceId: invoiceId,
          name: item.name,
          quantity: item.quantity,
          unitPrice: item.unitPrice,
        ).toMap(),
      );
    }

    // تحديث الحساب الجاري للعميل (إضافة على الرصيد القديم)
    await db.update(
      'customers',
      {
        'total_debt': customer.totalDebt + totalAmount,
        'total_paid': customer.totalPaid + initialPaid,
        'updated_at': now.toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [customer.id],
    );

    if (invoiceType == InvoiceType.cash) {
      await db.insert(
        'payments',
        Payment(
          customerId: customer.id!,
          invoiceId: invoiceId,
          amount: totalAmount,
          method: cashSubType?.labelAr ?? 'كاش',
          note: 'سداد فوري مع الفاتورة',
          createdAt: now,
        ).toMap(),
      );
    }

    // إنشاء أول تذكير في الدورة: هل شحنت الأوردر؟
    await _createReminder(
      invoiceId: invoiceId,
      customerId: customer.id!,
      customerName: customer.name,
      type: ReminderType.checkShipped,
      promptText:
          'أوردر ${customer.name} بقيمة ${totalAmount.toStringAsFixed(0)} جنيه: أنت شحنت ولا لأ؟',
      dueDate: firstDue,
      intervalDays: reminderIntervalDays,
    );

    return Invoice.fromMap(
      {...invoice.toMap(), 'id': invoiceId},
      items: items,
    );
  }

  Future<void> _createReminder({
    required int invoiceId,
    required int customerId,
    required String customerName,
    required ReminderType type,
    required String promptText,
    required DateTime dueDate,
    required int intervalDays,
  }) async {
    final db = await database;
    final reminder = ReminderTask(
      invoiceId: invoiceId,
      customerId: customerId,
      customerName: customerName,
      type: type,
      promptText: promptText,
      dueDate: dueDate,
      intervalDays: intervalDays,
    );
    final id = await db.insert('reminders', reminder.toMap());
    await NotificationService.instance.scheduleReminderNotification(
      id: id,
      title: 'فاكتوري - ${type.titleAr}',
      body: promptText,
      scheduledDate: dueDate,
    );
  }

  /// الانتقال للمرحلة التالية حسب تصنيف الفاتورة
  Future<void> advanceReminderStage({
    required ReminderTask task,
    required bool confirmed,
    int? customNextDays,
  }) async {
    final db = await database;
    await db.update(
      'reminders',
      {'is_completed': 1},
      where: 'id = ?',
      whereArgs: [task.id],
    );

    final invRows = await db.query(
      'invoices',
      where: 'id = ?',
      whereArgs: [task.invoiceId],
    );
    if (invRows.isEmpty) return;
    final invoice = Invoice.fromMap(invRows.first);

    final nextDays = customNextDays ?? task.intervalDays;

    if (!confirmed) {
      final nextDate = DateTime.now().add(Duration(days: nextDays));
      await _createReminder(
        invoiceId: invoice.id!,
        customerId: invoice.customerId,
        customerName: invoice.customerName,
        type: task.type,
        promptText: task.promptText,
        dueDate: nextDate,
        intervalDays: nextDays,
      );
      return;
    }

    switch (task.type) {
      case ReminderType.checkShipped:
        await db.update(
          'invoices',
          {'stage': OrderStage.shipped.name},
          where: 'id = ?',
          whereArgs: [invoice.id],
        );
        final nextDate = DateTime.now().add(const Duration(days: 2));
        await _createReminder(
          invoiceId: invoice.id!,
          customerId: invoice.customerId,
          customerName: invoice.customerName,
          type: ReminderType.checkDelivered,
          promptText:
              'شركة الشحن سلمت أوردر ${invoice.customerName} ولا لأ؟',
          dueDate: nextDate,
          intervalDays: invoice.reminderIntervalDays,
        );
        break;

      case ReminderType.checkDelivered:
        if (invoice.invoiceType == InvoiceType.cash) {
          // في حالة الكاش: تسقط خطوة التحصيل وتُقفل الدورة فوراً بعد التسليم
          await db.update(
            'invoices',
            {'stage': OrderStage.closed.name},
            where: 'id = ?',
            whereArgs: [invoice.id],
          );
        } else if (invoice.invoiceType == InvoiceType.shippingPolicy) {
          // بوليصة شحن: متابعة التحصيل من شركة الشحن
          await db.update(
            'invoices',
            {'stage': OrderStage.collectingFromShipping.name},
            where: 'id = ?',
            whereArgs: [invoice.id],
          );
          final nextDate = DateTime.now().add(const Duration(days: 2));
          await _createReminder(
            invoiceId: invoice.id!,
            customerId: invoice.customerId,
            customerName: invoice.customerName,
            type: ReminderType.checkShippingCollection,
            promptText:
                'هل حصلت مبلغ بوليصة ${invoice.customerName} (${invoice.totalAmount.toStringAsFixed(0)} جنيه) من شركة الشحن؟',
            dueDate: nextDate,
            intervalDays: invoice.reminderIntervalDays,
          );
        } else {
          // مديونية مباشرة على العميل: تفعيل دورة الأقساط المخصصة
          await db.update(
            'invoices',
            {'stage': OrderStage.collectingInstallments.name},
            where: 'id = ?',
            whereArgs: [invoice.id],
          );
          final customer = await getCustomerById(invoice.customerId);
          final rem = customer?.remainingBalance ?? invoice.remainingAmount;
          final nextDate =
              DateTime.now().add(Duration(days: invoice.reminderIntervalDays));
          await _createReminder(
            invoiceId: invoice.id!,
            customerId: invoice.customerId,
            customerName: invoice.customerName,
            type: ReminderType.checkCustomerInstallment,
            promptText:
                'هل العميل ${invoice.customerName} جاب لك القسط بتاعه؟ (المتبقي عليه: ${rem.toStringAsFixed(0)} جنيه)',
            dueDate: nextDate,
            intervalDays: invoice.reminderIntervalDays,
          );
        }
        break;

      case ReminderType.checkShippingCollection:
        await recordPayment(
          customerId: invoice.customerId,
          amount: invoice.remainingAmount,
          method: 'تحصيل بوليصة شحن',
          note: 'تحصيل من شركة الشحن لفاتورة #${invoice.id}',
        );
        await db.update(
          'invoices',
          {'stage': OrderStage.closed.name},
          where: 'id = ?',
          whereArgs: [invoice.id],
        );
        break;

      case ReminderType.checkCustomerInstallment:
        final customer = await getCustomerById(invoice.customerId);
        if (customer != null && customer.remainingBalance > 0) {
          final nextDate = DateTime.now().add(Duration(days: nextDays));
          await _createReminder(
            invoiceId: invoice.id!,
            customerId: invoice.customerId,
            customerName: invoice.customerName,
            type: ReminderType.checkCustomerInstallment,
            promptText:
                'هل العميل ${invoice.customerName} جاب لك فلوس تاني؟ (المتبقي عليه: ${customer.remainingBalance.toStringAsFixed(0)} جنيه)',
            dueDate: nextDate,
            intervalDays: nextDays,
          );
        } else {
          await db.update(
            'invoices',
            {'stage': OrderStage.closed.name},
            where: 'id = ?',
            whereArgs: [invoice.id],
          );
        }
        break;
    }
  }

  /// تسجيل دفعة مالية وخصمها من الحساب الجاري المفتوح للعميل
  Future<Customer> recordPayment({
    required int customerId,
    required double amount,
    String method = 'نقدي',
    String? note,
  }) async {
    final db = await database;
    final now = DateTime.now();

    final custRows =
        await db.query('customers', where: 'id = ?', whereArgs: [customerId]);
    final customer = Customer.fromMap(custRows.first);

    await db.insert(
      'payments',
      Payment(
        customerId: customerId,
        amount: amount,
        method: method,
        note: note,
        createdAt: now,
      ).toMap(),
    );

    final newPaid = customer.totalPaid + amount;
    await db.update(
      'customers',
      {
        'total_paid': newPaid,
        'updated_at': now.toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [customerId],
    );

    // توزيع الدفعة على الفواتير المفتوحة من الأقدم للأحدث
    double remainingToAllocate = amount;
    final openInvoices = await db.query(
      'invoices',
      where: 'customer_id = ? AND stage != ?',
      whereArgs: [customerId, OrderStage.closed.name],
      orderBy: 'created_at ASC',
    );

    for (final row in openInvoices) {
      if (remainingToAllocate <= 0) break;
      final inv = Invoice.fromMap(row);
      final invRem = inv.remainingAmount;
      if (invRem <= 0) continue;

      final apply =
          remainingToAllocate >= invRem ? invRem : remainingToAllocate;
      final newInvPaid = inv.paidAmount + apply;
      remainingToAllocate -= apply;

      final newStage = (inv.totalAmount - newInvPaid) <= 0.01 &&
              (inv.stage == OrderStage.collectingInstallments ||
                  inv.stage == OrderStage.collectingFromShipping)
          ? OrderStage.closed.name
          : inv.stage.name;

      await db.update(
        'invoices',
        {'paid_amount': newInvPaid, 'stage': newStage},
        where: 'id = ?',
        whereArgs: [inv.id],
      );
    }

    return (await getCustomerById(customerId))!;
  }

  Future<Customer?> getCustomerById(int id) async {
    final db = await database;
    final rows =
        await db.query('customers', where: 'id = ?', whereArgs: [id]);
    if (rows.isEmpty) return null;
    return Customer.fromMap(rows.first);
  }

  Future<List<Customer>> getAllCustomers() async {
    final db = await database;
    final rows = await db.query('customers', orderBy: 'updated_at DESC');
    return rows.map(Customer.fromMap).toList();
  }

  Future<List<Invoice>> getAllInvoices({int? customerId}) async {
    final db = await database;
    final rows = customerId != null
        ? await db.query('invoices',
            where: 'customer_id = ?',
            whereArgs: [customerId],
            orderBy: 'created_at DESC')
        : await db.query('invoices', orderBy: 'created_at DESC');

    final List<Invoice> result = [];
    for (final row in rows) {
      final itemRows = await db.query('invoice_items',
          where: 'invoice_id = ?', whereArgs: [row['id']]);
      final items = itemRows.map(InvoiceItem.fromMap).toList();
      result.add(Invoice.fromMap(row, items: items));
    }
    return result;
  }

  Future<List<Payment>> getCustomerPayments(int customerId) async {
    final db = await database;
    final rows = await db.query(
      'payments',
      where: 'customer_id = ?',
      whereArgs: [customerId],
      orderBy: 'created_at DESC',
    );
    return rows.map(Payment.fromMap).toList();
  }

  Future<List<ReminderTask>> getPendingReminders() async {
    final db = await database;
    final rows = await db.query(
      'reminders',
      where: 'is_completed = 0',
      orderBy: 'due_date ASC',
    );
    return rows.map(ReminderTask.fromMap).toList();
  }
}
