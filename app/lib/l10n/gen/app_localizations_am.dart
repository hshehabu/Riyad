// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Amharic (`am`).
class AppLocalizationsAm extends AppLocalizations {
  AppLocalizationsAm([String locale = 'am']) : super(locale);

  @override
  String get appTitle => 'رياض الصالحين';

  @override
  String get teacher => 'ሸይኽ ሙሐመድ ዘይን ኣደም';

  @override
  String get lessons => 'ክፍሎች';

  @override
  String lessonN(int n) {
    return 'ክፍል $n';
  }

  @override
  String pageN(int page) {
    return 'ገጽ $page';
  }

  @override
  String babN(int n) {
    return 'ባብ $n';
  }

  @override
  String get introduction => 'መግቢያ';

  @override
  String get continueListening => 'ማዳመጥ ይቀጥሉ';

  @override
  String get searchHint => 'የክፍል ወይም የገጽ ቁጥር ይፈልጉ';

  @override
  String get noResults => 'ምንም ክፍል አልተገኘም';

  @override
  String resultsCount(int n) {
    return '$n ተገኝቷል';
  }

  @override
  String completedCount(int done, int total) {
    return '$done/$total ተደምጧል';
  }

  @override
  String minutes(int m) {
    return '$m ደቂቃ';
  }

  @override
  String get download => 'አውርድ';

  @override
  String get downloaded => 'ወርዷል';

  @override
  String get deleteDownload => 'ሰርዝ';

  @override
  String deleteDownloadQuestion(String mb) {
    return 'የወረደውን ድምፅ ($mb ሜ.ባ) ይሰርዙ? አሁንም በኢንተርኔት ማዳመጥ ይችላሉ።';
  }

  @override
  String get downloadFailed => 'ማውረድ አልተሳካም። ግንኙነትዎን ያረጋግጡ።';

  @override
  String get playbackFailed => 'ይህን ክፍል ማጫወት አልተቻለም። ግንኙነትዎን ያረጋግጡ ወይም ያውርዱት።';

  @override
  String get retry => 'እንደገና ሞክር';

  @override
  String get repeatOff => 'መድገም ጠፍቷል';

  @override
  String get repeatAll => 'ሁሉንም ድገም';

  @override
  String get repeatOne => 'ይህን ክፍል ድገም';

  @override
  String get fullKitab => 'ሙሉ ኪታቡ';

  @override
  String get speed => 'ፍጥነት';

  @override
  String get previousLesson => 'ያለፈው ክፍል';

  @override
  String get nextLesson => 'ቀጣይ ክፍል';

  @override
  String get back10 => '10 ሰከንድ ወደኋላ';

  @override
  String get forward10 => '10 ሰከንድ ወደፊት';

  @override
  String get settings => 'ማስተካከያ';

  @override
  String get language => 'ቋንቋ';

  @override
  String get appearance => 'ገጽታ';

  @override
  String get themeSystem => 'ራስ-ሰር';

  @override
  String get themeLight => 'ብሩህ';

  @override
  String get themeSepia => 'ወረቀት';

  @override
  String get themeDark => 'ጨለማ';

  @override
  String megabytes(String mb) {
    return '$mb ሜ.ባ';
  }

  @override
  String storageUsed(String mb) {
    return 'የወረዱ፦ $mb ሜ.ባ';
  }

  @override
  String get modeAudio => 'ድምፅ';

  @override
  String get modeKitab => 'ኪታብ';

  @override
  String lessonsInKitab(int n) {
    return '$n ክፍሎች';
  }

  @override
  String get notTaughtYet => 'በቅርቡ';

  @override
  String get nowPlaying => 'እየተደመጠ ነው';

  @override
  String get paused => 'ቆሟል';

  @override
  String kitabN(int n) {
    return 'ኪታብ $n';
  }

  @override
  String get downloads => 'የወረዱ';

  @override
  String get downloadAll => 'ሁሉንም አውርድ';

