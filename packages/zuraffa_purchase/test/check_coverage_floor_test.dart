// Tests for the coverage-floor gate (tool/check_coverage_floor.dart).
//
// The gate is the fail-closed CI check for the committed coverage-floor.txt:
// it must exit non-zero when the lcov report is missing, empty, holds no
// executable lines (after excluding generated files), or falls below the
// committed floor. These tests pin that behaviour, including the
// generated-file exclusion the issue requires.

import 'dart:io';

import 'package:test/test.dart';

import '../tool/check_coverage_floor.dart';

/// Two files: [a] one of two lines hit, [b] fully hit -> 2/3 = 66.66%.
const String _fixtureLcov = '''
SF:lib/src/a.dart
DA:1,1
DA:2,0
LF:2
LH:1
end_of_record
SF:lib/src/b.dart
DA:10,1
LF:1
LH:1
end_of_record
''';

/// One real file plus generated files that must be excluded from the count.
const String _fixtureWithGeneratedLcov = '''
SF:lib/src/a.dart
DA:1,1
DA:2,0
LF:2
LH:1
end_of_record
SF:lib/src/foo.g.dart
DA:1,0
LF:1
LH:0
end_of_record
SF:lib/src/bar.zorphy.dart
DA:1,0
LF:1
LH:0
end_of_record
SF:lib/src/baz.g.theme.dart
DA:1,0
LF:1
LH:0
end_of_record
''';

/// A file outside lib/ must not count toward the total either.
const String _fixtureWithNonLibLcov = '''
SF:lib/src/a.dart
DA:1,1
DA:2,0
LF:2
LH:1
end_of_record
SF:test/a_test.dart
DA:1,0
DA:2,0
LF:2
LH:0
end_of_record
''';

const String _generatedOnlyLcov = '''
SF:lib/src/foo.zorphy.dart
DA:1,0
LF:1
LH:0
end_of_record
''';

Directory? _tmp;

/// Runs the gate CLI end to end: `dart run tool/check_coverage_floor.dart`
/// with the lcov and floor-file paths, returning the exit code.
Future<int> _runCli(String lcovContent, String floorContent) async {
  final lcov = File('${_tmp!.path}/coverage/lcov.info');
  await lcov.parent.create(recursive: true);
  await lcov.writeAsString(lcovContent);
  final floorFile = File('${_tmp!.path}/coverage-floor.txt');
  await floorFile.writeAsString(floorContent);
  final result = await Process.run('dart', [
    'run',
    'tool/check_coverage_floor.dart',
    lcov.path,
    floorFile.path,
  ]);
  return result.exitCode;
}

void main() {
  setUp(() {
    _tmp = Directory.systemTemp.createTempSync('coverage_floor_test_');
  });

  tearDown(() {
    _tmp?.deleteSync(recursive: true);
    _tmp = null;
  });

  group('evaluateCoverage', () {
    test('meets the floor when coverage is above it', () {
      final r = evaluateCoverage(_fixtureLcov, floor: 60.0);
      expect(r.totalLines, 3);
      expect(r.coveredLines, 2);
      expect(r.meetsFloor, isTrue);
      expect(r.failureReason, isNull);
    });

    test('fails the floor when coverage is below it', () {
      final r = evaluateCoverage(_fixtureLcov, floor: 70.0);
      expect(r.meetsFloor, isFalse);
      expect(r.failureReason, contains('below'));
    });

    test(
      'truncated to 2 decimals: equal floor passes, one hundredth higher fails',
      () {
        // 2/3 = 66.666... truncated to 66.66.
        expect(evaluateCoverage(_fixtureLcov, floor: 66.66).meetsFloor, isTrue);
        expect(
          evaluateCoverage(_fixtureLcov, floor: 66.67).meetsFloor,
          isFalse,
        );
      },
    );

    test(
      'excludes generated *.g.dart, *.zorphy.dart and *.g.theme.dart files',
      () {
        // Only lib/src/a.dart counts: 1/2 = 50.00%.
        final r = evaluateCoverage(_fixtureWithGeneratedLcov, floor: 50.0);
        expect(r.totalLines, 2);
        expect(r.coveredLines, 1);
        expect(r.meetsFloor, isTrue);
        expect(
          evaluateCoverage(_fixtureWithGeneratedLcov, floor: 50.01).meetsFloor,
          isFalse,
        );
      },
    );

    test('excludes files outside lib/ from the count', () {
      // Only lib/src/a.dart counts: 1/2 = 50.00%, the test/ file is ignored.
      final r = evaluateCoverage(_fixtureWithNonLibLcov, floor: 50.0);
      expect(r.totalLines, 2);
      expect(r.coveredLines, 1);
      expect(r.meetsFloor, isTrue);
    });

    test('holds when nothing is left after excluding generated files', () {
      final r = evaluateCoverage(_generatedOnlyLcov, floor: 0.0);
      expect(r.totalLines, 0);
      expect(r.meetsFloor, isFalse);
      expect(r.failureReason, contains('no executable lines'));
    });

    test('an empty report holds nothing', () {
      final r = evaluateCoverage('', floor: 0.0);
      expect(r.totalLines, 0);
      expect(r.meetsFloor, isFalse);
    });
  });

  group('CLI exit codes', () {
    test('exits 0 when the report meets the floor', () async {
      expect(await _runCli(_fixtureLcov, '60\n'), 0);
    });

    test('exits 1 when the report is below the floor', () async {
      expect(await _runCli(_fixtureLcov, '70\n'), 1);
    });

    test('exits 1 when the lcov file is missing', () async {
      final floorFile = File('${_tmp!.path}/coverage-floor.txt')
        ..writeAsString('60\n');
      final result = await Process.run('dart', [
        'run',
        'tool/check_coverage_floor.dart',
        '${_tmp!.path}/missing.lcov.info',
        floorFile.path,
      ]);
      expect(result.exitCode, 1);
    });

    test('exits 1 when the lcov file is empty', () async {
      expect(await _runCli('', '0\n'), 1);
    });

    test(
      'exits 1 when no executable lines survive the generated exclusion',
      () async {
        expect(await _runCli(_generatedOnlyLcov, '0\n'), 1);
      },
    );

    test('exits 2 when the floor file is missing', () async {
      final lcov = File('${_tmp!.path}/coverage/lcov.info');
      await lcov.parent.create(recursive: true);
      await lcov.writeAsString(_fixtureLcov);
      final result = await Process.run('dart', [
        'run',
        'tool/check_coverage_floor.dart',
        lcov.path,
        '${_tmp!.path}/nope.txt',
      ]);
      expect(result.exitCode, 2);
    });

    test('exits 2 with no arguments', () async {
      final result = await Process.run('dart', [
        'run',
        'tool/check_coverage_floor.dart',
      ]);
      expect(result.exitCode, 2);
    });

    test(
      'exits 2 when the floor file exists but has no numeric line',
      () async {
        // A comment plus a non-numeric line: _parseFloor skips the comment,
        // fails to parse the prose, exhausts the lines and throws
        // FormatException -> exit 2 (same fail-closed path as a missing file).
        expect(
          await _runCli(_fixtureLcov, '# floors live here\nnot a number\n'),
          2,
        );
      },
    );
  });
}
