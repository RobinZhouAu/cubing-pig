import 'dart:io';

Future<String?> loadRoundJson(int roundNumber) async {
  final file = _findExistingRoundFile(roundNumber);
  if (file == null) {
    return null;
  }
  return file.readAsStringSync();
}

Future<String?> pickRoundJsonFile() async {
  throw UnsupportedError(
    'File picker is not supported on this platform in the editor yet.',
  );
}

Future<String> saveRoundJson(int roundNumber, String payload) async {
  final candidates = _roundFileCandidates(roundNumber);
  Object? lastError;

  for (final file in candidates) {
    try {
      file.parent.createSync(recursive: true);
      file.writeAsStringSync(payload);
      return file.path;
    } catch (error) {
      lastError = error;
    }
  }

  throw StateError('Save failed: ${lastError ?? 'unknown error'}');
}

File? _findExistingRoundFile(int roundNumber) {
  for (final file in _roundFileCandidates(roundNumber)) {
    if (file.existsSync()) {
      return file;
    }
  }
  return null;
}

List<File> _roundFileCandidates(int roundNumber) {
  final roots = <String>{};

  void addRootFromDirectory(Directory directory) {
    final root = _findProjectRootFrom(directory);
    if (root != null) {
      roots.add(root.path);
    }
  }

  addRootFromDirectory(Directory.current.absolute);
  addRootFromDirectory(File(Platform.script.toFilePath()).parent.absolute);
  addRootFromDirectory(File(Platform.resolvedExecutable).parent.absolute);
  roots.add(Directory.current.absolute.path);

  return roots
      .map(
        (rootPath) => File(
          '$rootPath${Platform.pathSeparator}assets${Platform.pathSeparator}rounds${Platform.pathSeparator}round_$roundNumber.json',
        ),
      )
      .toList();
}

Directory? _findProjectRootFrom(Directory start) {
  var current = start;
  while (true) {
    final pubspec = File(
      '${current.path}${Platform.pathSeparator}pubspec.yaml',
    );
    if (pubspec.existsSync()) {
      return current;
    }
    final parent = current.parent;
    if (parent.path == current.path) {
      return null;
    }
    current = parent;
  }
}
