// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class AppLocalizationsAr extends AppLocalizations {
  AppLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String get appTitle => 'رياض الصالحين';

  @override
  String get teacher => 'الشيخ محمد زين بن آدم الحبشي';

  @override
  String get lessons => 'الدروس';

  @override
  String lessonN(int n) {
    return 'الدرس $n';
  }

  @override
  String pageN(int page) {
    return 'صفحة $page';
  }

  @override
  String babN(int n) {
    return 'باب $n';
  }

  @override
  String get introduction => 'المقدمة';

  @override
  String get continueListening => 'متابعة الاستماع';

  @override
  String get searchHint => 'رقم الدرس أو الصفحة';

  @override
  String get noResults => 'لا توجد دروس';

  @override
  String resultsCount(int n) {
    return '$n نتيجة';
  }

  @override
  String completedCount(int done, int total) {
    return 'استمعت إلى $done من $total';
  }

  @override
  String minutes(int m) {
    return '$m دقيقة';
  }

  @override
  String get download => 'تحميل';

  @override
  String get downloaded => 'تم التحميل';

  @override
  String get deleteDownload => 'حذف';

  @override
  String deleteDownloadQuestion(String mb) {
    return 'حذف الصوت المحمّل ($mb م.ب)؟ يمكنك الاستماع عبر الإنترنت.';
  }

  @override
  String get downloadFailed => 'فشل التحميل. تحقق من الاتصال.';

  @override
  String get playbackFailed =>
      'تعذر تشغيل هذا الدرس. تحقق من الاتصال أو قم بتحميله.';

  @override
  String get retry => 'إعادة المحاولة';

  @override
  String get repeatOff => 'بدون تكرار';

  @override
  String get repeatAll => 'تكرار الكل';

  @override
  String get repeatOne => 'تكرار الدرس';

  @override
  String get fullKitab => 'الكتاب كاملًا';

  @override
  String get speed => 'السرعة';

  @override
  String get previousLesson => 'الدرس السابق';

  @override
  String get nextLesson => 'الدرس التالي';

  @override
  String get back10 => 'رجوع 10 ثوانٍ';

  @override
  String get forward10 => 'تقديم 10 ثوانٍ';

  @override
  String get settings => 'الإعدادات';

  @override
  String get language => 'اللغة';

  @override
  String get appearance => 'المظهر';

  @override
  String get themeSystem => 'تلقائي';

  @override
  String get themeLight => 'فاتح';

  @override
  String get themeSepia => 'ورقي';

  @override
  String get themeDark => 'داكن';

  @override
  String megabytes(String mb) {
    return '$mb م.ب';
  }

  @override
  String storageUsed(String mb) {
    return 'التحميلات: $mb م.ب';
  }

  @override
  String get modeAudio => 'صوت';

  @override
  String get modeKitab => 'كتاب';

  @override
  String lessonsInKitab(int n) {
    return 'الدروس: $n';
  }

  @override
  String get notTaughtYet => 'قريبًا';

  @override
  String get nowPlaying => 'قيد الاستماع';

  @override
  String get paused => 'متوقف';

  @override
  String kitabN(int n) {
    return 'الكتاب $n';
  }

  @override
  String get downloads => 'التحميلات';

  @override
  String get downloadAll => 'تحميل الكل';

  @override
  String downloadSize(String got, String size) {
    return '$got من $size م.ب';
  }

  @override
  String get pauseDownload => 'إيقاف مؤقت';

  @override
  String get resumeDownload => 'استئناف';

  @override
  String get downloading => 'جارٍ التحميل';

  @override
  String get downloadPaused => 'التحميل متوقف';

  @override
  String get lessonExplains => 'الدرس الذي يشرح هذه الصفحة';

  @override
  String get stepByStep => 'خطوة بخطوة';

  @override
  String get stepByStepHelp => 'تُفتح الدروس بالترتيب';

  @override
  String get dailyReminder => 'التذكير';

  @override
  String get notificationsOff =>
      'الإشعارات متوقفة لهذا التطبيق. فعّلها من إعدادات الهاتف.';

  @override
  String get reminderTitle => 'حان وقت درسك';

  @override
  String reminderNext(int n) {
    return 'الدرس $n في انتظارك';
  }

  @override
  String get upNext => 'الدرس التالي';

  @override
  String finishFirst(int n) {
    return 'أكمل الدرس $n أولًا';
  }

  @override
  String get finishThisFirst => 'يُفتح الدرس التالي بعد إتمام هذا الدرس';

  @override
  String get everyDay => 'كل يوم';

  @override
  String get phoneStorage => 'الهاتف';

  @override
  String get memoryCard => 'بطاقة الذاكرة';

  @override
  String freeSpace(String gb) {
    return '$gb غ.ب متاحة';
  }

  @override
  String get stopDownload => 'إيقاف التنزيل';

  @override
  String nextUp(int n) {
    return 'التالي: الدرس $n';
  }

  @override
  String get openFullKitab => 'افتح الكتاب كاملًا';

  @override
  String get withKitab => 'مع الكتاب';

  @override
  String get audioOnly => 'صوت فقط';

  @override
  String get bookmarks => 'العلامات';

  @override
  String get addBookmark => 'ضع علامة';

  @override
  String get bookmarkSaved => 'حُفظت العلامة';

  @override
  String get noBookmarks => 'لا توجد علامات';

  @override
  String get deleteBookmark => 'احذف العلامة';

  @override
  String get bookmarkDeleted => 'حُذفت العلامة';

  @override
  String get undo => 'تراجع';

  @override
  String get updateOffered => 'يتوفر إصدار جديد';

  @override
  String get updateNow => 'تحديث';

  @override
  String get updateDownloading => 'جارٍ تنزيل الإصدار الجديد';

  @override
  String get updateReady => 'الإصدار الجديد جاهز';

  @override
  String get updateRestart => 'إعادة التشغيل';

  @override
  String updateDaysLeft(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'بقي $n يومًا للتحديث',
      few: 'بقيت $n أيام للتحديث',
      two: 'بقي يومان للتحديث',
      one: 'بقي يوم واحد للتحديث',
    );
    return '$_temp0';
  }

  @override
  String get updateRequired => 'حدِّث التطبيق للمتابعة';

  @override
  String get updateKeeps => 'يبقى تقدمك ودروسك المنزَّلة كما هي.';

  @override
  String get whatsNew => 'ما الجديد؟';

  @override
  String get newSaved =>
      'ما تستمع إليه يُحفظ في هاتفك لتسمعه لاحقًا بلا إنترنت';

  @override
  String get newStop => 'إيقاف التنزيل يعمل فورًا';

  @override
  String get newUpdates => 'يخبرك التطبيق هنا عند صدور إصدار جديد';

  @override
  String get understood => 'حسنًا';
}
