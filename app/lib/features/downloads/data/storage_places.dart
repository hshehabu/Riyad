import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import '../../../core/config/app_config.dart';

/// Somewhere the phone lets this app keep files that the student can see too.
class StoragePlace {
  const StoragePlace({required this.path, required this.isCard, required this.freeBytes});

  final String path;
  final bool isCard;
  final int freeBytes;

  Directory get folder => Directory('$path/${ContentConfig.folder}');
}

/// The phone's own storage first, then a memory card. Android gives each app its folder in
/// `Android/media`: no permission to ask for, seen in the file manager, and as fast as before.
class StoragePlaces {
  const StoragePlaces();

  static const _channel = MethodChannel('dars/storage'); // MainActivity.kt

  Future<List<StoragePlace>> call() async {
    try {
      return [
        for (final m in await _channel.invokeListMethod<Map<Object?, Object?>>('places') ?? const [])
          StoragePlace(path: m['path']! as String, isCard: m['card']! as bool, freeBytes: m['free']! as int),
      ];
    } on Object {
      return const [];
    }
  }

  /// Every folder to look in; new lessons go to the first. [chosen] is a [StoragePlace.path].
  Future<List<Directory>> homes(String? chosen) async {
    final places = await call();
    places.sort((a, b) => (b.path == chosen ? 1 : 0) - (a.path == chosen ? 1 : 0));
    for (final place in places) {
      try {
        // So that music apps do not list hundreds of lessons.
        final quiet = File('${place.path}/.nomedia');
        if (!quiet.existsSync()) quiet.createSync(recursive: true);
      } on FileSystemException {
        // A card that cannot be written to now: lessons on it are still found.
      }
    }
    return [
      for (final place in places) place.folder,
      // Where the first versions kept them; also the way out when there is no other.
      Directory('${(await getApplicationDocumentsDirectory()).path}/lessons'),
    ];
  }
}
