// dart format width=80
part of 'entitlement_document.dart';

// ignore_for_file: type=lint
final class _ZorphyCopyWithSentinel {
  const _ZorphyCopyWithSentinel();
}

const Object _sentinel = _ZorphyCopyWithSentinel();
bool _zorphyCopyWithIdentical(Object? a, Object? b) {
  return identical(a, b);
}

final class EntitlementEntry
    implements ZorphyValueBase, ZorphyBoundedWireEncodable {
  const EntitlementEntry.fromTrusted({
    required this.productId,
    required this.state,
    required this.grantedAt,
    this.expiresAt,
  });

  final String productId;

  final EntitlementState state;

  final int grantedAt;

  final int? expiresAt;

  static const EntitlementEntryLenses lenses = EntitlementEntryLenses();

  static const ZorphyValueDescriptor<EntitlementEntry> descriptor =
      _EntitlementEntryDescriptor._();

  static const String productIdPointer = '/productId';

  static const String statePointer = '/state';

  static const String grantedAtPointer = '/grantedAt';

  static const String expiresAtPointer = '/expiresAt';

  EntitlementEntryCopyWith get copyWith => _EntitlementEntryCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is EntitlementEntry &&
        this.productId == other.productId &&
        this.state == other.state &&
        this.grantedAt == other.grantedAt &&
        this.expiresAt == other.expiresAt;
  }

  @override
  int get hashCode => Object.hashAll([productId, state, grantedAt, expiresAt]);

  @override
  String toString() =>
      'EntitlementEntry(productId: ${productId}, state: ${state}, grantedAt: ${grantedAt}, expiresAt: ${expiresAt})';

  static ZorphyBoundaryResult<EntitlementEntry> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
    int depth = 0,
    int maxDepth = 64,
  }) {
    final violations = <FieldViolation>[];
    var rawMap = raw;
    final persistedVersion = rawMap['schemaVersion'] ?? 1;
    if (persistedVersion is! int) {
      violations.add(
        FieldViolation(
          path: '/schemaVersion',
          expected: 'int',
          actual: _boundaryDescribe(persistedVersion),
        ),
      );
    } else if (persistedVersion > 1) {
      violations.add(
        FieldViolation(
          path: '/schemaVersion',
          expected: 'int <= 1',
          actual: _boundaryDescribe(persistedVersion),
        ),
      );
    } else if (persistedVersion < 1) {
      rawMap = rawMap;
    }
    if (rawMap.containsKey('schemaVersion')) {
      rawMap = Map<String, Object?>.of(rawMap)..remove('schemaVersion');
    }
    if (depth > maxDepth) {
      return BoundaryErr<EntitlementEntry>(
        targetType: 'EntitlementEntry',
        violations: <FieldViolation>[
          FieldViolation(
            path: '',
            expected: 'depth <= $maxDepth',
            actual: 'depth $depth',
            code: 'max_depth_exceeded',
          ),
        ],
      );
    }
    if (mode == ZorphyWireMode.strict) {
      for (final key in rawMap.keys) {
        if (!<String>{
          'productId',
          'state',
          'grantedAt',
          'expiresAt',
        }.contains(key)) {
          violations.add(
            FieldViolation(
              path: '/${ZorphyPatchWire.pointerToken(key)}',
              expected: 'a declared field',
              actual: 'unknown key',
              code: 'unknown_field',
            ),
          );
        }
      }
    }
    final Object? raw_productId = rawMap['productId'];
    final String? _productId = _boundaryAs<String>(
      raw_productId,
      productIdPointer,
      violations,
    );
    final Object? raw_state = rawMap['state'];
    final EntitlementState? _state =
        ZorphyPatchWire.enumByName<EntitlementState>(
          EntitlementState.values,
          raw_state,
          statePointer,
          violations,
        );
    final Object? raw_grantedAt = rawMap['grantedAt'];
    final int? _grantedAt = _boundaryAs<int>(
      raw_grantedAt,
      grantedAtPointer,
      violations,
    );
    final Object? raw_expiresAt = rawMap['expiresAt'];
    int? _expiresAt;
    if (raw_expiresAt != null) {
      _expiresAt = _boundaryAs<int>(
        raw_expiresAt,
        expiresAtPointer,
        violations,
      );
    }
    if (violations.isNotEmpty) {
      return BoundaryErr<EntitlementEntry>(
        targetType: 'EntitlementEntry',
        violations: violations,
      );
    }
    return BoundaryOk<EntitlementEntry>(
      EntitlementEntry.fromTrusted(
        productId: _productId!,
        state: _state!,
        grantedAt: _grantedAt!,
        expiresAt: _expiresAt,
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding EntitlementEntry',
      );
    }
    final map = <String, Object?>{};
    map['productId'] = this.productId;
    map['state'] = EnumName(this.state).name;
    map['grantedAt'] = this.grantedAt;
    final _expiresAt = this.expiresAt;
    if (_expiresAt != null) {
      map['expiresAt'] = _expiresAt;
    }
    return map;
  }

  static ZorphyBoundaryResult<EntitlementEntry> fromJson(
    Map<String, dynamic> json,
  ) {
    return EntitlementEntry.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [EntitlementEntry].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<EntitlementEntry, Object?>? resolvePath(String pointer) {
    return switch (pointer) {
      productIdPointer => ZorphyLens<EntitlementEntry, Object?>(
        path: productIdPointer,
        get: (root) => root.productId,
        set: (root, value) => root.copyWith(productId: value as String),
      ),
      statePointer => ZorphyLens<EntitlementEntry, Object?>(
        path: statePointer,
        get: (root) => root.state,
        set: (root, value) => root.copyWith(state: value as EntitlementState),
      ),
      grantedAtPointer => ZorphyLens<EntitlementEntry, Object?>(
        path: grantedAtPointer,
        get: (root) => root.grantedAt,
        set: (root, value) => root.copyWith(grantedAt: value as int),
      ),
      expiresAtPointer => ZorphyLens<EntitlementEntry, Object?>(
        path: expiresAtPointer,
        get: (root) => root.expiresAt,
        set: (root, value) => root.copyWith(expiresAt: value as int?),
      ),
      _ => null,
    };
  }
}

