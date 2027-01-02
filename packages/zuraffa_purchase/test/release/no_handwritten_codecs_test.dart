// Release gate for arrrrny/zuraffa_purchase#23: every wire codec in lib/src
// is generated from a Zorphy archetype, never hand-written.
//
// A hand-written `toWire` / `fromWire` / `fromJson` is the drift the kernel's
// rule 7 names: it diverges from the generated codec, loses the clearing
// `copyWith` of a nullable field, and turns every field into a mutant the
// gate has to kill by hand. The generated parts (`*.zorphy.dart`) are the one
// place these members may be declared, and a call site (`document.toWire()`)
// is not a declaration, so both are excluded.
import 'dart:io';

import 'package:test/test.dart';

/// Declarations that must never appear in a hand-written lib/src library.
///
/// Two shapes are declarations:
/// - a named factory constructor (`factory Foo.fromJson(`), matched by the
///   `factory` keyword because the call `Foo.fromJson(` looks the same;
/// - a member or function with a return type (`Map<String, Object?> toWire(`,
///   `static Foo fromWire(`), where the tokens before the name are a type
///   expression rather than an expression prefix (`return `, `= `, `.`, `( `).
final _factoryDeclaration = RegExp(
  r'\bfactory\s+[\w$]+\.(?:fromWire|fromJson)\s*\(',
);
final _namedDeclaration = RegExp(r'\b(?:toWire|fromWire|fromJson)\s*\(');

/// Prefixes that mark what follows as an expression, not a declaration.
const _expressionPrefixes = <String>{
  'return',
  'await',
  'yield',
  'throw',
  'case',
  'else',
  'in',
  'is',
  'as',
};

/// The forbidden declarations in [source], one readable entry per match.
List<String> forbiddenCodecDeclarations(String source) {
  final stripped = _stripComments(source);
  final found = <String>[];
  for (final pattern in [_factoryDeclaration, _namedDeclaration]) {
    for (final match in pattern.allMatches(stripped)) {
      if (pattern == _namedDeclaration && !_isDeclaration(stripped, match)) {
        continue;
      }
      final line =
          '\n'.allMatches(stripped.substring(0, match.start)).length + 1;
      found.add('line $line: ${match.group(0)}');
    }
  }
  return found;
}

/// Whether the codec [match] in [source] is a declaration rather than a call.
bool _isDeclaration(String source, RegExpMatch match) {
  final lineStart = source.lastIndexOf('\n', match.start) + 1;
  var before = source.substring(lineStart, match.start).trimRight();
  if (before.isEmpty) {
    // The codec starts the line: the previous non-empty line decides. A
    // `return` (or `=`, `(`, …) on its own line makes `toWire();` a call,
    // not a declaration.
    final head = source.substring(0, lineStart).trimRight();
    if (head.isEmpty) return true;
    before = head.substring(head.lastIndexOf('\n') + 1).trim();
    if (before.isEmpty) return true;
  }
  if (before.endsWith('.') ||
      before.endsWith('=') ||
      before.endsWith('(') ||
      before.endsWith(',') ||
      before.endsWith('[') ||
      before.endsWith(':')) {
    return false;
  }
  final lastWord = RegExp(r'([A-Za-z_$][\w$]*)$').firstMatch(before)?.group(1);
  return lastWord == null || !_expressionPrefixes.contains(lastWord);
}

