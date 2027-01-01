import 'dart:convert';

import 'package:flutter/foundation.dart';

/// What the website says about the versions of this app (see UpdateConfig.file):
///
///     {"riyad": {"latest": "1.4.0", "minimum": "1.3.0", "from": "2027-06-01"}}
///
/// [latest]: older ones are offered the update. [minimum]: older ones must update, from the day [from] on, or at once
/// when there is no such day. Only "latest" has to be there.
@immutable
class UpdateNotice {
  const UpdateNotice({required this.latest, this.minimum, this.from});

  final String latest;
  final String? minimum;
  final DateTime? from;

  /// Nothing when the file is broken or says nothing about [app]. A mistake in it never forces anyone: a day that is
  /// no day, or a minimum that no version reaches, leaves the friendly offer.
  static UpdateNotice? parse(String json, String app) {
    final Object? data;
    try {
      data = jsonDecode(json);
    } on FormatException {
      return null;
    }
    final entry = data is Map ? data[app] : null;
    if (entry is! Map) return null;
    final latest = entry['latest'], minimum = entry['minimum'], from = entry['from'];
    if (latest is! String || _numbers(latest) == null) return null;
    final day = from is String ? DateTime.tryParse(from) : null;
    final sound =
        minimum is String &&
        _numbers(minimum) != null &&
        compareVersions(minimum, latest) <= 0 &&
        (from == null || day != null);
    return UpdateNotice(latest: latest, minimum: sound ? minimum : null, from: sound ? day : null);
  }

  bool isNewerThan(String installed) => compareVersions(installed, latest) < 0;

  /// [installed] has to go, now or on a day to come.
  bool retires(String installed) => minimum != null && compareVersions(installed, minimum!) < 0;

  /// It has to go now.
  bool requires(String installed, DateTime now) => retires(installed) && (from == null || !now.isBefore(from!));

  /// Until it has to go, when that day is known and still to come.
  int? daysLeft(String installed, DateTime now) =>
      retires(installed) && from != null && now.isBefore(from!) ? (from!.difference(now).inHours / 24).ceil() : null;
}

List<int>? _numbers(String version) {
  final parts = [for (final part in version.split('.')) int.tryParse(part)];
  return parts.contains(null) ? null : parts.cast<int>();
}

/// By number, not by letter: 1.10.0 is newer than 1.9.0.
int compareVersions(String a, String b) {
  final x = _numbers(a) ?? const [], y = _numbers(b) ?? const [];
  for (var i = 0; i < x.length || i < y.length; i++) {
    final d = (i < x.length ? x[i] : 0).compareTo(i < y.length ? y[i] : 0);
    if (d != 0) return d;
  }
  return 0;
}