abstract interface class EntitlementEntryCopyWith {
  EntitlementEntry call({
    String? productId,
    EntitlementState? state,
    int? grantedAt,
    Object? expiresAt = _sentinel,
  });
}

final class _EntitlementEntryCopyWith implements EntitlementEntryCopyWith {
  const _EntitlementEntryCopyWith(this._value);

  final EntitlementEntry _value;

  @override
  EntitlementEntry call({
    Object? productId,
    Object? state,
    Object? grantedAt,
    Object? expiresAt = _sentinel,
  }) {
    _value;
    return EntitlementEntry.fromTrusted(
      productId: productId == null ? _value.productId : productId as String,
      state: state == null ? _value.state : state as EntitlementState,
      grantedAt: grantedAt == null ? _value.grantedAt : grantedAt as int,
      expiresAt: _zorphyCopyWithIdentical(expiresAt, _sentinel)
          ? _value.expiresAt
          : expiresAt as int?,
    );
  }
}

class EntitlementEntryMockData {
  EntitlementEntryMockData._();

  static EntitlementEntry single({int seed = 0, int depth = 0}) {
    return EntitlementEntry.fromTrusted(
      productId: 'productid-${seed}',
      state: EntitlementState.values[seed % EntitlementState.values.length],
      grantedAt: seed % 97 + 302,
      expiresAt: seed % 97 + 919,
    );
  }

