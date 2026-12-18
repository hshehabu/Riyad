import '../../domain/entities/kitab.dart';
import '../../domain/entities/lesson.dart';

/// {"n":1,"firstBab":84,"title":"كتاب الأدب","page":219}
Kitab kitabFromJson(Map<String, dynamic> j) => Kitab(
  number: j['n'] as int,
  title: j['title'] as String,
  firstBab: j['firstBab'] as int,
  startPage: (j['page'] as int?) ?? 1,
);

/// lessons.json row -> [Lesson]. Format: ../tools/build-app-data.js
/// {"n":243,"file":"243.mp4","dur":2720,"bytes":6439381,"page":324,"from":324,"to":326,"pageVerified":true,"babs":[205],"bab":"الوتر"}
/// and, where there are any: "more":["name of the next bab"], "line":[0.41,0.44]
Lesson lessonFromJson(Map<String, dynamic> j) => Lesson(
  number: j['n'] as int,
  audioFile: j['file'] as String,
  duration: Duration(seconds: j['dur'] as int),
  sizeBytes: j['bytes'] as int,
  startPage: (j['page'] as int?) ?? 1,
  firstPage: j['from'] as int?,
  lastPage: j['to'] as int?,
  startPageVerified: j['pageVerified'] as bool? ?? false,
  babs: (j['babs'] as List? ?? const []).cast<int>(),
  babName: j['bab'] as String?,
  moreBabs: (j['more'] as List? ?? const []).cast<String>(),
  startLine: switch (j['line']) {
    [final num top, final num bottom] => (top: top.toDouble(), bottom: bottom.toDouble()),
    _ => null,
  },
);
