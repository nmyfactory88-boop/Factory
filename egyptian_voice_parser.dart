import '../models/invoice.dart';

enum VoiceIntentType {
  newOrder,
  recordPayment,
  confirmShipped,
  confirmDelivered,
  queryBalance,
  unknown,
}

class ParsedVoiceCommand {
  final VoiceIntentType intent;
  final String? customerName;
  final double? amount;
  final List<InvoiceItem> items;
  final InvoiceType invoiceType;
  final CashSubType? cashSubType;
  final int reminderIntervalDays;
  final String rawText;

  ParsedVoiceCommand({
    required this.intent,
    this.customerName,
    this.amount,
    this.items = const [],
    this.invoiceType = InvoiceType.customerCredit,
    this.cashSubType,
    this.reminderIntervalDays = 7,
    required this.rawText,
  });
}

/// محرك تحليل الأوامر الصوتية بالعامية المصرية (يعمل محلياً Offline بالكامل)
class EgyptianVoiceParser {
  static String normalizeArabicNumbers(String text) {
    const arabicDigits = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
    var out = text;
    for (int i = 0; i < arabicDigits.length; i++) {
      out = out.replaceAll(arabicDigits[i], i.toString());
    }
    return out;
  }

  /// استخراج المبالغ سواء أرقام (20000) أو كلمات عامية (20 ألف / 5 آلاف / ألفين)
  static double? extractAmount(String text) {
    final norm = normalizeArabicNumbers(text);

    final thousandMatch =
        RegExp(r'(\d+(?:\.\d+)?)\s*(?:ألف|الف|آلاف|الاف)').firstMatch(norm);
    if (thousandMatch != null) {
      final base = double.tryParse(thousandMatch.group(1)!) ?? 0;
      return base * 1000;
    }

    if (norm.contains('ألفين') || norm.contains('الفين')) {
      return 2000;
    }

    final cleaned = norm.replaceAll(
        RegExp(r'(?:كل|بعد)\s*\d+\s*(?:أيام|ايام|يوم)'), '');
    final numMatches = RegExp(r'\b(\d+(?:\.\d+)?)\b').allMatches(cleaned);
    double? best;
    for (final m in numMatches) {
      final val = double.tryParse(m.group(1)!);
      if (val != null && (best == null || val > best)) {
        best = val;
      }
    }
    return best;
  }

  /// استخراج مدة التذكير المخصصة (مثلاً: "كل 5 أيام" أو "كل أسبوع")
  static int extractIntervalDays(String text) {
    final norm = normalizeArabicNumbers(text);
    final daysMatch =
        RegExp(r'(?:كل|بعد)\s*(\d+)\s*(?:أيام|ايام|يوم)').firstMatch(norm);
    if (daysMatch != null) {
      return int.tryParse(daysMatch.group(1)!) ?? 7;
    }
    if (norm.contains('أسبوع') || norm.contains('اسبوع')) return 7;
    if (norm.contains('أسبوعين') || norm.contains('اسبوعين')) return 14;
    if (norm.contains('شهر')) return 30;
    return 7;
  }

  /// استخراج اسم العميل بعد كلمات مفتاحية مثل "العميل" أو "لـ"
  static String? extractCustomerName(String text) {
    final patterns = [
      RegExp(
          r'(?:العميل|عميل|اسم العميل|لـ|لعميل)\s+([\u0621-\u064A]+(?:\s+[\u0621-\u064A]+)?)'),
    ];
    const stopWords = {
      'عمل',
      'عامل',
      'أخد',
      'اخد',
      'وصل',
      'دفع',
      'جاب',
      'بمبلغ',
      'بـ',
      'فاتورة',
      'فاتوره',
      'أوردر',
      'اوردر',
      'كاش',
      'عليه',
      'حساب',
    };

    for (final p in patterns) {
      final m = p.firstMatch(text);
      if (m != null) {
        final raw = m.group(1)!.trim().split(RegExp(r'\s+'));
        final filtered = <String>[];
        for (final w in raw) {
          if (stopWords.contains(w)) break;
          filtered.add(w);
        }
        if (filtered.isNotEmpty) {
          return filtered.join(' ');
        }
      }
    }
    return null;
  }

  static ParsedVoiceCommand parse(String rawText) {
    final text = normalizeArabicNumbers(rawText.trim());

    if (RegExp(r'(وصل لي|وصللي|دفع|جاب لي|جابلي|سدد|استلمت منه|حصلت من)')
        .hasMatch(text)) {
      return ParsedVoiceCommand(
        intent: VoiceIntentType.recordPayment,
        customerName: extractCustomerName(text),
        amount: extractAmount(text),
        rawText: rawText,
      );
    }

    if (RegExp(r'(حساب|عليه كام|باقي كام|متبقي كام|مديونية)')
            .hasMatch(text) &&
        !RegExp(r'(فاتورة|فاتوره|أوردر|اوردر|جديد|عمل|أخد|اخد)')
            .hasMatch(text)) {
      return ParsedVoiceCommand(
        intent: VoiceIntentType.queryBalance,
        customerName: extractCustomerName(text),
        rawText: rawText,
      );
    }

    if (RegExp(r'(شحنت|اتشحن|تم الشحن)').hasMatch(text)) {
      return ParsedVoiceCommand(
        intent: VoiceIntentType.confirmShipped,
        customerName: extractCustomerName(text),
        rawText: rawText,
      );
    }
    if (RegExp(r'(سلمت|استلم|اتسلم|وصل للعميل)').hasMatch(text)) {
      return ParsedVoiceCommand(
        intent: VoiceIntentType.confirmDelivered,
        customerName: extractCustomerName(text),
        rawText: rawText,
      );
    }

    if (RegExp(r'(فاتورة|فاتوره|أوردر|اوردر|طلبية|طلبيه|عامل|أخد|اخد|سجل)')
        .hasMatch(text)) {
      InvoiceType type = InvoiceType.customerCredit;
      CashSubType? subType;

      if (text.contains('فودافون كاش')) {
        type = InvoiceType.cash;
        subType = CashSubType.vodafoneCash;
      } else if (text.contains('تحويل بنكي') || text.contains('تحويل')) {
        type = InvoiceType.cash;
        subType = CashSubType.bankTransfer;
      } else if (text.contains('كاش') || text.contains('نقدي')) {
        type = InvoiceType.cash;
        subType = CashSubType.cash;
      } else if (text.contains('بوليصة') || text.contains('شركة شحن')) {
        type = InvoiceType.shippingPolicy;
      } else {
        type = InvoiceType.customerCredit;
      }

      final amount = extractAmount(text) ?? 0;
      final intervalDays = extractIntervalDays(text);
      final items = <InvoiceItem>[
        if (amount > 0)
          InvoiceItem(
            name: 'أصناف الفاتورة (إجمالي متفق عليه)',
            quantity: 1,
            unitPrice: amount,
          ),
      ];

      return ParsedVoiceCommand(
        intent: VoiceIntentType.newOrder,
        customerName: extractCustomerName(text),
        amount: amount,
        items: items,
        invoiceType: type,
        cashSubType: subType,
        reminderIntervalDays: intervalDays,
        rawText: rawText,
      );
    }

    return ParsedVoiceCommand(
      intent: VoiceIntentType.unknown,
      rawText: rawText,
    );
  }
}
