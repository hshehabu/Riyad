/// The Amharic clock: it begins at sunrise, so 4 in the afternoon is 10:00 ከሰዓት.
abstract final class EthiopianTime {
  /// 1 to 12, for an hour of the day from 0 to 23.
  static int hour(int hour) => (hour + 5) % 12 + 1;

  static String period(int hour) => switch (hour) {
    < 6 => 'ሌሊት',
    < 12 => 'ጠዋት',
    < 18 => 'ከሰዓት',
    _ => 'ማታ',
  };

  /// "10:05 ከሰዓት", from minutes after midnight.
  static String format(int minutes) {
    final h = minutes ~/ 60;
    return '${hour(h)}:${'${minutes % 60}'.padLeft(2, '0')} ${period(h)}';
  }
}