/// [source] with line and block comments removed, so prose that names a
/// codec (a doc comment, a commented-out implementation) never trips the
/// gate.
String _stripComments(String source) {
  final buffer = StringBuffer();
  var index = 0;
  var inLine = false;
  var inBlock = false;
  // The closing delimiter of the string being read: `'`, `"`, `'''` or `"""`.
  String? quote;
  var raw = false;
  while (index < source.length) {
    final char = source[index];
    final next = index + 1 < source.length ? source[index + 1] : '';
    if (inLine) {
      if (char == '\n') {
        inLine = false;
        buffer.write(char);
      }
      index++;
      continue;
    }
    if (inBlock) {
      if (char == '*' && next == '/') {
        inBlock = false;
        index += 2;
        continue;
      }
      if (char == '\n') buffer.write(char);
      index++;
      continue;
    }
    if (quote != null) {
      if (!raw && char == r'\') {
        buffer.write(char);
        if (next.isNotEmpty) buffer.write(next);
        index += 2;
        continue;
      }
      if (source.startsWith(quote, index)) {
        buffer.write(quote);
        index += quote.length;
        quote = null;
        continue;
      }
      buffer.write(char);
      index++;
      continue;
    }
    if (char == '/' && next == '/') {
      inLine = true;
      index += 2;
      continue;
    }
    if (char == '/' && next == '*') {
      inBlock = true;
      index += 2;
      continue;
    }
    final previous = index > 0 ? source[index - 1] : '';
    final rawPrefix =
        char == 'r' &&
        !RegExp(r'[\w$]').hasMatch(previous) &&
        (next == "'" || next == '"');
    final quoteAt = rawPrefix ? index + 1 : index;
    final delimiter = quoteAt < source.length ? source[quoteAt] : '';
    if (delimiter == "'" || delimiter == '"') {
      final triple = source.startsWith(
        '$delimiter$delimiter$delimiter',
        quoteAt,
      );
      quote = triple ? '$delimiter$delimiter$delimiter' : delimiter;
      raw = rawPrefix;
      if (rawPrefix) buffer.write('r');
      buffer.write(quote);
      index = quoteAt + quote.length;
      continue;
    }
    buffer.write(char);
    index++;
  }
  return buffer.toString();
}

bool _isGenerated(String path) =>
    path.endsWith('.zorphy.dart') ||
    path.endsWith('.g.dart') ||
    path.endsWith('.freezed.dart');

/// The projection types whose generated `toWire()` carries no sensitive-field
/// guard: outside their defining file only `toSafeWire()` may reach the wire.
const guardedProjectionTypes = <String>{
  'PurchaseTelemetryEvent',
  'PurchaseUiScreenDocument',
};

