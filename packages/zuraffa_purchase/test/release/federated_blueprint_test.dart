// Release gate for arrrrny/zuraffa_purchase#43: the federated blueprint
// (ZFA019) is pinned here so a later change cannot silently regress it.
//
// `zfa proof check` proves the tree today; this test proves the invariants
// that would have to be edited on purpose to break it: the endorsements, the
// family lockstep, the kernel-only platform interface, the verified platform
// token, the module's platform disposal and the hardened launch CI.
import 'dart:io';

import 'package:test/test.dart';

/// The workspace root, found by walking up to the pubspec declaring
/// `workspace:` (the app package runs its tests with this package as cwd).
Directory _workspaceRoot() {
  var directory = Directory.current;
  for (var depth = 0; depth < 4; depth++) {
    final pubspec = File('${directory.path}/pubspec.yaml');
    if (pubspec.existsSync() &&
        pubspec.readAsStringSync().contains(
          RegExp(r'^workspace:', multiLine: true),
        )) {
      return directory;
    }
    directory = directory.parent;
  }
  fail('no workspace root above ${Directory.current.path}');
}

/// The `default_package` endorsements of [pubspec], `<os>` → package.
Map<String, String> _endorsements(String pubspec) {
  final out = <String, String>{};
  String? os;
  for (final line in pubspec.split('\n')) {
    final platform = RegExp(r'^      (\w+):\s*$').firstMatch(line);
    if (platform != null) {
      os = platform.group(1);
      continue;
    }
    final endorsed = RegExp(r'default_package:\s*(\S+)').firstMatch(line);
    if (endorsed != null && os != null) out[os] = endorsed.group(1)!;
  }
  return out;
}

/// The declared version of a pubspec, or null.
String? _version(String pubspec) =>
    RegExp(r'^version:\s*(\S+)', multiLine: true).firstMatch(pubspec)?.group(1);

/// The dependency names of one manifest section in [pubspec].
Set<String> _dependencies(String pubspec, String section) {
  final lines = pubspec.split('\n');
  final start = lines.indexWhere((line) => line == '$section:');
  if (start < 0) return <String>{};
  final names = <String>{};
  for (final line in lines.skip(start + 1)) {
    if (line.isNotEmpty && !line.startsWith(' ')) break;
    final name = RegExp(r'^  (\w+):').firstMatch(line);
    if (name != null) names.add(name.group(1)!);
  }
  return names;
}

