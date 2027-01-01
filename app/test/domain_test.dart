import 'package:flutter_test/flutter_test.dart';
import 'package:riyad/core/utils/format.dart';
import 'package:riyad/features/lessons/data/models/lesson_mapper.dart';
import 'package:riyad/features/lessons/domain/entities/kitab.dart';
import 'package:riyad/features/lessons/domain/entities/lesson.dart';
import 'package:riyad/features/lessons/domain/usecases/adjacent_lesson.dart';
import 'package:riyad/features/lessons/domain/usecases/group_lessons.dart';
import 'package:riyad/features/lessons/domain/usecases/search_lessons.dart';
import 'package:riyad/features/player/domain/usecases/build_audio_track.dart';
import 'package:riyad/features/progress/domain/entities/listening_progress.dart';
import 'package:riyad/features/progress/domain/usecases/record_position.dart';

Lesson lesson(int n, int page, {int minutes = 45}) => Lesson(
  number: n,
  audioFile: '${n.toString().padLeft(3, '0')}.mp4',
  duration: Duration(minutes: minutes),
  sizeBytes: 1,
  startPage: page,
  startPageVerified: false,
  babs: [n],
);

void main() {
  final lessons = [lesson(1, 5), lesson(2, 9), lesson(10, 23), lesson(11, 23), lesson(12, 26)];

  group('lessonFromJson', () {
    test('reads the catalogue format', () {
      final l = lessonFromJson({
        'n': 243,
        'file': '243.mp4',
        'dur': 2720,
        'bytes': 6439381,
        'page': 324,
        'pageVerified': true,
        'babs': [205],
        'bab': 'الوتر',
      });
      expect(l.number, 243);
      expect(l.duration, const Duration(minutes: 45, seconds: 20));
      expect(l.startPage, 324);
      expect(l.startPageVerified, isTrue);
      expect(l.isIntroduction, isFalse);
    });

    test('introduction has no bab', () {
      final l = lessonFromJson({'n': 1, 'file': '001.mp4', 'dur': 60, 'bytes': 1, 'page': 5, 'babs': [], 'bab': null});
      expect(l.isIntroduction, isTrue);
    });
    test('the babs that begin inside the lesson, and the line where it starts', () {
      final row = {
        'n': 310,
        'file': '310.mp4',
        'dur': 60,
        'bytes': 1,
        'page': 424,
        'babs': [254, 255],
        'bab': 'x',
      };
      final l = lessonFromJson({
        ...row,
        'more': ['سماع الغيبة'],
        'line': [0.4, 0.43],
      });
      expect(l.moreBabs, ['سماع الغيبة']);
      expect(l.startLine, (top: 0.4, bottom: 0.43));
      expect(lessonFromJson(row).startLine, isNull);
    });
  });

  group('SearchLessons', () {
    const search = SearchLessons();
    test('empty or non-numeric query returns everything', () {
      expect(search(lessons, ''), lessons);
      expect(search(lessons, 'abc'), lessons);
    });
    test('lesson number prefix', () {
      expect(search(lessons, '1').map((l) => l.number), [1, 10, 11, 12]);
    });
    test('page with lessons starting on it', () {
      expect(search(lessons, '23').map((l) => l.number), containsAll([10, 11]));
    });
    test('page with no lesson starting returns the lesson teaching it', () {
      expect(search(lessons, '24').map((l) => l.number), [11]);
    });
  });

  test('AdjacentLesson stops at both ends', () {
    const adjacent = AdjacentLesson();
    expect(adjacent(lessons, lessons.first, -1), isNull);
    expect(adjacent(lessons, lessons.first, 1)?.number, 2);
    expect(adjacent(lessons, lessons.last, 1), isNull);
  });

  group('progress', () {
    const record = RecordPosition();
    const resume = ResumePosition();
    const total = Duration(minutes: 40);

    test('records position without completing early', () {
      final p = record(const ListeningProgress(), 7, const Duration(minutes: 10), total);
      expect(p.positionOf(7), const Duration(minutes: 10));
      expect(p.completed, isEmpty);
    });
    test('finished with less than two minutes left, however long it is', () {
      for (final total in const [Duration(minutes: 22), total, Duration(minutes: 74)]) {
        bool finished(Duration left) => record(const ListeningProgress(), 7, total - left, total).completed.contains(7);
        expect(finished(const Duration(minutes: 3)), isFalse);
        expect(finished(const Duration(minutes: 2)), isFalse);
        expect(finished(const Duration(minutes: 1, seconds: 59)), isTrue);
        expect(finished(Duration.zero), isTrue);
      }
      // One finished by the older rule stays so.
      final p = record(const ListeningProgress(completed: {7}), 7, const Duration(minutes: 5), total);
      expect(p.completed, {7});
    });
    test('resumes where stopped, restarts a finished lesson', () {
      final mid = record(const ListeningProgress(), 7, const Duration(minutes: 10), total);
      expect(resume(mid, 7, total), const Duration(minutes: 10));
      final end = record(const ListeningProgress(), 7, total - const Duration(seconds: 5), total);
      expect(resume(end, 7, total), Duration.zero);
    });
  });

  group('player', () {
    test('a track carries what the lock screen shows', () {
      final track = const BuildAudioTrack()(
        lesson(7, 1),
        Uri.file('/data/lessons/1.mp4'),
        title: 'Lesson 7',
        teacher: 'Sheikh',
      );
      expect((track.id, track.title, track.subtitle), ('7', 'Lesson 7', 'Sheikh'));
    });
    test('SeekTarget clamps to the lesson', () {
      const seek = SeekTarget();
      const total = Duration(minutes: 40);
      expect(seek(const Duration(seconds: 5), const Duration(seconds: -10), total), Duration.zero);
      expect(seek(const Duration(minutes: 39, seconds: 55), const Duration(seconds: 10), total), total);
    });
  });

  test('formatDuration', () {
    expect(formatDuration(const Duration(minutes: 5, seconds: 9)), '05:09');
    expect(formatDuration(const Duration(hours: 1, minutes: 5, seconds: 9)), '1:05:09');
  });

  group('kutub', () {
    const kutub = [
      Kitab(number: 0, title: 'opening', firstBab: 1, startPage: 9),
      Kitab(number: 1, title: 'adab', firstBab: 84, startPage: 219),
      Kitab(number: 2, title: 'food', firstBab: 100, startPage: 235),
    ];
    Lesson inBab(int n, List<int> babs) => Lesson(
      number: n,
      audioFile: '',
      duration: const Duration(minutes: 40),
      sizeBytes: 1,
      startPage: 1,
      startPageVerified: false,
      babs: babs,
      babName: 'b${babs.firstOrNull}',
    );

    test('each lesson goes to the book of its first bab; intro to the first book', () {
      final books = const GroupByKitab()(kutub, [
        inBab(1, []),
        inBab(2, [1]),
        inBab(3, [83, 84]),
        inBab(4, [84]),
      ]);
      expect(books.map((b) => b.lessons.map((l) => l.number).toList()).toList(), [
        [1, 2, 3],
        [4],
        <int>[],
      ]);
    });

    test('runs of lessons by bab', () {
      final groups = const GroupByBab()([
        inBab(1, []),
        inBab(2, [1]),
        inBab(3, [1]),
        inBab(4, [2]),
      ]);
      expect(groups.map((g) => g.bab).toList(), [null, 1, 2]);
      expect(groups[1].lessons.map((l) => l.number).toList(), [2, 3]);
    });
  });
}
