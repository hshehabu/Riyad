import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riyad/core/config/app_config.dart';
import 'package:riyad/core/config/audio_hosts.dart';
import 'package:riyad/features/downloads/data/downloads_repository_impl.dart';
import 'package:riyad/features/lessons/domain/entities/lesson.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Prefs extends Fake implements SharedPreferencesWithCache {
  final lists = <String, List<String>>{};

  @override
  List<String>? getStringList(String key) => lists[key];

  @override
  Future<void> setStringList(String key, List<String> value) async => lists[key] = value;
}

/// Answers by host; a host that is not listed cannot be reached.
class _Net implements HttpClientAdapter {
  _Net(this.hosts);
  final Map<String, (int, String)> hosts;
  final asked = <String>[];

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? body, Future<void>? cancel) async {
    asked.add(options.uri.host);
    final (status, text) = hosts[options.uri.host] ?? (throw const SocketException('offline'));
    return ResponseBody.fromString(
      text,
      status,
      headers: {
        'content-length': ['${text.length}'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  const site = 'basmah-org.vercel.app';
  List<String> addresses(AudioHosts h) => [for (final u in h.urisFor('x/001.mp3')) '$u'];
  final builtIn = '${AudioConfig.baseUrl}x/001.mp3';

  test('uses the list from the website, remembers it, and keeps the built-in address last', () async {
    final prefs = _Prefs();
    final net = _Net({
      site: (200, '{"other": ["https://no/"], "${AudioConfig.hostsKey}": ["https://new/a/", "https://backup/b/"]}'),
    });
    final hosts = AudioHosts(prefs, dio: Dio()..httpClientAdapter = net);
    expect(addresses(hosts), [builtIn]);
    await hosts.refresh();
    const listed = ['https://new/a/x/001.mp3', 'https://backup/b/x/001.mp3'];
    expect(addresses(hosts), [...listed, builtIn]);
    // Next start, the website is down.
    final later = AudioHosts(prefs, dio: Dio()..httpClientAdapter = _Net({}));
    await later.refresh();
    expect(addresses(later), [...listed, builtIn]);
  });

  test('a list that already has the built-in address does not repeat it', () {
    final hosts = AudioHosts(_Prefs()..lists['audio.hosts.v1'] = [AudioConfig.baseUrl, 'https://backup/']);
    expect(addresses(hosts), [builtIn, 'https://backup/x/001.mp3']);
  });

  test('a broken or foreign file is ignored', () {
    const key = AudioConfig.hostsKey;
    for (final bad in [
      '',
      '<html>',
      '[]',
      '{}',
      '{"$key": "https://a/"}',
      '{"$key": ["http://a/", "https://a", "/a/", 3]}',
    ]) {
      expect(AudioHosts.parse(bad), isEmpty, reason: bad);
    }
  });

  test('a download moves on to the next address when one refuses', () async {
    final dir = Directory.systemTemp.createTempSync('hosts');
    addTearDown(() => dir.deleteSync(recursive: true));
    final net = _Net({'full': (429, 'limit'), 'backup': (200, 'audio')});
    final repo = DownloadsRepositoryImpl(
      urisFor: (f) => [
        for (final h in ['down', 'full', 'backup', 'spare']) Uri.parse('https://$h/$f'),
      ],
      dio: Dio()..httpClientAdapter = net,
      homes: () async => [dir],
      lessons: () async => const [],
    );
    const lesson = Lesson(
      number: 5,
      audioFile: '5.mp4',
      duration: Duration(minutes: 1),
      sizeBytes: 5,
      startPage: 9,
      startPageVerified: false,
      babs: [1],
    );
    final path = await repo.download(lesson, onProgress: (_) {}).done;
    expect(File(path).readAsStringSync(), 'audio');
    expect(net.asked, ['down', 'full', 'backup']);
  });
}