  static EntitlementEntry? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<EntitlementEntry> list({int count = 10}) {
    return List<EntitlementEntry>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

class EntitlementEntryWireFixtures {
  EntitlementEntryWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return EntitlementEntryMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(Map<String, Object?>.of(base)..remove('productId'));
    maps.add(Map<String, Object?>.of(base)..['productId'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('state'));
    maps.add(Map<String, Object?>.of(base)..remove('grantedAt'));
    maps.add(Map<String, Object?>.of(base)..['grantedAt'] = 'not-an-int');
    maps.add(Map<String, Object?>.of(base)..['expiresAt'] = 'not-an-int');
    return maps;
  }
}

final class EntitlementDocument
    implements ZorphyValueBase, ZorphyBoundedWireEncodable {
  EntitlementDocument.fromTrusted({
    required this.userId,
    required this.revision,
    required this.generatedAt,
    required Map<String, EntitlementEntry> entries,
  }) : entries = Map<String, EntitlementEntry>.unmodifiable(entries);

  final String userId;

  final int revision;

  final int generatedAt;

  final Map<String, EntitlementEntry> entries;

  static const EntitlementDocumentLenses lenses = EntitlementDocumentLenses();

  static const ZorphyValueDescriptor<EntitlementDocument> descriptor =
      _EntitlementDocumentDescriptor._();

  static const String userIdPointer = '/userId';

  static const String revisionPointer = '/revision';

  static const String generatedAtPointer = '/generatedAt';

  static const String entriesPointer = '/entries';

  EntitlementDocumentCopyWith get copyWith =>
      _EntitlementDocumentCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is EntitlementDocument &&
        this.userId == other.userId &&
        this.revision == other.revision &&
        this.generatedAt == other.generatedAt &&
        ZorphyCollections.equals(this.entries, other.entries);
  }

  @override
  int get hashCode => Object.hashAll([
    userId,
    revision,
    generatedAt,
    ZorphyCollections.hash(entries),
  ]);

  @override
  String toString() =>
      'EntitlementDocument(userId: ${userId}, revision: ${revision}, generatedAt: ${generatedAt}, entries: ${entries})';

  static ZorphyBoundaryResult<EntitlementDocument> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
    int depth = 0,
    int maxDepth = 64,
  }) {
    final violations = <FieldViolation>[];
    var rawMap = raw;
    final persistedVersion = rawMap['schemaVersion'] ?? 1;
    if (persistedVersion is! int) {
      violations.add(
        FieldViolation(
          path: '/schemaVersion',
          expected: 'int',
          actual: _boundaryDescribe(persistedVersion),
        ),
      );
    } else if (persistedVersion > 1) {
      violations.add(
        FieldViolation(
          path: '/schemaVersion',
          expected: 'int <= 1',
          actual: _boundaryDescribe(persistedVersion),
        ),
      );
    } else if (persistedVersion < 1) {
      rawMap = rawMap;
    }
    if (rawMap.containsKey('schemaVersion')) {
      rawMap = Map<String, Object?>.of(rawMap)..remove('schemaVersion');
    }
    if (depth > maxDepth) {
      return BoundaryErr<EntitlementDocument>(
        targetType: 'EntitlementDocument',
        violations: <FieldViolation>[
          FieldViolation(
            path: '',
            expected: 'depth <= $maxDepth',
            actual: 'depth $depth',
            code: 'max_depth_exceeded',
          ),
        ],
      );
    }
    if (mode == ZorphyWireMode.strict) {
      for (final key in rawMap.keys) {
        if (!<String>{
          'userId',
          'revision',
          'generatedAt',
          'entries',
        }.contains(key)) {
          violations.add(
            FieldViolation(
              path: '/${ZorphyPatchWire.pointerToken(key)}',
              expected: 'a declared field',
              actual: 'unknown key',
              code: 'unknown_field',
            ),
          );
        }
      }
    }
    final Object? raw_userId = rawMap['userId'];
    final String? _userId = _boundaryAs<String>(
      raw_userId,
      userIdPointer,
      violations,
    );
    final Object? raw_revision = rawMap['revision'];
    final int? _revision = _boundaryAs<int>(
      raw_revision,
      revisionPointer,
      violations,
    );
    final Object? raw_generatedAt = rawMap['generatedAt'];
    final int? _generatedAt = _boundaryAs<int>(
      raw_generatedAt,
      generatedAtPointer,
      violations,
    );
    final Object? raw_entries = rawMap['entries'];
    Map<String, EntitlementEntry>? _entries;
    final map_entries = _boundaryObject(
      raw_entries,
      entriesPointer,
      violations,
    );
    if (map_entries != null) {
      final decoded_entries = <String, EntitlementEntry>{};
      for (final entry in map_entries.entries) {
        final path_entries =
            entriesPointer + '/' + ZorphyPatchWire.pointerToken(entry.key);
        final element_entries = _boundaryObject(
          map_entries[entry.key],
          path_entries,
          violations,
        );
        if (element_entries != null) {
          EntitlementEntry.fromWire(
            element_entries,
            mode: mode,
            depth: depth + 1,
            maxDepth: maxDepth,
          ).fold(
            (value) => decoded_entries[entry.key] = value,
            (error) => violations.addAll(
              _boundaryPrefix(error.violations, path_entries),
            ),
          );
        }
      }
      _entries = decoded_entries;
    }
    if (violations.isNotEmpty) {
      return BoundaryErr<EntitlementDocument>(
        targetType: 'EntitlementDocument',
        violations: violations,
      );
    }
    return BoundaryOk<EntitlementDocument>(
      EntitlementDocument.fromTrusted(
        userId: _userId!,
        revision: _revision!,
        generatedAt: _generatedAt!,
        entries: _entries!,
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding EntitlementDocument',
      );
    }
    final map = <String, Object?>{};
    map['userId'] = this.userId;
    map['revision'] = this.revision;
    map['generatedAt'] = this.generatedAt;
    map['entries'] = this.entries.map(
      (key, e) => MapEntry(key, e.toWire(depth: depth + 1, maxDepth: maxDepth)),
    );
    return map;
  }

  static ZorphyBoundaryResult<EntitlementDocument> fromJson(
    Map<String, dynamic> json,
  ) {
    return EntitlementDocument.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [EntitlementDocument].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<EntitlementDocument, Object?>? resolvePath(String pointer) {
    return switch (pointer) {
      userIdPointer => ZorphyLens<EntitlementDocument, Object?>(
        path: userIdPointer,
        get: (root) => root.userId,
        set: (root, value) => root.copyWith(userId: value as String),
      ),
      revisionPointer => ZorphyLens<EntitlementDocument, Object?>(
        path: revisionPointer,
        get: (root) => root.revision,
        set: (root, value) => root.copyWith(revision: value as int),
      ),
      generatedAtPointer => ZorphyLens<EntitlementDocument, Object?>(
        path: generatedAtPointer,
        get: (root) => root.generatedAt,
        set: (root, value) => root.copyWith(generatedAt: value as int),
      ),
      entriesPointer => ZorphyLens<EntitlementDocument, Object?>(
        path: entriesPointer,
        get: (root) => root.entries,
        set: (root, value) =>
            root.copyWith(entries: value as Map<String, EntitlementEntry>),
      ),
      _ => null,
    };
  }
}

