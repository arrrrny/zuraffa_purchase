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
  final before = source.substring(lineStart, match.start).trimRight();
  if (before.isEmpty) return true;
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
  var inString = false;
  String? quote;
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
    if (inString) {
      buffer.write(char);
      if (char == r'\') {
        if (next.isNotEmpty) buffer.write(next);
        index += 2;
        continue;
      }
      if (char == quote) inString = false;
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
    if (char == "'" || char == '"') {
      inString = true;
      quote = char;
      buffer.write(char);
      index++;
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
  });
}
