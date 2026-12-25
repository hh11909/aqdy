// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'chat_l10n.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class ChatL10nAr extends ChatL10n {
  ChatL10nAr([String locale = 'ar']) : super(locale);

  @override
  String get emptyGreeting => 'أهلًا.';

  @override
  String get emptySubtitle => 'دعنا نحمي عقودك من البنود المجحفة وقلة التوازن.';

  @override
  String get suggestionHiddenClauses => 'افحص البنود الاستغلالية المخفية';

  @override
  String get suggestionAuditLease => 'تدقيق عقد الإيجار';

  @override
  String get inputHint => 'اسأل عقدي عن البنود والشروط';

  @override
  String get youLabel => 'أنت';

  @override
  String get assistantName => 'عقدي';

  @override
  String get riskSafe => 'آمن';

  @override
  String get riskCaution => 'حذر';

  @override
  String get riskDanger => 'خطر';

  @override
  String get riskLevelTile => 'مستوى الخطر';

  @override
  String get balanceTile => 'التوازن';

  @override
  String get balanceBalanced => 'متوازن';

  @override
  String get summaryTitle => 'الملخص';

  @override
  String get partiesTitle => 'الأطراف';

  @override
  String get flaggedClausesTitle => 'البنود المُشار إليها';

  @override
  String flaggedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ملاحظة',
      few: '$count ملاحظات',
      two: 'ملاحظتان',
      one: 'ملاحظة واحدة',
      zero: 'لا توجد ملاحظات',
    );
    return '$_temp0';
  }

  @override
  String get keyDatesTitle => 'المواعيد المهمة';

  @override
  String get clauseCurrentText => 'النص الحالي';

  @override
  String get clauseSuggested => 'الاقتراح';

  @override
  String get copySuggestion => 'نسخ الاقتراح';

  @override
  String get suggestionCopied => 'تم نسخ الاقتراح';

  @override
  String get severityLow => 'منخفض';

  @override
  String get severityMedium => 'متوسط';

  @override
  String get severityHigh => 'مرتفع';

  @override
  String get categoryPayment => 'الدفع';

  @override
  String get categoryTermination => 'الإنهاء';

  @override
  String get categoryPenalty => 'الغرامة';

  @override
  String get categoryLiability => 'المسؤولية';

  @override
  String get categoryRenewal => 'التجديد';

  @override
  String get categoryConfidentiality => 'السرية';

  @override
  String get categoryNonCompete => 'عدم المنافسة';

  @override
  String get categoryJurisdiction => 'الاختصاص القضائي';

  @override
  String get categoryHiddenFee => 'رسوم خفية';

  @override
  String get categoryOther => 'أخرى';

  @override
  String get keyDateRenewal => 'تجديد';

  @override
  String get keyDateNotice => 'إشعار';

  @override
  String get keyDatePayment => 'دفعة';

  @override
  String get keyDateEnd => 'انتهاء';

  @override
  String get disclaimer => 'يراجع عقدي العقود لتحديد المخاطر، وليس بديلًا عن استشارة قانونية مرخّصة.';

  @override
  String get errorTitle => 'تعذّر الإكمال';

  @override
  String get errorValidation => 'تحقق من الرسالة والملفات ثم حاول مرة أخرى';

  @override
  String get errorUnauthorized => 'يرجى تسجيل الدخول مرة أخرى';

  @override
  String get errorPlanLimit => 'وصلت إلى الحد الشهري لخطتك';

  @override
  String get errorNotFound => 'لم تعد هذه المحادثة موجودة';

  @override
  String get errorFileTooLarge => 'الملفات كبيرة جدًا للرسالة الواحدة';

  @override
  String get errorInvalidFileType => 'يُسمح فقط بملفات JPG وPNG وHEIC وPDF';

  @override
  String get errorRateLimited => 'الذكاء الاصطناعي مشغول الآن (حد الدقيقة في باقة Gemini المجانية). حاول بعد دقيقة';

  @override
  String get errorQuotaExhausted => 'انتهى حد الذكاء الاصطناعي المجاني لعقدي لهذا اليوم (باقة Gemini المجانية). يتجدد بعد بضع ساعات. حاول مرة أخرى حينها';

  @override
  String errorQuotaExhaustedAt(String time) {
    return 'انتهى حد الذكاء الاصطناعي المجاني لعقدي لهذا اليوم (باقة Gemini المجانية). يتجدد في $time. حاول مرة أخرى حينها';
  }

  @override
  String get errorInternal => 'حدث خطأ ما. حاول مرة أخرى';

  @override
  String get errorAiFailed => 'تعذّر على عقدي إكمال المراجعة. حاول مرة أخرى';

  @override
  String get errorNetwork => 'لا يوجد اتصال. تحقق من الإنترنت وحاول مرة أخرى';

  @override
  String get errorServiceUnavailable => 'الخادم قيد التشغيل. حاول مرة أخرى بعد لحظات';

  @override
  String get errorUnknown => 'حدث خطأ ما. حاول مرة أخرى';

  @override
  String get actionTryAgain => 'حاول مرة أخرى';

  @override
  String get actionUpgrade => 'ترقية';

  @override
  String get attachmentUnsupported => 'يُسمح فقط بملفات JPG وPNG وHEIC وPDF.';

  @override
  String attachmentTooMany(int count) {
    return 'يمكنك إرفاق $count ملفات كحد أقصى.';
  }

  @override
  String attachmentTooLarge(int size) {
    return 'يمكن أن يصل إجمالي المرفقات إلى $size ميجابايت.';
  }

  @override
  String get contractRequired => 'أرفق عقدًا (PDF أو صورة) للبدء';

  @override
  String get analysisContractRequired => 'لم تكتمل المراجعة. أرفق العقد مرة أخرى لبدء مراجعة جديدة.';

  @override
  String get removeAttachmentTooltip => 'إزالة الملف';

  @override
  String fileSizeKb(String size) {
    return '$size كيلوبايت';
  }

  @override
  String fileSizeMb(String size) {
    return '$size ميجابايت';
  }

  @override
  String get attachMenuTitle => 'إضافة ملف';

  @override
  String get attachFromCamera => 'التقاط صورة';

  @override
  String get attachFromDevice => 'اختيار من الجهاز';

  @override
  String get attachFromDrive => 'جوجل درايف';

  @override
  String get attachMenuCancel => 'إلغاء';

  @override
  String get exportPdf => 'تصدير PDF';

  @override
  String get exportPdfSaved => 'تم حفظ ملف PDF';

  @override
  String filesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ملف',
      many: '$count ملفًا',
      few: '$count ملفات',
      two: 'ملفان',
      one: 'ملف واحد',
      zero: 'لا توجد ملفات',
    );
    return '$_temp0';
  }

  @override
  String get attachmentPickerFailed => 'تعذّر فتح الكاميرا أو منتقي الملفات. تحقّق من الأذونات وحاول مرة أخرى';

  @override
  String get cameraPhotoAttached => 'تم إرفاق الصورة';

  @override
  String get takeAnotherPage => 'التقط صفحة أخرى';

  @override
  String get analysisWaitHint => 'قد يستغرق هذا بضع دقائق';

  @override
  String messageCharacterCount(int count, int max) {
    return '$count / $max';
  }

  @override
  String get messageTooLong => 'يمكن أن يصل نص الرسالة إلى 4000 حرف.';
}
