import 'dart:async';
import 'dart:js_interop';

import 'package:flutter/services.dart';
import 'package:web/web.dart' as web;

Future<String?> loadRoundJson(int roundNumber) async {
  try {
    return await rootBundle.loadString('assets/rounds/round_$roundNumber.json');
  } catch (_) {
    return null;
  }
}

Future<String?> pickRoundJsonFile() async {
  final input = web.HTMLInputElement()
    ..type = 'file'
    ..accept = '.json,application/json'
    ..style.display = 'none';
  web.document.body?.append(input);

  try {
    final completer = Completer<void>();
    late final JSFunction changeCallback;
    changeCallback = ((web.Event _) {
      if (!completer.isCompleted) {
        completer.complete();
      }
      input.removeEventListener('change', changeCallback);
    }).toJS;
    input.addEventListener('change', changeCallback);
    input.click();
    await completer.future.timeout(const Duration(minutes: 1));
    final file = input.files?.item(0);
    if (file == null) {
      return null;
    }
    final text = await file.text().toDart;
    return text.toDart;
  } on TimeoutException {
    return null;
  } finally {
    input.remove();
  }
}

Future<String> saveRoundJson(int roundNumber, String payload) async {
  final blob = web.Blob(
    <JSAny>[payload.toJS].toJS,
    web.BlobPropertyBag(type: 'application/json'),
  );
  final url = web.URL.createObjectURL(blob);
  final anchor = web.HTMLAnchorElement()
    ..href = url
    ..download = 'round_$roundNumber.json'
    ..style.display = 'none';
  web.document.body?.append(anchor);
  anchor.click();
  anchor.remove();
  web.URL.revokeObjectURL(url);
  return 'Downloaded round_$roundNumber.json';
}
