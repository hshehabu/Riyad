// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'رياض الصالحين';

  @override
  String get teacher => 'Sheikh Muhammed Zain Adam';

  @override
  String get lessons => 'Lessons';

  @override
  String lessonN(int n) {
    return 'Lesson $n';
  }

  @override
  String pageN(int page) {
    return 'Page $page';
  }

  @override
  String babN(int n) {
    return 'Bab $n';
  }

  @override
  String get introduction => 'Introduction';

  @override
  String get continueListening => 'Continue listening';

  @override
  String get searchHint => 'Lesson or page number';

  @override
  String get noResults => 'No lessons found';

  @override
  String resultsCount(int n) {
    return '$n found';
  }

  @override
  String completedCount(int done, int total) {
    return 'Listened to $done of $total';
  }

  @override
  String minutes(int m) {
    return '$m min';
  }

  @override
  String get download => 'Download';

  @override
  String get downloaded => 'Downloaded';

  @override
  String get deleteDownload => 'Delete';

  @override
  String deleteDownloadQuestion(String mb) {
    return 'Delete the downloaded audio ($mb MB)? You can still stream it.';
  }

  @override
  String get downloadFailed => 'Download failed. Check your connection.';

  @override
  String get playbackFailed =>
      'Could not play this lesson. Check your connection or download it.';

  @override
  String get retry => 'Retry';

  @override
  String get repeatOff => 'Repeat off';

  @override
  String get repeatAll => 'Repeat all';

  @override
  String get repeatOne => 'Repeat this lesson';

  @override
  String get fullKitab => 'Full kitab';

  @override
  String get speed => 'Speed';

  @override
  String get previousLesson => 'Previous lesson';

  @override
  String get nextLesson => 'Next lesson';

  @override
  String get back10 => 'Back 10 seconds';

  @override
  String get forward10 => 'Forward 10 seconds';

  @override
  String get settings => 'Settings';

  @override
  String get language => 'Language';

  @override
  String get appearance => 'Appearance';

  @override
  String get themeSystem => 'Auto';

  @override
  String get themeLight => 'Light';

  @override
  String get themeSepia => 'Paper';

  @override
  String get themeDark => 'Dark';

  @override
  String megabytes(String mb) {
    return '$mb MB';
  }

  @override
  String storageUsed(String mb) {
    return 'Downloads: $mb MB';
  }

  @override
  String get modeAudio => 'Audio';

  @override
  String get modeKitab => 'Kitab';

  @override
  String lessonsInKitab(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n lessons',
      one: '1 lesson',
    );
    return '$_temp0';
  }

  @override
  String get notTaughtYet => 'Coming soon';

  @override
  String get nowPlaying => 'Now playing';

  @override
  String get paused => 'Paused';

  @override
  String kitabN(int n) {
    return 'Book $n';
  }

  @override
  String get downloads => 'Downloads';

  @override
  String get downloadAll => 'Download all';

  @override
  String downloadSize(String got, String size) {
    return '$got of $size MB';
  }

  @override
  String get pauseDownload => 'Pause';

  @override
  String get resumeDownload => 'Resume';

  @override
  String get downloading => 'Downloading';

  @override
  String get downloadPaused => 'Download paused';

  @override
  String get lessonExplains => 'The lesson that explains this page';

  @override
  String get stepByStep => 'Step by step';

  @override
  String get stepByStepHelp => 'Lessons open in order';

  @override
  String get dailyReminder => 'Reminder';

  @override
  String get notificationsOff =>
      'Notifications are off for this app. Turn them on in the phone\'s settings.';

  @override
  String get reminderTitle => 'Time for your lesson';

  @override
  String reminderNext(int n) {
    return 'Lesson $n is waiting for you';
  }

  @override
  String get upNext => 'Up next';

  @override
  String finishFirst(int n) {
    return 'Finish lesson $n first';
  }

  @override
  String get finishThisFirst =>
      'The next lesson opens when you finish this one';

  @override
  String get everyDay => 'Every day';

  @override
  String get phoneStorage => 'Phone';

  @override
  String get memoryCard => 'Memory card';

  @override
  String freeSpace(String gb) {
    return '$gb GB free';
  }

  @override
  String get stopDownload => 'Stop download';

  @override
  String nextUp(int n) {
    return 'Next: lesson $n';
  }

  @override
  String get openFullKitab => 'Open the full kitab';

  @override
  String get withKitab => 'With the kitab';

  @override
  String get audioOnly => 'Audio only';

  @override
  String get bookmarks => 'Bookmarks';

  @override
  String get addBookmark => 'Bookmark';

  @override
  String get bookmarkSaved => 'Bookmark saved';

  @override
  String get noBookmarks => 'No bookmarks';

  @override
  String get deleteBookmark => 'Delete bookmark';

  @override
  String get bookmarkDeleted => 'Bookmark deleted';

  @override
  String get undo => 'Undo';

  @override
  String get updateOffered => 'A new version is ready';

  @override
  String get updateNow => 'Update';

  @override
  String get updateDownloading => 'Downloading the new version';

  @override
  String get updateReady => 'The new version is downloaded';

  @override
  String get updateRestart => 'Restart';

  @override
  String updateDaysLeft(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n days left to update',
      one: '1 day left to update',
    );
    return '$_temp0';
  }

  @override
  String get updateRequired => 'Update the app to continue';

  @override
  String get updateKeeps => 'Your progress and downloaded lessons stay.';

  @override
  String get whatsNew => 'What\'s new';

  @override
  String get newSaved =>
      'What you listen to is saved on your phone, to hear again without internet';

  @override
  String get newStop => 'Stopping a download works at once';

  @override
  String get newUpdates => 'You are told here when a new version is out';

  @override
  String get understood => 'OK';
}
