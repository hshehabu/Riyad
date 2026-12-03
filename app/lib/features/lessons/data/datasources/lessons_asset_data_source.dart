import 'dart:convert';

import 'package:flutter/services.dart';

import '../../../../core/config/app_config.dart';

/// Reads the lesson catalogue bundled with the app (works offline):
/// `{version, generated, kutub: [...], lessons: [...]}`.
class LessonsAssetDataSource {
  const LessonsAssetDataSource([AssetBundle? bundle]) : _bundle = bundle;

  final AssetBundle? _bundle;

  Future<Map<String, dynamic>> load() async {
    final raw = await (_bundle ?? rootBundle).loadString(ContentConfig.lessonsAsset);
    return jsonDecode(raw) as Map<String, dynamic>;
  }
}