/// The unguarded `toWire()` calls on a guarded projection type in [source],
/// one readable entry per call.
///
/// The receiver is resolved by a small declaration scan: a variable or
/// parameter typed as a guarded projection, one assigned from its
/// constructor/factory, or one derived from it through `copyWith`. A wire call
/// chained straight off the type name is flagged too. The scan errs strict: a
/// false positive is a test to rename, a false negative is the guard the
/// review asked for silently missing.
List<String> unguardedProjectionWireCalls(String source) {
  final stripped = _stripComments(source);
  final type = guardedProjectionTypes.join('|');
  final receivers = <String>{};
  for (final match in RegExp(
    '\\b(?:$type)\\b\\s*(?:<[^>]*>)?\\s+([A-Za-z_\$][\\w\$]*)',
  ).allMatches(stripped)) {
    receivers.add(match.group(1)!);
  }
  for (final match in RegExp(
    '\\b([A-Za-z_\$][\\w\$]*)\\s*=\\s*(?:$type)\\s*\\.',
  ).allMatches(stripped)) {
    receivers.add(match.group(1)!);
  }
  // Function declarations returning a guarded projection: a call to one is a
  // receiver even without a type annotation (`final x = buildEvent();`).
  final guardedFunctions = <String>{};
  for (final match in RegExp(
    '^\\s*(?:static\\s+|external\\s+)?(?:$type)\\s+([A-Za-z_\$][\\w\$]*)\\s*(?:<[^>]*>)?\\s*\\(',
    multiLine: true,
  ).allMatches(stripped)) {
    guardedFunctions.add(match.group(1)!);
  }
  var changed = true;
  while (changed) {
    changed = false;
    for (final match in RegExp(
      '\\b([A-Za-z_\$][\\w\$]*)\\s*=\\s*([A-Za-z_\$][\\w\$]*)\\s*\\.copyWith\\(',
    ).allMatches(stripped)) {
      if (receivers.contains(match.group(2)) &&
          receivers.add(match.group(1)!)) {
        changed = true;
      }
    }
    // A call to a guarded-returning function is a receiver.
    for (final match in RegExp(
      '\\b([A-Za-z_\$][\\w\$]*)\\s*=\\s*([A-Za-z_\$][\\w\$]*)\\s*\\(',
    ).allMatches(stripped)) {
      if (guardedFunctions.contains(match.group(2)!) &&
          receivers.add(match.group(1)!)) {
        changed = true;
      }
    }
    // A collection literal holding a receiver (or a guarded construction)
    // makes the container a receiver, so its elements are trackable.
    for (final match in RegExp(
      '\\b([A-Za-z_\$][\\w\$]*)\\s*=\\s*(?:<[^>]*>)?\\[([^\\]]*)\\]',
    ).allMatches(stripped)) {
      final guarded = match
          .group(2)!
          .split(',')
          .map((element) => element.trim())
          .any(
            (element) =>
                receivers.contains(element) ||
                RegExp('^(?:$type)\\s*\\.').hasMatch(element),
          );
      if (guarded && receivers.add(match.group(1)!)) {
        changed = true;
      }
    }
  }
  final found = <String>[];
  for (final match in RegExp(
    '([A-Za-z_\$][\\w\$]*)\\s*\\.toWire\\s*\\(',
  ).allMatches(stripped)) {
    if (!receivers.contains(match.group(1))) continue;
    found.add(_lineEntry(stripped, match.start, match.group(0)!));
  }
  // Element/field access off a receiver collection: `events[0].toWire()`,
  // `events.list.first.toWire()` — the bare rule above only sees a bare
  // identifier, so the chain's base is checked here.
  for (final match in RegExp(
    '([A-Za-z_\$][\\w\$]*)\\s*(?:\\[[^\\]]*\\]|\\.[A-Za-z_\$][\\w\$]*)+\\.toWire\\s*\\(',
  ).allMatches(stripped)) {
    if (!receivers.contains(match.group(1))) continue;
    found.add(_lineEntry(stripped, match.start, match.group(0)!));
  }
  for (final match in RegExp(
    '(?:$type)\\b[^;\\n]*\\.toWire\\s*\\(',
  ).allMatches(stripped)) {
    found.add(_lineEntry(stripped, match.start, match.group(0)!));
  }
  return found;
}

String _lineEntry(String source, int offset, String text) =>
    'line ${'\n'.allMatches(source.substring(0, offset)).length + 1}: $text';

