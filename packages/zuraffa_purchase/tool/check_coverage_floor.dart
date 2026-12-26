// check_coverage_floor.dart — the fail-closed coverage-floor gate.
//
// Usage:
//   dart run tool/check_coverage_floor.dart <coverage/lcov.info> <coverage-floor.txt>
//
// Reads a coverage lcov report and the committed floor (the first
// non-comment numeric line of the floor file), sums the executable lines
// (LF) and the hit lines (LH) over every SF record, and exits non-zero when:
//   * the lcov file is missing or empty (0 executable lines),
//   * the floor file is missing or has no numeric line,
//   * covered/total truncated to 2 decimals is below the floor.
//
// Generated files (*.g.dart, *.zorphy.dart, *.g.theme.dart) are excluded
// from the totals, per the issue's measurement rule. Both the floor
// measurement and the CI check go through this file, so they cannot drift.

import 'dart:convert';
import 'dart:io';

/// The generated suffixes the issue excludes from the coverage measurement.
const List<String> _generatedSuffixes = [
  '.g.dart',
  '.zorphy.dart',
  '.g.theme.dart',
];

/// The issue measures the package's `lib/` tree, so files outside it (the
/// test suite itself, for instance) do not count toward the total.
bool _isLibPath(String path) =>
    path == 'lib' || path.startsWith('lib/') || path.contains('/lib/');

class CoverageFloorResult {
  final int totalLines;
  final int coveredLines;

  /// covered/total * 100 truncated to 2 decimals, times 100 (integer math,
  /// so the truncation and the floor comparison are exact).
  final int percentX100;

  final bool meetsFloor;
  final String? failureReason;

  const CoverageFloorResult({
    required this.totalLines,
    required this.coveredLines,
    required this.percentX100,
    required this.meetsFloor,
    this.failureReason,
  });

  double get percent => percentX100 / 100;
}

CoverageFloorResult evaluateCoverage(
  String lcovContent, {
  required double floor,
}) {
  var total = 0;
  var covered = 0;
  var inRecord = false;
  var currentCounts = false;
  var recordLfc = 0;
  var recordLhc = 0;
  var currentPath = '';

  void closeRecord() {
    if (inRecord && currentCounts) {
      total += recordLfc;
      covered += recordLhc;
    }
    inRecord = false;
    currentCounts = false;
    recordLfc = 0;
    recordLhc = 0;
    currentPath = '';
  }

  for (final line in const LineSplitter().convert(lcovContent)) {
    if (line.startsWith('SF:')) {
      closeRecord();
      inRecord = true;
      currentPath = line.substring(3);
      currentCounts =
          _isLibPath(currentPath) &&
          !_generatedSuffixes.any(currentPath.endsWith);
    } else if (line.startsWith('LF:')) {
      recordLfc = int.parse(line.substring(3));
    } else if (line.startsWith('LH:')) {
      recordLhc = int.parse(line.substring(3));
    } else if (line == 'end_of_record') {
      closeRecord();
    }
  }
  closeRecord();

  if (total == 0) {
    return CoverageFloorResult(
      totalLines: 0,
      coveredLines: covered,
      percentX100: 0,
      meetsFloor: false,
      failureReason: 'no executable lines (missing, empty, or all generated)',
    );
  }

  final percentX100 = (covered * 10000) ~/ total;
  final floorX100 = (floor * 100).round();
  return CoverageFloorResult(
    totalLines: total,
    coveredLines: covered,
    percentX100: percentX100,
    meetsFloor: percentX100 >= floorX100,
    failureReason: percentX100 < floorX100
        ? 'covered $covered/$total = ${percentX100 / 100}% is below the floor $floor%'
        : null,
  );
}

double _parseFloor(String content) {
  for (final raw in const LineSplitter().convert(content)) {
    final line = raw.trim();
    if (line.isEmpty || line.startsWith('#')) continue;
    final value = double.tryParse(line);
    if (value != null) return value;
  }
  throw FormatException('no numeric floor line found');
}

void main(List<String> args) {
  if (args.length != 2) {
    stderr.writeln(
      'usage: dart run tool/check_coverage_floor.dart '
      '<coverage/lcov.info> <coverage-floor.txt>',
    );
    exit(2);
  }
  final lcovFile = File(args[0]);
  final floorFile = File(args[1]);

  if (!lcovFile.existsSync() || lcovFile.lengthSync() == 0) {
    stderr.writeln('FAIL: coverage report missing or empty: ${args[0]}');
    exit(1);
  }
  if (!floorFile.existsSync()) {
    stderr.writeln('FAIL: coverage floor file missing: ${args[1]}');
    exit(2);
  }

  final CoverageFloorResult result;
  try {
    result = evaluateCoverage(
      lcovFile.readAsStringSync(),
      floor: _parseFloor(floorFile.readAsStringSync()),
    );
  } on FormatException catch (e) {
    stderr.writeln('FAIL: ${e.message}');
    exit(2);
  }

  stdout.writeln(
    'coverage: ${result.coveredLines}/${result.totalLines} lines '
    '= ${result.percent.toStringAsFixed(2)}%',
  );
  if (!result.meetsFloor) {
    stderr.writeln('FAIL: ${result.failureReason}');
    exit(1);
  }
  stdout.writeln('OK: meets the coverage floor');
}
