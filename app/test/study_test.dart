import 'package:flutter_test/flutter_test.dart';
import 'package:riyad/features/lessons/domain/entities/lesson.dart';
import 'package:riyad/features/progress/domain/entities/listening_progress.dart';
import 'package:riyad/features/study/domain/step_by_step.dart';

void main() {
  final all = [
    for (var n = 1; n <= 4; n++)
      Lesson(
        number: n,
        audioFile: '$n.mp4',
        duration: const Duration(minutes: 40),
        sizeBytes: 1,
        startPage: n,
        startPageVerified: false,
        babs: [n],
      ),
  ];
  Lesson at(int n) => all[n - 1];
  const steps = StepByStep();
  const next = NextLesson();

  test('step by step: the first is open, the rest wait for the one before', () {
    const fresh = ListeningProgress();
    expect(steps.blocker(all, at(1), fresh), isNull);
    expect(steps.blocker(all, at(2), fresh), at(1));
    final one = ListeningProgress(completed: {1});
    expect(steps.blocker(all, at(2), one), isNull);
    expect(steps.blocker(all, at(3), one), at(2));
  });

  test('step by step never closes what was finished, started or last opened', () {
    final progress = ListeningProgress(completed: {4}, positions: {3: const Duration(minutes: 5)}, lastLesson: 2);
    expect(steps.blocker(all, at(2), progress), isNull);
    expect(steps.blocker(all, at(3), progress), isNull);
    expect(steps.blocker(all, at(4), progress), isNull);
  });

  test('the lesson to study: the one in hand, then the one after, then the first unheard', () {
    expect(next(all, const ListeningProgress()), at(1));
    expect(next(all, const ListeningProgress(lastLesson: 3)), at(3));
    expect(next(all, ListeningProgress(lastLesson: 3, completed: {3})), at(4));
    expect(next(all, ListeningProgress(lastLesson: 4, completed: {1, 4})), at(2));
    expect(next(all, ListeningProgress(lastLesson: 4, completed: {1, 2, 3, 4})), at(4));
  });
}