abstract interface class EntitlementDocumentCopyWith {
  EntitlementDocument call({
    String? userId,
    int? revision,
    int? generatedAt,
    Map<String, EntitlementEntry>? entries,
  });
}

final class _EntitlementDocumentCopyWith
    implements EntitlementDocumentCopyWith {
  const _EntitlementDocumentCopyWith(this._value);

  final EntitlementDocument _value;

  @override
  EntitlementDocument call({
    Object? userId,
    Object? revision,
    Object? generatedAt,
    Object? entries,
  }) {
    _value;
    return EntitlementDocument.fromTrusted(
      userId: userId == null ? _value.userId : userId as String,
      revision: revision == null ? _value.revision : revision as int,
      generatedAt: generatedAt == null
          ? _value.generatedAt
          : generatedAt as int,
      entries: entries == null
          ? _value.entries
          : entries as Map<String, EntitlementEntry>,
    );
  }
}

class EntitlementDocumentMockData {
  EntitlementDocumentMockData._();

  static EntitlementDocument single({int seed = 0, int depth = 0}) {
    if (depth > 8) {
      throw UnsupportedError(
        'EntitlementDocumentMockData cannot seed a cyclic contract graph: the nested chain is deeper than 8 levels',
      );
    }
    return EntitlementDocument.fromTrusted(
      userId: 'userid-${seed}',
      revision: seed % 97 + 379,
      generatedAt: seed % 97 + 834,
      entries: {
        'entries-${seed}': ?EntitlementEntryMockData.maybeSingle(
          seed: seed,
          depth: depth + 1,
        ),
      },
    );
  }

