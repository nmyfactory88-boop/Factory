import 'package:flutter/foundation.dart';

import '../models/customer.dart';
import '../models/invoice.dart';
import '../models/payment.dart';
import '../models/reminder.dart';
import '../services/database_service.dart';
import '../services/egyptian_voice_parser.dart';
import '../services/voice_assistant_service.dart';

class FactoryProvider extends ChangeNotifier {
  List<Customer> customers = [];
  List<Invoice> invoices = [];
  List<ReminderTask> reminders = [];

  bool isListening = false;
  String lastTranscript = '';
  String lastAssistantReply = 'أهلاً بك في فاكتوري! اضغط على المايك وقولي تفاصيل الأوردر أو الدفعة.';

  Future<void> initialize() async {
    await refreshAll();
  }

  Future<void> refreshAll() async {
    customers = await DatabaseService.instance.getAllCustomers();
    invoices = await DatabaseService.instance.getAllInvoices();
    reminders = await DatabaseService.instance.getPendingReminders();
    notifyListeners();
  }

  double get totalOpenDebt =>
      customers.fold(0.0, (sum, c) => sum + c.remainingBalance);

  int get dueRemindersCount =>
      reminders.where((r) => r.isDueNow).length;

  Future<void> addInvoice({
    required String customerName,
    required List<InvoiceItem> items,
    required double totalAmount,
    required InvoiceType invoiceType,
    CashSubType? cashSubType,
    int reminderIntervalDays = 7,
    String? notes,
  }) async {
    await DatabaseService.instance.createInvoice(
      customerName: customerName,
      items: items,
      totalAmount: totalAmount,
      invoiceType: invoiceType,
      cashSubType: cashSubType,
      reminderIntervalDays: reminderIntervalDays,
      notes: notes,
    );
    await refreshAll();
  }

  Future<Customer> addPayment({
    required int customerId,
    required double amount,
    String method = 'نقدي',
    String? note,
  }) async {
    final updated = await DatabaseService.instance.recordPayment(
      customerId: customerId,
      amount: amount,
      method: method,
      note: note,
    );
    await refreshAll();
    return updated;
  }

  Future<void> handleReminderAction({
    required ReminderTask task,
    required bool confirmed,
    int? customNextDays,
    double? collectedInstallmentAmount,
  }) async {
    if (task.type == ReminderType.checkCustomerInstallment &&
        confirmed &&
        collectedInstallmentAmount != null &&
        collectedInstallmentAmount > 0) {
      await DatabaseService.instance.recordPayment(
        customerId: task.customerId,
        amount: collectedInstallmentAmount,
        method: 'تحصيل قسط',
        note: 'سداد قسط من تذكير المتابعة',
      );
    }

    await DatabaseService.instance.advanceReminderStage(
      task: task,
      confirmed: confirmed,
      customNextDays: customNextDays,
    );
    await refreshAll();
  }

  Future<List<Payment>> getCustomerPayments(int customerId) {
    return DatabaseService.instance.getCustomerPayments(customerId);
  }

  Future<List<Invoice>> getCustomerInvoices(int customerId) {
    return DatabaseService.instance.getAllInvoices(customerId: customerId);
  }

  Future<void> toggleVoiceListening() async {
    if (isListening) {
      await VoiceAssistantService.instance.stopListening();
      isListening = false;
      notifyListeners();
      if (lastTranscript.isNotEmpty) {
        await processVoiceText(lastTranscript);
      }
      return;
    }

    isListening = true;
    lastTranscript = '';
    notifyListeners();

    await VoiceAssistantService.instance.startListening(
      onResult: (text) {
        lastTranscript = text;
        notifyListeners();
      },
      onDone: () async {
        isListening = false;
        notifyListeners();
        if (lastTranscript.isNotEmpty) {
          await processVoiceText(lastTranscript);
        }
      },
    );
  }