void main() {
  late Directory root;
  late String appPubspec;
  late String appVersion;

  setUpAll(() {
    root = _workspaceRoot();
    appPubspec = File('${root.path}/packages/zuraffa_purchase/pubspec.yaml')
        .readAsStringSync();
    appVersion = _version(appPubspec)!;
  });

  test('the app-facing package endorses every platform implementation', () {
    final endorsements = _endorsements(appPubspec);
    expect(endorsements.keys, containsAll(<String>['android', 'ios', 'macos']));
    for (final entry in endorsements.entries) {
      expect(
        File('${root.path}/packages/${entry.value}/pubspec.yaml').existsSync(),
        isTrue,
        reason: '${entry.key} endorses ${entry.value}, which must exist',
      );
    }
  });

  test('every workspace member shares one version', () {
    final members = <String>[
      'packages/zuraffa_purchase',
      'packages/zuraffa_purchase/example',
      'packages/zuraffa_purchase_platform_interface',
      'packages/zuraffa_purchase_android',
      'packages/zuraffa_purchase_ios',
      'packages/zuraffa_purchase_macos',
    ];
    for (final member in members) {
      final version = _version(
        File('${root.path}/$member/pubspec.yaml').readAsStringSync(),
      );
      expect(version, appVersion, reason: '$member is out of lockstep');
    }
  });

  test('the platform interface is kernel-only and declares verifyToken', () {
    final pubspec = File(
      '${root.path}/packages/zuraffa_purchase_platform_interface/pubspec.yaml',
    ).readAsStringSync();
    expect(_dependencies(pubspec, 'dependencies'), <String>{'zuraffa_core'});

    final sources =
        Directory(
              '${root.path}/packages/zuraffa_purchase_platform_interface/lib',
            )
            .listSync(recursive: true)
            .whereType<File>()
            .where((file) => file.path.endsWith('.dart'))
            .map((file) => file.readAsStringSync())
            .join('\n');
    expect(sources, contains('verifyToken'));
    expect(sources, contains('ZfaPlatformPort'));
    expect(
      Directory(
            '${root.path}/packages/zuraffa_purchase_platform_interface/test',
          )
          .listSync(recursive: true)
          .whereType<File>()
          .any(
            (file) =>
                file.path.endsWith('.dart') &&
                file.readAsStringSync().contains('ZfaPlatformConformanceSuite'),
          ),
      isTrue,
      reason: 'the adapter contract must be pinned by the shared suite',
    );
  });

  test('no workspace manifest commits dependency_overrides', () {
    final manifests = <File>[
      File('${root.path}/pubspec.yaml'),
      for (final member in Directory(
        '${root.path}/packages',
      ).listSync().whereType<Directory>())
        if (File('${member.path}/pubspec.yaml').existsSync())
          File('${member.path}/pubspec.yaml'),
      File('${root.path}/packages/zuraffa_purchase/example/pubspec.yaml'),
    ];
    for (final manifest in manifests) {
      expect(
        manifest.readAsStringSync(),
        isNot(contains('dependency_overrides:')),
        reason: '${manifest.path} pins the workspace to one machine',
      );
    }
  });

  test('the app-facing module disposes the platform in stop()', () {
    final di = File('${root.path}/packages/zuraffa_purchase/lib/src/di.dart')
        .readAsStringSync();
    expect(di, contains('extends ZfaModule'));
    expect(di, matches(RegExp(r'Future<void>\s+stop\s*\(')));
    expect(di, contains('dispose('));
  });

  test('the launch CI runs the shared gates with SHA-pinned actions', () {
    final ci = File('${root.path}/.github/workflows/ci.yml').readAsStringSync();
    expect(ci, contains('permissions:'));
    expect(ci, contains('contents: read'));
    expect(
      ci,
      contains(
        'dart run zuraffa_ci:zci manifest-check --profile federated-plugin',
      ),
    );

    // The federated caller is a real job, not a disabled placeholder: since
    // zuraffa_ci v1.5.0 the reusable workflow installs Flutter itself, so it
    // can resolve this workspace's `sdk: flutter` members. Assert on the job
    // block, not the whole file: another job may legitimately disable a step.
    final federatedJob = RegExp(
      r'^  federated:\n(?:.*\n)*?(?=^  [\w-]+:|\z)',
      multiLine: true,
    ).firstMatch(ci)?.group(0);
    expect(federatedJob, isNotNull, reason: 'ci.yml has no federated job');
    expect(
      federatedJob,
      contains(
        'arrrrny/zuraffa_ci/.github/workflows/reusable-federated-plugin.yml@',
      ),
    );
    // The only allowed `if:` is the fleet-wide closed-PR guard the ci-queue
    // conversion added; a disabled placeholder (`if: false`) still fails.
    expect(federatedJob, isNot(contains('if: false')));
    // The coverage floor is a measured number, never the vacuous 100, and it
    // is applied to the same tree that was measured (lib/src): zci's --lib
    // defaults to lib, which adds lib/tdd and the export file to the
    // denominator. The gate also never asks for its lcov at Flutter's own
    // checkout path: zci copies that report onto itself and the gate then
    // measures 0 lines (arrrrny/zuraffa_ci#169).
    expect(ci, contains('zci coverage --min 98 --lib lib/src'));
    expect(ci, isNot(contains('--lcov coverage/lcov.info')));
    // The floor's provenance is a measurement taken on the real runner, not
    // a local platform proxy: the comment above the gate names the
    // ubuntu-latest run whose per-file lib/src lines match this host, so 98
    // is the measured value rounded down (arrrrny/zuraffa_purchase#48).
    expect(ci, contains('ubuntu-latest run 50562471422'));

    final mutation = File('${root.path}/.github/workflows/mutation.yml')
        .readAsStringSync();
    expect(mutation, contains('mode: diff'));
    expect(
      mutation,
      matches(
        RegExp(
          r'arrrrny/zuraffa_mutation_gate/\.github/workflows/'
          r'reusable-mutation\.yml@[0-9a-f]{40}$',
          multiLine: true,
        ),
      ),
    );

    // Every `uses:` is pinned to a full commit sha, never a moving tag.
    for (final workflow in <String>[ci, mutation]) {
      for (final match in RegExp(r'uses:\s*([^\s#]+)').allMatches(workflow)) {
        expect(
          match.group(1),
          matches(RegExp(r'@[0-9a-f]{40}$')),
          reason: '${match.group(1)} is not SHA-pinned',
        );
      }
    }

    expect(
      File('${root.path}/scripts/local_ci.sh').existsSync(),
      isTrue,
      reason: 'the local gate must run the same workflows',
    );
  });
}