void main() {
  group('lib/src carries no hand-written wire codec', () {
    test('every toWire/fromWire/fromJson is generated', () {
      final root = Directory('lib/src');
      expect(root.existsSync(), isTrue, reason: 'run from the package root');

      final scanned = <String>[];
      final offenders = <String>[];
      for (final entity in root.listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        if (_isGenerated(entity.path)) continue;
        scanned.add(entity.path);
        for (final declaration in forbiddenCodecDeclarations(
          entity.readAsStringSync(),
        )) {
          offenders.add('${entity.path} $declaration');
        }
      }

      expect(
        scanned.length,
        greaterThanOrEqualTo(15),
        reason: 'the scan must walk the hand-written surface, not an empty dir',
      );
      expect(
        offenders,
        isEmpty,
        reason:
            'declare a Zorphy archetype and let the generator emit the codec '
            'instead of hand-writing one',
      );
    });
  });

  group('the scanner itself', () {
    test('flags every hand-written declaration shape', () {
      final found = forbiddenCodecDeclarations('''
Map<String, Object?> toWire() => {};
factory Foo.fromJson(Map<String, Object?> json) => Foo();
static Foo fromWire(Map<String, Object?> wire) => Foo();
factory Foo.fromWire(Map<String, Object?> wire) => Foo();
''');
      expect(found, hasLength(4), reason: found.join('\n'));
    });

    test('passes generated codecs, call sites and prose', () {
      final found = forbiddenCodecDeclarations('''
/// The generated toWire() and fromJson() live in the part.
final wire = document.toWire();
final value = Foo.fromWire(wire).getOrThrow();
final decoded = jsonDecode(raw);
// a commented-out Map<String, Object?> toWire() => {};
''');
      expect(found, isEmpty, reason: found.join('\n'));
    });

    test('passes a guarded wrapper that returns the generated wire', () {
      final found = forbiddenCodecDeclarations('''
Map<String, Object?> toSafeWire() {
  assertNoSensitiveFields(attributes);
  return toWire();
}
''');
      expect(found, isEmpty, reason: found.join('\n'));
    });

    test('passes a codec that starts the line after an expression prefix', () {
      final found = forbiddenCodecDeclarations('''
Map<String, Object?> wire() {
  return
      toWire();
}
''');
      expect(found, isEmpty, reason: found.join('\n'));
    });

    test('lexes triple-quoted strings instead of toggling on each quote', () {
      final found = forbiddenCodecDeclarations("""
final sql = '''
-- it's a comment
''';
Map<String, Object?> toWire() => {};
""");
      expect(found, hasLength(1), reason: found.join('\n'));
    });
  });

  group('the projection types expose only the guarded wire path', () {
    test('no unguarded toWire() outside purchase_telemetry.dart', () {
      final root = Directory('lib/src');
      expect(root.existsSync(), isTrue, reason: 'run from the package root');

      final offenders = <String>[];
      for (final entity in root.listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        if (_isGenerated(entity.path)) continue;
        if (entity.path == 'lib/src/purchase_telemetry.dart') continue;
        for (final call in unguardedProjectionWireCalls(
          entity.readAsStringSync(),
        )) {
          offenders.add('${entity.path} $call');
        }
      }

      expect(
        offenders,
        isEmpty,
        reason:
            'the projection wire skips assertNoSensitiveFields: call '
            'toSafeWire() instead of toWire()',
      );
    });

    test('flags a projection that keeps calling toWire()', () {
      final found = unguardedProjectionWireCalls('''
final event = PurchaseTelemetryEvent.fromTrusted(
  name: 'purchase.entitlement.changed',
  attributes: {},
);
final wire = event.toWire();
void send(PurchaseUiScreenDocument document) {
  final ui = document.copyWith(screenId: 'other');
  final map = ui.toWire();
}
''');
      expect(found, hasLength(2), reason: found.join('\n'));
    });

    test('passes the guarded wrappers and unguarded types', () {
      final found = unguardedProjectionWireCalls('''
final safe = event.toSafeWire();
final snapshotWire = snapshot.toWire();
Map<String, Object?> toSafeWire() {
  final wire = toWire();
  return wire;
}
''');
      expect(found, isEmpty, reason: found.join('\n'));
    });
  });

  group(
    'receiver tracking follows function returns and collection elements',
    () {
      test('flags a receiver returned from a guarded-projection function', () {
        final found = unguardedProjectionWireCalls('''
PurchaseTelemetryEvent buildEvent() {
  return PurchaseTelemetryEvent.fromTrusted(name: 'x', attributes: {});
}
final event = buildEvent();
final wire = event.toWire();
''');
        expect(found, hasLength(1), reason: found.join('\n'));
      });

      test('flags a toWire() on an element of a collection of projections', () {
        final found = unguardedProjectionWireCalls('''
final event = PurchaseTelemetryEvent.fromTrusted(name: 'x', attributes: {});
final events = [event];
final wire = events[0].toWire();
''');
        expect(found, hasLength(1), reason: found.join('\n'));
      });
    },
  );
}