  Future<void> processVoiceText(String text) async {
    lastTranscript = text;
    final parsed = EgyptianVoiceParser.parse(text);
    String reply;

    switch (parsed.intent) {
      case VoiceIntentType.newOrder:
        final name = parsed.customerName;
        final amount = parsed.amount ?? 0;
        if (name == null || name.isEmpty || amount <= 0) {
          reply =
              'معلش مسمعتش اسم العميل أو المبلغ بوضوح، ممكن تقول مثلاً: العميل أحمد عامل فاتورة بـ 20 ألف مديونية كل 5 أيام؟';
        } else {
          await addInvoice(
            customerName: name,
            items: parsed.items,
            totalAmount: amount,
            invoiceType: parsed.invoiceType,
            cashSubType: parsed.cashSubType,
            reminderIntervalDays: parsed.reminderIntervalDays,
            notes: 'مسجلة صوتياً: $text',
          );
          final customer =
              await DatabaseService.instance.findCustomerByName(name);
          final rem = customer?.remainingBalance ?? amount;
          if (parsed.invoiceType == InvoiceType.cash) {
            reply =
                'تم تسجيل فاتورة كاش (${parsed.cashSubType?.labelAr ?? "نقدي"}) للعميل $name بقيمة ${amount.toStringAsFixed(0)} جنيه. هتابع معاك الشحن والتسليم فقط.';
          } else if (parsed.invoiceType == InvoiceType.shippingPolicy) {
            reply =
                'تم تسجيل بوليصة شحن للعميل $name بقيمة ${amount.toStringAsFixed(0)} جنيه، وهتابع معاك الشحن والتسليم والتحصيل من شركة الشحن.';
          } else {
            reply =
                'تم تسجيل فاتورة بـ ${amount.toStringAsFixed(0)} جنيه على حساب $name. إجمالي المتبقي عليه دلوقتي ${rem.toStringAsFixed(0)} جنيه، وهفكرك كل ${parsed.reminderIntervalDays} أيام.';
          }
        }
        break;

      case VoiceIntentType.recordPayment:
        final name = parsed.customerName;
        final amount = parsed.amount ?? 0;
        if (name == null || amount <= 0) {
          reply = 'قولي اسم العميل والمبلغ اللي وصلك عشان أخصمه من حسابه.';
        } else {
          final customer =
              await DatabaseService.instance.findCustomerByName(name);
          if (customer == null) {
            reply = 'ملقتش عميل مسجل باسم $name.';
          } else {
            final updated = await addPayment(
              customerId: customer.id!,
              amount: amount,
              method: 'تحصيل صوتي',
              note: text,
            );
            reply =
                'تمام، خصمت ${amount.toStringAsFixed(0)} جنيه من حساب ${updated.name}. المتبقي عليه دلوقتي ${updated.remainingBalance.toStringAsFixed(0)} جنيه.';
          }
        }
        break;

      case VoiceIntentType.queryBalance:
        final name = parsed.customerName;
        if (name == null) {
          reply =
              'إجمالي المديونيات المفتوحة عند كل العملاء حالياً ${totalOpenDebt.toStringAsFixed(0)} جنيه.';
        } else {
          final customer =
              await DatabaseService.instance.findCustomerByName(name);
          if (customer == null) {
            reply = 'مفيش حساب مسجل باسم $name.';
          } else {
            reply =
                'العميل ${customer.name} إجمالي فواتيره ${customer.totalDebt.toStringAsFixed(0)} جنيه، سدد ${customer.totalPaid.toStringAsFixed(0)} جنيه، والمتبقي عليه ${customer.remainingBalance.toStringAsFixed(0)} جنيه.';
          }
        }
        break;

      case VoiceIntentType.confirmShipped:
      case VoiceIntentType.confirmDelivered:
        reply =
            'تقدر تأكد خطوات الشحن والتسليم مباشرة من تبويب التذكيرات عشان الفاتورة تتحدث فوراً.';
        break;

      case VoiceIntentType.unknown:
        reply =
            'فهمت كلامك: "$text"، بس محتاج تحددلي إذا كانت فاتورة جديدة، أو دفعة وصلت، أو استعلام عن حساب عميل.';
        break;
    }

    lastAssistantReply = reply;
    notifyListeners();
    await VoiceAssistantService.instance.speak(reply);
  }
}