  static EntitlementDocument? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<EntitlementDocument> list({int count = 10}) {
    return List<EntitlementDocument>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

class EntitlementDocumentWireFixtures {
  EntitlementDocumentWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return EntitlementDocumentMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(Map<String, Object?>.of(base)..remove('userId'));
    maps.add(Map<String, Object?>.of(base)..['userId'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('revision'));
    maps.add(Map<String, Object?>.of(base)..['revision'] = 'not-an-int');
    maps.add(Map<String, Object?>.of(base)..remove('generatedAt'));
    maps.add(Map<String, Object?>.of(base)..['generatedAt'] = 'not-an-int');
    maps.add(Map<String, Object?>.of(base)..remove('entries'));
    maps.add(Map<String, Object?>.of(base)..['entries'] = 'not-a-map');
    return maps;
  }
}

String _boundaryDescribe(Object? value) {
  if (value == null) {
    return 'null';
  }
  final text = value.toString();
  final clipped = text.length > 60 ? '${text.substring(0, 60)}…' : text;
  return '${value.runtimeType} ("$clipped")';
}

List<FieldViolation> _boundaryPrefix(
  List<FieldViolation> violations,
  String path,
) {
  return violations
      .map(
        (violation) => FieldViolation(
          path: path + violation.path,
          expected: violation.expected,
          actual: violation.actual,
          code: violation.code,
        ),
      )
      .toList();
}

T? _boundaryAs<T>(Object? value, String path, List<FieldViolation> violations) {
  if (value is T) {
    return value;
  }
  violations.add(
    FieldViolation(
      path: path,
      expected: '$T',
      actual: _boundaryDescribe(value),
    ),
  );
  return null;
}

Map<String, Object?>? _boundaryObject(
  Object? value,
  String path,
  List<FieldViolation> violations,
) {
  if (value is Map<String, Object?>) {
    return value;
  }
  violations.add(
    FieldViolation(
      path: path,
      expected: 'Map<String, Object?>',
      actual: _boundaryDescribe(value),
    ),
  );
  return null;
}

/// Typed lenses over [EntitlementEntry] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `EntitlementEntry.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class EntitlementEntryLenses {
  const EntitlementEntryLenses();

  ZorphyLens<EntitlementEntry, String> get productId =>
      const ZorphyLens<EntitlementEntry, String>(
        path: EntitlementEntry.productIdPointer,
        get: _getProductId,
        set: _setProductId,
      );

  static String _getProductId(EntitlementEntry root) => root.productId;

  static EntitlementEntry _setProductId(EntitlementEntry root, String value) =>
      root.copyWith(productId: value);

  ZorphyLens<EntitlementEntry, EntitlementState> get state =>
      const ZorphyLens<EntitlementEntry, EntitlementState>(
        path: EntitlementEntry.statePointer,
        get: _getState,
        set: _setState,
      );

  static EntitlementState _getState(EntitlementEntry root) => root.state;

  static EntitlementEntry _setState(
    EntitlementEntry root,
    EntitlementState value,
  ) => root.copyWith(state: value);

  ZorphyLens<EntitlementEntry, int> get grantedAt =>
      const ZorphyLens<EntitlementEntry, int>(
        path: EntitlementEntry.grantedAtPointer,
        get: _getGrantedAt,
        set: _setGrantedAt,
      );

  static int _getGrantedAt(EntitlementEntry root) => root.grantedAt;

  static EntitlementEntry _setGrantedAt(EntitlementEntry root, int value) =>
      root.copyWith(grantedAt: value);

  ZorphyLens<EntitlementEntry, int?> get expiresAt =>
      const ZorphyLens<EntitlementEntry, int?>(
        path: EntitlementEntry.expiresAtPointer,
        get: _getExpiresAt,
        set: _setExpiresAt,
      );

  static int? _getExpiresAt(EntitlementEntry root) => root.expiresAt;

  static EntitlementEntry _setExpiresAt(EntitlementEntry root, int? value) =>
      root.copyWith(expiresAt: value);
}

/// Typed lenses over [EntitlementDocument] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `EntitlementDocument.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class EntitlementDocumentLenses {
  const EntitlementDocumentLenses();

  ZorphyLens<EntitlementDocument, String> get userId =>
      const ZorphyLens<EntitlementDocument, String>(
        path: EntitlementDocument.userIdPointer,
        get: _getUserId,
        set: _setUserId,
      );

  static String _getUserId(EntitlementDocument root) => root.userId;

  static EntitlementDocument _setUserId(
    EntitlementDocument root,
    String value,
  ) => root.copyWith(userId: value);

  ZorphyLens<EntitlementDocument, int> get revision =>
      const ZorphyLens<EntitlementDocument, int>(
        path: EntitlementDocument.revisionPointer,
        get: _getRevision,
        set: _setRevision,
      );

  static int _getRevision(EntitlementDocument root) => root.revision;

  static EntitlementDocument _setRevision(
    EntitlementDocument root,
    int value,
  ) => root.copyWith(revision: value);

  ZorphyLens<EntitlementDocument, int> get generatedAt =>
      const ZorphyLens<EntitlementDocument, int>(
        path: EntitlementDocument.generatedAtPointer,
        get: _getGeneratedAt,
        set: _setGeneratedAt,
      );

