/// Summarizes each workspace package's full public API surface into the
/// committed golden (`packages/<name>/api.txt`) using the real `api_summary`
/// package — the complete API surface (environment, every public member and
/// its signature, and the referenced dependencies with their resolved
/// versions), not just the barrel's export directives.
///
/// Usage:
///   dart run tool/api_summary.dart          # rewrite every api.txt
///   dart run tool/api_summary.dart --check  # exit 1 on drift
library;

import 'dart:io';

import 'package:api_summary/api_summary.dart';

Future<void> main(List<String> arguments) async {
  final check = arguments.contains('--check');
  var drift = false;
  for (final directory in _memberDirectories()) {
    final name = _packageName(directory);
    // Skip anything without a barrel named after its package (e.g. the
    // example app) — the goldens cover the library packages only.
    if (!File('$directory/lib/$name.dart').existsSync()) continue;
    try {
      if (check) {
        await expectApiSummaryClean(packagePath: directory);
      } else {
        final summary = await apiSummary(directory);
        File('$directory/api.txt')
            .writeAsStringSync(ApiSummaryFormat.text.format(summary));
        stdout.writeln('wrote ${directory}/api.txt ($name)');
      }
    } on ApiSummaryVerificationException catch (e) {
      stderr.writeln(e.message);
      drift = true;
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
