import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../storage/preferences_provider.dart';
import 'app_config.dart';

final audioHostsProvider = Provider((ref) => AudioHosts(ref.watch(preferencesProvider)));

/// Where the lessons can be fetched from, best address first.
///
/// The list comes from [AudioConfig.hostsFile]. The last one received is remembered, and the
/// address built into the app always stays as the last resort, so a missing or broken file
/// never stops the audio.
class AudioHosts {
  AudioHosts(this._prefs, {Dio? dio})
    : _dio =
          dio ??
          Dio(BaseOptions(connectTimeout: const Duration(seconds: 15), receiveTimeout: const Duration(seconds: 15)));

  static const _key = 'audio.hosts.v1';
  static const _checkedKey = 'audio.hosts.checked.v1';

  final SharedPreferencesWithCache _prefs;
  final Dio _dio;

  /// Every address of [file], in the order to try them.
  List<Uri> urisFor(String file) => [
    for (final base in {if (!AudioConfig.isOverridden) ...?_prefs.getStringList(_key), AudioConfig.baseUrl})
      Uri.parse(base).resolve(file),
  ];

  /// [refresh], but not at every start of the app: the list hardly ever changes, and the website has its
  /// limits too. When a lesson cannot be loaded, [refresh] itself is asked at once.
  Future<void> refreshAtStart() async {
    final now = DateTime.now().millisecondsSinceEpoch, last = _prefs.getInt(_checkedKey) ?? 0;
    if ((now - last).abs() < const Duration(hours: 12).inMilliseconds) return;
    if (await refresh()) await _prefs.setInt(_checkedKey, now);
  }

  /// Fetch the current list; whether it came. Offline or unreadable: the remembered one stays.
  Future<bool> refresh() async {
    try {
      final response = await _dio.get<String>(
        AudioConfig.hostsFile,
        options: Options(responseType: ResponseType.plain),
      );
      final hosts = parse(response.data ?? '');
      if (hosts.isNotEmpty) await _prefs.setStringList(_key, hosts);
      return hosts.isNotEmpty;
    } on Exception {
      return false; // next time
    }
  }

  /// This app's usable addresses in the file: https folders only.
  static List<String> parse(String json) {
    final Object? data;
    try {
      data = jsonDecode(json);
    } on FormatException {
      return const [];
    }
    final list = data is Map ? data[AudioConfig.hostsKey] : null;
    if (list is! List) return const [];
    return [
      for (final address in list.whereType<String>())
        if (Uri.tryParse(address) case Uri(scheme: 'https', :final host) when host.isNotEmpty && address.endsWith('/'))
          address,
    ];
  }
}