  static int _getGeneratedAt(EntitlementDocument root) => root.generatedAt;

  static EntitlementDocument _setGeneratedAt(
    EntitlementDocument root,
    int value,
  ) => root.copyWith(generatedAt: value);

  ZorphyLens<EntitlementDocument, Map<String, EntitlementEntry>> get entries =>
      const ZorphyLens<EntitlementDocument, Map<String, EntitlementEntry>>(
        path: EntitlementDocument.entriesPointer,
        get: _getEntries,
        set: _setEntries,
      );

  static Map<String, EntitlementEntry> _getEntries(EntitlementDocument root) =>
      root.entries;

  static EntitlementDocument _setEntries(
    EntitlementDocument root,
    Map<String, EntitlementEntry> value,
  ) => root.copyWith(entries: value);
}

/// Typed field descriptors over [EntitlementEntry] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `EntitlementEntryFields.all`.
abstract final class EntitlementEntryFields {
  static const ZorphyField<EntitlementEntry, String> productId =
      ZorphyField<EntitlementEntry, String>(
        name: 'productId',
        jsonKey: 'productId',
        pointer: EntitlementEntry.productIdPointer,
        get: _getProductId,
        set: _setProductId,
      );

  static const ZorphyField<EntitlementEntry, EntitlementState> state =
      ZorphyField<EntitlementEntry, EntitlementState>(
        name: 'state',
        jsonKey: 'state',
        pointer: EntitlementEntry.statePointer,
        get: _getState,
        set: _setState,
      );

  static const ZorphyField<EntitlementEntry, int> grantedAt =
      ZorphyField<EntitlementEntry, int>(
        name: 'grantedAt',
        jsonKey: 'grantedAt',
        pointer: EntitlementEntry.grantedAtPointer,
        get: _getGrantedAt,
        set: _setGrantedAt,
      );

  static const ZorphyField<EntitlementEntry, int?> expiresAt =
      ZorphyField<EntitlementEntry, int?>(
        name: 'expiresAt',
        jsonKey: 'expiresAt',
        pointer: EntitlementEntry.expiresAtPointer,
        get: _getExpiresAt,
        set: _setExpiresAt,
      );

  static final List<ZorphyField<EntitlementEntry, Object?>> all =
      List.unmodifiable([
        productId.asObject,
        state.asObject,
        grantedAt.asObject,
        expiresAt.asObject,
      ]);

  static String _getProductId(EntitlementEntry root) => root.productId;

  static EntitlementEntry _setProductId(EntitlementEntry root, String value) =>
      root.copyWith(productId: value);

  static EntitlementState _getState(EntitlementEntry root) => root.state;

  static EntitlementEntry _setState(
    EntitlementEntry root,
    EntitlementState value,
  ) => root.copyWith(state: value);

  static int _getGrantedAt(EntitlementEntry root) => root.grantedAt;

  static EntitlementEntry _setGrantedAt(EntitlementEntry root, int value) =>
      root.copyWith(grantedAt: value);

  static int? _getExpiresAt(EntitlementEntry root) => root.expiresAt;

  static EntitlementEntry _setExpiresAt(EntitlementEntry root, int? value) =>
      root.copyWith(expiresAt: value);
}

/// Typed field descriptors over [EntitlementDocument] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `EntitlementDocumentFields.all`.
abstract final class EntitlementDocumentFields {
  static const ZorphyField<EntitlementDocument, String> userId =
      ZorphyField<EntitlementDocument, String>(
        name: 'userId',
        jsonKey: 'userId',
        pointer: EntitlementDocument.userIdPointer,
        get: _getUserId,
        set: _setUserId,
      );

  static const ZorphyField<EntitlementDocument, int> revision =
      ZorphyField<EntitlementDocument, int>(
        name: 'revision',
        jsonKey: 'revision',
        pointer: EntitlementDocument.revisionPointer,
        get: _getRevision,
        set: _setRevision,
      );

  static const ZorphyField<EntitlementDocument, int> generatedAt =
      ZorphyField<EntitlementDocument, int>(
        name: 'generatedAt',
        jsonKey: 'generatedAt',
        pointer: EntitlementDocument.generatedAtPointer,
        get: _getGeneratedAt,
        set: _setGeneratedAt,
      );