  @override
  String downloadSize(String got, String size) {
    return '$got/$size ሜ.ባ';
  }

  @override
  String get pauseDownload => 'ለጊዜው አቁም';

  @override
  String get resumeDownload => 'ቀጥል';

  @override
  String get downloading => 'እየወረደ ነው';

  @override
  String get downloadPaused => 'ማውረዱ ቆሟል';

  @override
  String get lessonExplains => 'ይህን ገጽ የሚያብራራው ክፍል';

  @override
  String get stepByStep => 'ደረጃ በደረጃ';

  @override
  String get stepByStepHelp => 'ክፍሎች በቅደም ተከተል ይከፈታሉ';

  @override
  String get dailyReminder => 'ማስታወሻ';

  @override
  String get notificationsOff =>
      'ለዚህ መተግበሪያ ማሳወቂያ ተዘግቷል። በስልኩ ቅንብሮች ውስጥ ይክፈቱት።';

  @override
  String get reminderTitle => 'የትምህርት ሰዓት ደርሷል';

  @override
  String reminderNext(int n) {
    return 'ክፍል $n ይጠብቅዎታል';
  }

  @override
  String get upNext => 'ቀጣዩ ክፍል';

  @override
  String finishFirst(int n) {
    return 'መጀመሪያ ክፍል $n ይጨርሱ';
  }

  @override
  String get finishThisFirst => 'ቀጣዩ ክፍል የሚከፈተው ይህን ሲጨርሱ ነው';

  @override
  String get everyDay => 'በየቀኑ';

  @override
  String get phoneStorage => 'ስልክ';

  @override
  String get memoryCard => 'ሚሞሪ ካርድ';

  @override
  String freeSpace(String gb) {
    return '$gb ጊባ ነጻ';
  }

  @override
  String get stopDownload => 'ማውረዱን አቁም';

  @override
  String nextUp(int n) {
    return 'ቀጣይ፦ ክፍል $n';
  }

  @override
  String get openFullKitab => 'ሙሉ ኪታቡን ክፈት';

  @override
  String get withKitab => 'ከኪታቡ ጋር';

  @override
  String get audioOnly => 'ድምፅ ብቻ';

  @override
  String get bookmarks => 'ዕልባቶች';

  @override
  String get addBookmark => 'ዕልባት አድርግ';

  @override
  String get bookmarkSaved => 'ዕልባት ተቀምጧል';

  @override
  String get noBookmarks => 'ዕልባት የለም';

  @override
  String get deleteBookmark => 'ዕልባቱን ሰርዝ';

  @override
  String get bookmarkDeleted => 'ዕልባቱ ተሰርዟል';

  @override
  String get undo => 'መልስ';

  @override
  String get updateOffered => 'አዲስ እትም ወጥቷል';

  @override
  String get updateNow => 'አዘምን';

  @override
  String get updateDownloading => 'አዲሱ እትም እየወረደ ነው';

  @override
  String get updateReady => 'አዲሱ እትም ዝግጁ ነው';

  @override
  String get updateRestart => 'እንደገና ክፈት';

  @override
  String updateDaysLeft(int n) {
    return 'ለማዘመን $n ቀን ቀርቷል';
  }

  @override
  String get updateRequired => 'ለመቀጠል መተግበሪያውን ያዘምኑ';

  @override
  String get updateKeeps => 'የደረሱበት ቦታና የወረዱት ክፍሎች አይጠፉም።';

  @override
  String get whatsNew => 'ምን አዲስ ነገር አለ?';

  @override
  String get newSaved => 'የሚያዳምጡት ክፍል በስልክዎ ላይ ይቀመጣል፤ በኋላ ያለ ኢንተርኔት ያዳምጡታል';

  @override
  String get newStop => 'ማውረድ ሲያቆሙ ወዲያውኑ ይቆማል';

  @override
  String get newUpdates => 'አዲስ እትም ሲወጣ እዚሁ ይነገርዎታል';

  @override
  String get understood => 'እሺ';
}
