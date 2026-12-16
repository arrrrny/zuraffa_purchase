/// Summarizes each workspace package's public API surface as the export
/// directives of its barrel, one per line, and keeps the committed golden
/// (`packages/<name>/api.txt`) honest.
///
/// Usage:
///   dart run tool/api_summary.dart          # rewrite every api.txt
///   dart run tool/api_summary.dart --check  # exit 1 on drift
library;

import 'dart:io';

void main(List<String> arguments) {
  final check = arguments.contains('--check');
  var drift = false;
  for (final directory in _memberDirectories()) {
    final name = _packageName(directory);
    final barrel = File('$directory/lib/$name.dart');
    if (!barrel.existsSync()) continue;
    final exports =
        barrel
            .readAsLinesSync()
            .where((line) => line.startsWith('export '))
            .map(_exportedUri)
            .whereType<String>()
            .toSet()
            .toList()
          ..sort();
    final golden =
        '# Public API surface of package:$name. One export per line.\n'
        '${exports.map((uri) => '$uri\n').join()}';
    final apiFile = File('$directory/api.txt');
    if (check) {
      final committed = apiFile.existsSync() ? apiFile.readAsStringSync() : '';
      if (committed != golden) {
        stderr.writeln(
          'api drift: $name — ${apiFile.path} does not match '
          'lib/$name.dart (run: dart run tool/api_summary.dart)',
        );
        drift = true;
      }
    } else {
      apiFile.writeAsStringSync(golden);
      stdout.writeln('wrote ${apiFile.path} (${exports.length} exports)');
    }
  }
  if (check && drift) exit(1);
}

/// The `packages/<member>` directories declared by the workspace.
Iterable<String> _memberDirectories() sync* {
  final root = File('pubspec.yaml');
  if (!root.existsSync()) return;
  var inWorkspace = false;
  for (final line in root.readAsLinesSync()) {
    if (line.trimRight() == 'workspace:') {
      inWorkspace = true;
      continue;
    }
    if (!inWorkspace) continue;
    final match = RegExp(r'^\s+-\s+(\S+)\s*$').firstMatch(line);
    if (match == null) {
      if (line.trim().isNotEmpty) inWorkspace = false;
      continue;
    }
    final path = match.group(1)!;
    if (path.startsWith('packages/')) yield path;
  }
}

String _packageName(String directory) {
  final pubspec = File('$directory/pubspec.yaml');
  for (final line in pubspec.readAsLinesSync()) {
    final match = RegExp(r'^name:\s*(\S+)').firstMatch(line);
    if (match != null) return match.group(1)!;
  }
  throw StateError('no name in $directory/pubspec.yaml');
}

String? _exportedUri(String line) {
  final match = RegExp(r"^export\s+'([^']+)'").firstMatch(line);
  return match?.group(1);
}
