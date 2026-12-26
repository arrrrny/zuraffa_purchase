// The workspace mutation scope is complete: every hand-written source under
// the federated packages' lib/src is swept (mutation-scope.xml) or declared
// as backlog (mutation-sweep-backlog.txt) — never neither and never both.
//
// The gate's own inventory test, workspace-shaped. The wired mutation.yml
// workflow runs in diff mode with auto-scope/auto-workspace, which discovers
// this same set from the tree, so the explicit manifest must be pinned to the
// tree or the two drift in the one direction nobody notices: a new lib/src
// file that appears in neither.
import 'dart:io';

import 'package:test/test.dart';

/// Generated builder output — excluded from the scope by omission. The gate
/// defaults to includeGenerated=false and ships no exclusion proof per
/// survivor; the issue names exactly these suffixes.
const List<String> generatedSuffixes = <String>[
  '.zorphy.dart',
  '.g.dart',
  '.zfa.dart',
  '.g.theme.dart',
];

void main() {
  group('the workspace mutation scope is complete', () {
    test('every hand-written lib/src source is in exactly one of scope or backlog', () {
      final sources = _handWrittenSources();
      expect(
        sources,
        isNotEmpty,
        reason: 'no sources found under the workspace members',
      );

      final scoped = _scopeEntries(
        File('${_repoRoot()}/mutation-scope.xml').readAsStringSync(),
      );
      final backlog = _backlogRows(
        File('${_repoRoot()}/mutation-sweep-backlog.txt'),
      );

      final both = scoped.where(backlog.contains).toList()..sort();
      expect(
        both,
        isEmpty,
        reason:
            'a swept file is never also declared as backlog:\n${both.join('\n')}',
      );

      final uncovered =
          sources
              .where(
                (String path) =>
                    !scoped.contains(path) && !backlog.contains(path),
              )
              .toList()
            ..sort();
      expect(
        uncovered,
        isEmpty,
        reason:
            'these sources are neither swept nor declared — add a clean sweep '
            'to mutation-scope.xml, or a measured row to mutation-sweep-backlog.txt:\n'
            '${uncovered.join('\n')}',
      );
    });

    test('the scope lists no generated file and every entry is a real hand-written lib/src source', () {
      final scoped = _scopeEntries(
        File('${_repoRoot()}/mutation-scope.xml').readAsStringSync(),
      );

      final generated = scoped.where(_isGenerated).toList()..sort();
      expect(
        generated,
        isEmpty,
        reason:
            'generated files are excluded by omission:\n${generated.join('\n')}',
      );

      final missing = scoped.where((String p) => !File(p).existsSync()).toList()
        ..sort();
      expect(
        missing,
        isEmpty,
        reason:
            'the scope names a file that does not exist:\n${missing.join('\n')}',
      );

      final outside = scoped.where((String p) => !_isUnderLibSrc(p)).toList()
        ..sort();
      expect(
        outside,
        isEmpty,
        reason:
            'the scope only covers hand-written lib/src sources of workspace '
            'members:\n${outside.join('\n')}',
      );
    });

    test('the backlog never names a swept file and only lists real files', () {
      final scoped = _scopeEntries(
        File('${_repoRoot()}/mutation-scope.xml').readAsStringSync(),
      );
      final backlog = _backlogRows(
        File('${_repoRoot()}/mutation-sweep-backlog.txt'),
      );

      final both = backlog.where(scoped.contains).toList()..sort();
      expect(
        both,
        isEmpty,
        reason: 'a backlog file is also swept:\n${both.join('\n')}',
      );

      final missing =
          backlog.where((String p) => !File(p).existsSync()).toList()..sort();
      expect(
        missing,
        isEmpty,
        reason:
            'the backlog names a file that does not exist:\n${missing.join('\n')}',
      );
    });
  });
}

/// The repository root: the nearest ancestor of the cwd whose pubspec.yaml
/// declares a `workspace:` block. Resolved from the filesystem rather than
/// assumed, so the test survives being run from a subdirectory.
String _repoRoot() {
  var dir = Directory.current;
  while (true) {
    final pubspec = File('${dir.path}/pubspec.yaml');
    if (pubspec.existsSync()) {
      final yaml = pubspec.readAsStringSync();
      if (yaml.contains('\nworkspace:') || yaml.startsWith('workspace:')) {
        return dir.path;
      }
    }
    final parent = dir.parent;
    if (parent.path == dir.path) {
      throw StateError(
        'no workspace pubspec.yaml above ${Directory.current.path}',
      );
    }
    dir = parent;
  }
}

/// Every hand-written `.dart` under each workspace member's `lib/src`,
/// repo-relative and sorted. Generated builder output is filtered out.
List<String> _handWrittenSources() {
  final root = _repoRoot();
  final sources = <String>[];
  for (final member in _workspaceMembers()) {
    final src = Directory('$root/$member/lib/src');
    if (!src.existsSync()) continue;
    for (final entity in src.listSync(recursive: true)) {
      if (entity is! File) continue;
      final absolute = entity.path.replaceAll(r'\', '/');
      final path = absolute.replaceFirst('$root/', '');
      if (!_isUnderLibSrc(path)) continue;
      if (_isGenerated(path)) continue;
      sources.add(path);
    }
  }
  sources.sort();
  return sources;
}

/// The workspace members declared in the root pubspec.yaml's `workspace:` block.
List<String> _workspaceMembers() {
  final lines = File('${_repoRoot()}/pubspec.yaml')
      .readAsStringSync()
      .split('\n');
  final members = <String>[];
  var inWorkspace = false;
  for (final line in lines) {
    if (RegExp(r'^workspace:\s*$').hasMatch(line)) {
      inWorkspace = true;
      continue;
    }
    if (inWorkspace) {
      final entry = RegExp(r'^\s+-\s+(\S+)\s*$').firstMatch(line);
      if (entry != null) {
        members.add(entry.group(1)!);
      } else if (line.trim().isNotEmpty &&
          !line.startsWith(' ') &&
          !line.startsWith('\t')) {
        inWorkspace = false; // dedented out of the block
      }
    }
  }
  return members;
}

/// The `<file>` entries of a mutation-scope.xml manifest, sorted.
List<String> _scopeEntries(String xml) =>
    RegExp(r'<file>([^<]*)</file>')
        .allMatches(xml)
        .map((RegExpMatch m) => m.group(1)!.trim())
        .toList()
      ..sort();

/// Backlog rows: `<path><TAB><reason>`; comments and blanks are not rows.
Iterable<String> _backlogRows(File file) => file
    .readAsLinesSync()
    .where((String line) => line.trim().isNotEmpty && !line.startsWith('#'))
    .map((String line) => line.split('\t').first.trim());

bool _isGenerated(String path) {
  final normalized = path.replaceAll(r'\', '/');
  return generatedSuffixes.any(normalized.endsWith);
}

bool _isUnderLibSrc(String path) {
  final normalized = path.replaceAll(r'\', '/');
  return _workspaceMembers().any(
    (String member) => normalized.startsWith('${member}/lib/src/'),
  );
}