  static const ZorphyField<EntitlementDocument, Map<String, EntitlementEntry>>
  entries = ZorphyField<EntitlementDocument, Map<String, EntitlementEntry>>(
    name: 'entries',
    jsonKey: 'entries',
    pointer: EntitlementDocument.entriesPointer,
    get: _getEntries,
    set: _setEntries,
  );

  static final List<ZorphyField<EntitlementDocument, Object?>> all =
      List.unmodifiable([
        userId.asObject,
        revision.asObject,
        generatedAt.asObject,
        entries.asObject,
      ]);

  static String _getUserId(EntitlementDocument root) => root.userId;

  static EntitlementDocument _setUserId(
    EntitlementDocument root,
    String value,
  ) => root.copyWith(userId: value);

  static int _getRevision(EntitlementDocument root) => root.revision;

  static EntitlementDocument _setRevision(
    EntitlementDocument root,
    int value,
  ) => root.copyWith(revision: value);

  static int _getGeneratedAt(EntitlementDocument root) => root.generatedAt;

  static EntitlementDocument _setGeneratedAt(
    EntitlementDocument root,
    int value,
  ) => root.copyWith(generatedAt: value);

  static Map<String, EntitlementEntry> _getEntries(EntitlementDocument root) =>
      root.entries;

  static EntitlementDocument _setEntries(
    EntitlementDocument root,
    Map<String, EntitlementEntry> value,
  ) => root.copyWith(entries: value);
}

/// The reflection-free value descriptor for [EntitlementEntry] (arrrrny/zorphy#1167).
final class _EntitlementEntryDescriptor
    implements ZorphyValueDescriptor<EntitlementEntry> {
  const _EntitlementEntryDescriptor._();

  static final List<ZorphyDescriptorField<EntitlementEntry, Object?>>
  _descriptorAllFields = [
    (ZorphyDescriptorField<EntitlementEntry, Object?>(
      'productId',
      (entity) => entity.productId,
      (entity, value) => entity.copyWith(productId: value as String),
    )),
    (ZorphyDescriptorField<EntitlementEntry, Object?>(
      'state',
      (entity) => entity.state,
      (entity, value) => entity.copyWith(state: value as EntitlementState),
    )),
    (ZorphyDescriptorField<EntitlementEntry, Object?>(
      'grantedAt',
      (entity) => entity.grantedAt,
      (entity, value) => entity.copyWith(grantedAt: value as int),
    )),
    (ZorphyDescriptorField<EntitlementEntry, Object?>(
      'expiresAt',
      (entity) => entity.expiresAt,
      (entity, value) => entity.copyWith(expiresAt: value as int?),
    )),
  ];

  static final List<String> _descriptorPointers = [
    EntitlementEntry.productIdPointer,
    EntitlementEntry.statePointer,
    EntitlementEntry.grantedAtPointer,
    EntitlementEntry.expiresAtPointer,
  ];

  static final List<String> _descriptorWirePointers = [
    EntitlementEntry.productIdPointer,
    EntitlementEntry.statePointer,
    EntitlementEntry.grantedAtPointer,
    EntitlementEntry.expiresAtPointer,
  ];

  String get typeName {
    return 'EntitlementEntry';
  }

  List<ZorphyDescriptorField<EntitlementEntry, Object?>> get fields {
    return [
      ZorphyDescriptorField<EntitlementEntry, Object?>(
        'productId',
        (entity) => entity.productId,
        (entity, value) => entity.copyWith(productId: value as String),
      ),
      ZorphyDescriptorField<EntitlementEntry, Object?>(
        'state',
        (entity) => entity.state,
        (entity, value) => entity.copyWith(state: value as EntitlementState),
      ),
      ZorphyDescriptorField<EntitlementEntry, Object?>(
        'grantedAt',
        (entity) => entity.grantedAt,
        (entity, value) => entity.copyWith(grantedAt: value as int),
      ),
      ZorphyDescriptorField<EntitlementEntry, Object?>(
        'expiresAt',
        (entity) => entity.expiresAt,
        (entity, value) => entity.copyWith(expiresAt: value as int?),
      ),
    ];
  }

  Map<String, Object?> toWire(EntitlementEntry entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<EntitlementEntry> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return EntitlementEntry.fromWire(raw, mode: mode);
  }

  ZorphyDescriptorField<EntitlementEntry, Object?>? fieldByPath(
    String jsonPointer,
  ) {
    return _descriptorByPointer(jsonPointer);
  }

  static ZorphyDescriptorField<EntitlementEntry, Object?>? _descriptorByPointer(
    String pointer,
  ) {
    final trimmed = pointer.startsWith('/') ? pointer.substring(1) : pointer;
    final tokens = trimmed
        .split('/')
        .map((t) => t.replaceAll('~1', '/').replaceAll('~0', '~'))
        .toList();
    final canonical = '/${tokens.join('/')}';
    for (var i = 0; i < _descriptorAllFields.length; i++) {
      if (_descriptorPointers[i] == canonical ||
          _descriptorWirePointers[i] == canonical) {
        return _descriptorAllFields[i];
      }
    }
    return null;
  }
}

