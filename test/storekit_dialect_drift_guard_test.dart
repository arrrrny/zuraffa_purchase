// The federated iOS and macOS StoreKit dialect files are byte-identical
// duplicates: the federated OS packages are standalone for pub.dev, so the
// duplication is structural and the two files must be co-edited. Without
// this guard a fix on one side silently drifts the other (issue #92).
import 'dart:io';

import 'package:test/test.dart';

void main() {
  group('the iOS and macOS storekit_dialect.dart files never diverge', () {
    test('the two dialect files are byte-identical', () {
      final ios = File(_dialectPath('zuraffa_purchase_ios'));
      final macos = File(_dialectPath('zuraffa_purchase_macos'));

      expect(ios.existsSync(), isTrue, reason: 'missing ${ios.path}');
      expect(macos.existsSync(), isTrue, reason: 'missing ${macos.path}');

      final iosBytes = ios.readAsBytesSync();
      final macosBytes = macos.readAsBytesSync();
      expect(
        iosBytes,
        equals(macosBytes),
        reason: _firstDifference(iosBytes, macosBytes),
      );
    });
  });
}

/// Repo root: the nearest ancestor of the cwd whose pubspec.yaml declares a
/// `workspace:` block — resolved from the filesystem so the test survives
/// being run from a subdirectory.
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

String _dialectPath(String package) =>
    '${_repoRoot()}/packages/$package/lib/src/storekit_dialect.dart';

/// First differing byte with the line each file shows there, so a drift
/// names itself instead of failing on a bare inequality.
String _firstDifference(List<int> ios, List<int> macos) {
  final shared = ios.length < macos.length ? ios.length : macos.length;
  for (var i = 0; i < shared; i++) {
    if (ios[i] != macos[i]) {
      final line = _lineOf(ios, i);
      return 'the files diverge at byte $i (line $line):\n'
          '  iOS:   ${_lineText(ios, line)}\n'
          '  macOS: ${_lineText(macos, line)}';
    }
  }
  if (ios.length != macos.length) {
    return 'one file is a prefix of the other '
        '(iOS ${ios.length} bytes, macOS ${macos.length} bytes)';
  }
  return 'the files are byte-identical (unexpected failure)';
}

int _lineOf(List<int> bytes, int offset) {
  var line = 1;
  for (var i = 0; i < offset; i++) {
    if (bytes[i] == 0x0A) line++;
  }
  return line;
}

String _lineText(List<int> bytes, int line) {
  final lines = String.fromCharCodes(bytes).split('\n');
  return lines[line - 1];
}
