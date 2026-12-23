// The workspace root's smoke test.
//
// `zci workspace all` runs `dart test` in the root package too, so the root
// carries a test of the workspace declaration itself: the manifest contract
// this repository's CI enforces (no committed overrides) and the members the
// workspace promises (each one must exist on disk).
import 'dart:io';

import 'package:test/test.dart';

void main() {
  final pubspec = File('pubspec.yaml').readAsStringSync();

  test('the workspace root commits no dependency_overrides', () {
    // The federated manifest contract forbids a committed override block in
    // the workspace: a local pin belongs in the gitignored
    // pubspec_overrides.yaml instead.
    expect(pubspec, isNot(contains('dependency_overrides:')));
  });

  test('every declared workspace member exists on disk', () {
    final members = RegExp(
      r'^\s+-\s+(packages/\S+)$',
      multiLine: true,
    ).allMatches(pubspec).map((match) => match.group(1)!).toList();
    expect(members, isNotEmpty);
    for (final member in members) {
      expect(Directory(member).existsSync(), isTrue, reason: member);
      expect(File('$member/pubspec.yaml').existsSync(), isTrue, reason: member);
    }
  });
}