/// The reflection-free value descriptor for [EntitlementDocument] (arrrrny/zorphy#1167).
final class _EntitlementDocumentDescriptor
    implements ZorphyValueDescriptor<EntitlementDocument> {
  const _EntitlementDocumentDescriptor._();

  static final List<ZorphyDescriptorField<EntitlementDocument, Object?>>
  _descriptorAllFields = [
    (ZorphyDescriptorField<EntitlementDocument, Object?>(
      'userId',
      (entity) => entity.userId,
      (entity, value) => entity.copyWith(userId: value as String),
    )),
    (ZorphyDescriptorField<EntitlementDocument, Object?>(
      'revision',
      (entity) => entity.revision,
      (entity, value) => entity.copyWith(revision: value as int),
    )),
    (ZorphyDescriptorField<EntitlementDocument, Object?>(
      'generatedAt',
      (entity) => entity.generatedAt,
      (entity, value) => entity.copyWith(generatedAt: value as int),
    )),
    (ZorphyDescriptorField<EntitlementDocument, Object?>(
      'entries',
      (entity) => entity.entries,
      (entity, value) =>
          entity.copyWith(entries: value as Map<String, EntitlementEntry>),
    )),
  ];

  static final List<String> _descriptorPointers = [
    EntitlementDocument.userIdPointer,
    EntitlementDocument.revisionPointer,
    EntitlementDocument.generatedAtPointer,
    EntitlementDocument.entriesPointer,
  ];

  static final List<String> _descriptorWirePointers = [
    EntitlementDocument.userIdPointer,
    EntitlementDocument.revisionPointer,
    EntitlementDocument.generatedAtPointer,
    EntitlementDocument.entriesPointer,
  ];

  String get typeName {
    return 'EntitlementDocument';
  }

  List<ZorphyDescriptorField<EntitlementDocument, Object?>> get fields {
    return [
      ZorphyDescriptorField<EntitlementDocument, Object?>(
        'userId',
        (entity) => entity.userId,
        (entity, value) => entity.copyWith(userId: value as String),
      ),
      ZorphyDescriptorField<EntitlementDocument, Object?>(
        'revision',
        (entity) => entity.revision,
        (entity, value) => entity.copyWith(revision: value as int),
      ),
      ZorphyDescriptorField<EntitlementDocument, Object?>(
        'generatedAt',
        (entity) => entity.generatedAt,
        (entity, value) => entity.copyWith(generatedAt: value as int),
      ),
      ZorphyDescriptorField<EntitlementDocument, Object?>(
        'entries',
        (entity) => entity.entries,
        (entity, value) =>
            entity.copyWith(entries: value as Map<String, EntitlementEntry>),
      ),
    ];
  }

  Map<String, Object?> toWire(EntitlementDocument entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<EntitlementDocument> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return EntitlementDocument.fromWire(raw, mode: mode);
  }

  ZorphyDescriptorField<EntitlementDocument, Object?>? fieldByPath(
    String jsonPointer,
  ) {
    return _descriptorByPointer(jsonPointer);
  }

  static ZorphyDescriptorField<EntitlementDocument, Object?>?
  _descriptorByPointer(String pointer) {
    final trimmed = pointer.startsWith('/') ? pointer.substring(1) : pointer;
    final tokens = trimmed
        .split('/')
        .map((t) => t.replaceAll('~1', '/').replaceAll('~0', '~'))
        .toList();
    final canonical = '/${tokens.join('/')}';
    for (var i = 0; i < _descriptorAllFields.length; i++) {
      if (_descriptorPointers[i] == canonical ||
          _descriptorWirePointers[i] == canonical) {
        return _descriptorAllFields[i];
      }
    }
    return null;
  }
}
