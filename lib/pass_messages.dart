import 'dart:convert';

import 'package:flutter/services.dart';

enum PassMessageLanguage { zh, en }

class PassMessageCatalog {
  const PassMessageCatalog(this.entries);

  final List<PassMessageEntry> entries;

  factory PassMessageCatalog.fromJson(Map<String, dynamic> json) {
    final rawEntries = json['messages'] as List<dynamic>? ?? const <dynamic>[];
    return PassMessageCatalog(
      rawEntries
          .map((item) => PassMessageEntry.fromJson(item as Map<String, dynamic>))
          .toList(),
    );
  }

  static Future<PassMessageCatalog> loadFromAsset(String assetPath) async {
    final raw = await rootBundle.loadString(assetPath);
    return PassMessageCatalog.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }
}

class PassMessageEntry {
  const PassMessageEntry({required this.zh, required this.en});

  final String zh;
  final String en;

  factory PassMessageEntry.fromJson(Map<String, dynamic> json) {
    return PassMessageEntry(
      zh: json['zh'] as String? ?? '',
      en: json['en'] as String? ?? '',
    );
  }

  String textFor(PassMessageLanguage language) {
    return language == PassMessageLanguage.zh ? zh : en;
  }
}
