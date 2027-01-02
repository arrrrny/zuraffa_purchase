// dart format width=80
part of 'purchase_journal_snapshot.dart';

// ignore_for_file: type=lint
final class PurchaseJournalSnapshot
    implements ZorphyValueBase, ZorphyBoundedWireEncodable {
  PurchaseJournalSnapshot.fromTrusted({
    required this.userId,
    required List<String> transactionIds,
    required this.document,
  }) : transactionIds = List<String>.unmodifiable(transactionIds);

  final String userId;

  final List<String> transactionIds;

  final EntitlementDocument document;

  static const PurchaseJournalSnapshotLenses lenses =
      PurchaseJournalSnapshotLenses();

  static const ZorphyValueDescriptor<PurchaseJournalSnapshot> descriptor =
      _PurchaseJournalSnapshotDescriptor._();

  static const String userIdPointer = '/userId';

  static const String transactionIdsPointer = '/transactionIds';

  static const String documentPointer = '/document';

  PurchaseJournalSnapshotCopyWith get copyWith =>
      _PurchaseJournalSnapshotCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is PurchaseJournalSnapshot &&
        this.userId == other.userId &&
        ZorphyCollections.equals(this.transactionIds, other.transactionIds) &&
        this.document == other.document;
  }

  @override
  int get hashCode => Object.hashAll([
    userId,
    ZorphyCollections.hash(transactionIds),
    document,
  ]);

  @override
  String toString() =>
      'PurchaseJournalSnapshot(userId: ${userId}, transactionIds: ${transactionIds}, document: ${document})';

  static ZorphyBoundaryResult<PurchaseJournalSnapshot> fromWire(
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
      return BoundaryErr<PurchaseJournalSnapshot>(
        targetType: 'PurchaseJournalSnapshot',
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
        if (!<String>{'userId', 'transactionIds', 'document'}.contains(key)) {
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
    final Object? raw_transactionIds = rawMap['transactionIds'];
    List<String>? _transactionIds;
    final list_transactionIds = _boundaryList(
      raw_transactionIds,
      transactionIdsPointer,
      violations,
    );
    if (list_transactionIds != null) {
      final decoded_transactionIds = <String>[];
      for (var i = 0; i < list_transactionIds.length; i++) {
        final path_transactionIds = transactionIdsPointer + '[$i]';
        final element_transactionIds = _boundaryAs<String>(
          list_transactionIds[i],
          path_transactionIds,
          violations,
        );
        if (element_transactionIds != null) {
          decoded_transactionIds.add(element_transactionIds);
        }
      }
      _transactionIds = decoded_transactionIds;
    }
    final Object? raw_document = rawMap['document'];
    EntitlementDocument? _document;
    final map_document = _boundaryObject(
      raw_document,
      documentPointer,
      violations,
    );
    if (map_document != null) {
      EntitlementDocument.fromWire(
        map_document,
        mode: mode,
        depth: depth + 1,
        maxDepth: maxDepth,
      ).fold(
        (value) {
          _document = value;
        },
        (error) => violations.addAll(
          _boundaryPrefix(error.violations, documentPointer),
        ),
      );
    }
    if (violations.isNotEmpty) {
      return BoundaryErr<PurchaseJournalSnapshot>(
        targetType: 'PurchaseJournalSnapshot',
        violations: violations,
      );
    }
    return BoundaryOk<PurchaseJournalSnapshot>(
      PurchaseJournalSnapshot.fromTrusted(
        userId: _userId!,
        transactionIds: _transactionIds!,
        document: _document!,
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding PurchaseJournalSnapshot',
      );
    }
    final map = <String, Object?>{};
    map['userId'] = this.userId;
    map['transactionIds'] = this.transactionIds;
    map['document'] = this.document.toWire(
      depth: depth + 1,
      maxDepth: maxDepth,
    );
    return map;
  }

  static ZorphyBoundaryResult<PurchaseJournalSnapshot> fromJson(
    Map<String, dynamic> json,
  ) {
    return PurchaseJournalSnapshot.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [PurchaseJournalSnapshot].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<PurchaseJournalSnapshot, Object?>? resolvePath(
    String pointer,
  ) {
    final separator = pointer.indexOf('/', 1);
    if (separator > 0) {
      final remainder = pointer.substring(separator);
      if (pointer.startsWith('/document/')) {
        final nested = EntitlementDocument.resolvePath(remainder);
        if (nested == null) return null;
        return ZorphyLens<PurchaseJournalSnapshot, EntitlementDocument>(
          path: documentPointer,
          get: (root) => root.document,
          set: (root, value) => root.copyWith(document: value),
        ).then(nested);
      }
    }
    return switch (pointer) {
      userIdPointer => ZorphyLens<PurchaseJournalSnapshot, Object?>(
        path: userIdPointer,
        get: (root) => root.userId,
        set: (root, value) => root.copyWith(userId: value as String),
      ),
      transactionIdsPointer => ZorphyLens<PurchaseJournalSnapshot, Object?>(
        path: transactionIdsPointer,
        get: (root) => root.transactionIds,
        set: (root, value) =>
            root.copyWith(transactionIds: value as List<String>),
      ),
      documentPointer => ZorphyLens<PurchaseJournalSnapshot, Object?>(
        path: documentPointer,
        get: (root) => root.document,
        set: (root, value) =>
            root.copyWith(document: value as EntitlementDocument),
      ),
      _ => null,
    };
  }
}

abstract interface class PurchaseJournalSnapshotCopyWith {
  PurchaseJournalSnapshot call({
    String? userId,
    List<String>? transactionIds,
    EntitlementDocument? document,
  });
}

final class _PurchaseJournalSnapshotCopyWith
    implements PurchaseJournalSnapshotCopyWith {
  const _PurchaseJournalSnapshotCopyWith(this._value);

  final PurchaseJournalSnapshot _value;

  @override
  PurchaseJournalSnapshot call({
    Object? userId,
    Object? transactionIds,
    Object? document,
  }) {
    _value;
    return PurchaseJournalSnapshot.fromTrusted(
      userId: userId == null ? _value.userId : userId as String,
      transactionIds: transactionIds == null
          ? _value.transactionIds
          : transactionIds as List<String>,
      document: document == null
          ? _value.document
          : document as EntitlementDocument,
    );
  }
}

class PurchaseJournalSnapshotMockData {
  PurchaseJournalSnapshotMockData._();

  static PurchaseJournalSnapshot single({int seed = 0, int depth = 0}) {
    if (depth > 8) {
      throw UnsupportedError(
        'PurchaseJournalSnapshotMockData cannot seed a cyclic contract graph: the nested chain is deeper than 8 levels',
      );
    }
    return PurchaseJournalSnapshot.fromTrusted(
      userId: 'userid-${seed}',
      transactionIds: ['transactionids-${seed}'],
      document: EntitlementDocumentMockData.single(
        seed: seed,
        depth: depth + 1,
      ),
    );
  }

  static PurchaseJournalSnapshot? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<PurchaseJournalSnapshot> list({int count = 10}) {
    return List<PurchaseJournalSnapshot>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

class PurchaseJournalSnapshotWireFixtures {
  PurchaseJournalSnapshotWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return PurchaseJournalSnapshotMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(Map<String, Object?>.of(base)..remove('userId'));
    maps.add(Map<String, Object?>.of(base)..['userId'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('transactionIds'));
    maps.add(Map<String, Object?>.of(base)..['transactionIds'] = 'not-a-list');
    maps.add(Map<String, Object?>.of(base)..remove('document'));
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

List<Object?>? _boundaryList(
  Object? value,
  String path,
  List<FieldViolation> violations,
) {
  if (value is List<Object?>) {
    return value;
  }
  if (value is List) {
    return List<Object?>.of(value);
  }
  violations.add(
    FieldViolation(
      path: path,
      expected: 'List<Object?>',
      actual: _boundaryDescribe(value),
    ),
  );
  return null;
}

/// Typed lenses over [PurchaseJournalSnapshot] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `PurchaseJournalSnapshot.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class PurchaseJournalSnapshotLenses {
  const PurchaseJournalSnapshotLenses();

  ZorphyLens<PurchaseJournalSnapshot, String> get userId =>
      const ZorphyLens<PurchaseJournalSnapshot, String>(
        path: PurchaseJournalSnapshot.userIdPointer,
        get: _getUserId,
        set: _setUserId,
      );

  static String _getUserId(PurchaseJournalSnapshot root) => root.userId;

  static PurchaseJournalSnapshot _setUserId(
    PurchaseJournalSnapshot root,
    String value,
  ) => root.copyWith(userId: value);

  ZorphyLens<PurchaseJournalSnapshot, List<String>> get transactionIds =>
      const ZorphyLens<PurchaseJournalSnapshot, List<String>>(
        path: PurchaseJournalSnapshot.transactionIdsPointer,
        get: _getTransactionIds,
        set: _setTransactionIds,
      );

  static List<String> _getTransactionIds(PurchaseJournalSnapshot root) =>
      root.transactionIds;

  static PurchaseJournalSnapshot _setTransactionIds(
    PurchaseJournalSnapshot root,
    List<String> value,
  ) => root.copyWith(transactionIds: value);

  ZorphyLens<PurchaseJournalSnapshot, EntitlementDocument> get document =>
      const ZorphyLens<PurchaseJournalSnapshot, EntitlementDocument>(
        path: PurchaseJournalSnapshot.documentPointer,
        get: _getDocument,
        set: _setDocument,
      );

  static EntitlementDocument _getDocument(PurchaseJournalSnapshot root) =>
      root.document;

  static PurchaseJournalSnapshot _setDocument(
    PurchaseJournalSnapshot root,
    EntitlementDocument value,
  ) => root.copyWith(document: value);
}

/// Typed field descriptors over [PurchaseJournalSnapshot] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `PurchaseJournalSnapshotFields.all`.
abstract final class PurchaseJournalSnapshotFields {
  static const ZorphyField<PurchaseJournalSnapshot, String> userId =
      ZorphyField<PurchaseJournalSnapshot, String>(
        name: 'userId',
        jsonKey: 'userId',
        pointer: PurchaseJournalSnapshot.userIdPointer,
        get: _getUserId,
        set: _setUserId,
      );

  static const ZorphyField<PurchaseJournalSnapshot, List<String>>
  transactionIds = ZorphyField<PurchaseJournalSnapshot, List<String>>(
    name: 'transactionIds',
    jsonKey: 'transactionIds',
    pointer: PurchaseJournalSnapshot.transactionIdsPointer,
    get: _getTransactionIds,
    set: _setTransactionIds,
  );

  static const ZorphyField<PurchaseJournalSnapshot, EntitlementDocument>
  document = ZorphyField<PurchaseJournalSnapshot, EntitlementDocument>(
    name: 'document',
    jsonKey: 'document',
    pointer: PurchaseJournalSnapshot.documentPointer,
    get: _getDocument,
    set: _setDocument,
  );

  static final List<ZorphyField<PurchaseJournalSnapshot, Object?>> all =
      List.unmodifiable([
        userId.asObject,
        transactionIds.asObject,
        document.asObject,
      ]);

  static String _getUserId(PurchaseJournalSnapshot root) => root.userId;

  static PurchaseJournalSnapshot _setUserId(
    PurchaseJournalSnapshot root,
    String value,
  ) => root.copyWith(userId: value);

  static List<String> _getTransactionIds(PurchaseJournalSnapshot root) =>
      root.transactionIds;

  static PurchaseJournalSnapshot _setTransactionIds(
    PurchaseJournalSnapshot root,
    List<String> value,
  ) => root.copyWith(transactionIds: value);

  static EntitlementDocument _getDocument(PurchaseJournalSnapshot root) =>
      root.document;

  static PurchaseJournalSnapshot _setDocument(
    PurchaseJournalSnapshot root,
    EntitlementDocument value,
  ) => root.copyWith(document: value);
}

/// The reflection-free value descriptor for [PurchaseJournalSnapshot] (arrrrny/zorphy#1167).
final class _PurchaseJournalSnapshotDescriptor
    implements ZorphyValueDescriptor<PurchaseJournalSnapshot> {
  const _PurchaseJournalSnapshotDescriptor._();

  static final List<ZorphyDescriptorField<PurchaseJournalSnapshot, Object?>>
  _descriptorAllFields = [
    (ZorphyDescriptorField<PurchaseJournalSnapshot, Object?>(
      'userId',
      (entity) => entity.userId,
      (entity, value) => entity.copyWith(userId: value as String),
    )),
    (ZorphyDescriptorField<PurchaseJournalSnapshot, Object?>(
      'transactionIds',
      (entity) => entity.transactionIds,
      (entity, value) => entity.copyWith(transactionIds: value as List<String>),
    )),
    (ZorphyDescriptorField<PurchaseJournalSnapshot, Object?>(
      'document',
      (entity) => entity.document,
      (entity, value) =>
          entity.copyWith(document: value as EntitlementDocument),
    )),
  ];

  static final List<String> _descriptorPointers = [
    PurchaseJournalSnapshot.userIdPointer,
    PurchaseJournalSnapshot.transactionIdsPointer,
    PurchaseJournalSnapshot.documentPointer,
  ];

  static final List<String> _descriptorWirePointers = [
    PurchaseJournalSnapshot.userIdPointer,
    PurchaseJournalSnapshot.transactionIdsPointer,
    PurchaseJournalSnapshot.documentPointer,
  ];

  String get typeName {
    return 'PurchaseJournalSnapshot';
  }

  List<ZorphyDescriptorField<PurchaseJournalSnapshot, Object?>> get fields {
    return [
      ZorphyDescriptorField<PurchaseJournalSnapshot, Object?>(
        'userId',
        (entity) => entity.userId,
        (entity, value) => entity.copyWith(userId: value as String),
      ),
      ZorphyDescriptorField<PurchaseJournalSnapshot, Object?>(
        'transactionIds',
        (entity) => entity.transactionIds,
        (entity, value) =>
            entity.copyWith(transactionIds: value as List<String>),
      ),
      ZorphyDescriptorField<PurchaseJournalSnapshot, Object?>(
        'document',
        (entity) => entity.document,
        (entity, value) =>
            entity.copyWith(document: value as EntitlementDocument),
      ),
    ];
  }

  Map<String, Object?> toWire(PurchaseJournalSnapshot entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<PurchaseJournalSnapshot> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return PurchaseJournalSnapshot.fromWire(raw, mode: mode);
  }

  ZorphyDescriptorField<PurchaseJournalSnapshot, Object?>? fieldByPath(
    String jsonPointer,
  ) {
    return _descriptorByPointer(jsonPointer);
  }

  static ZorphyDescriptorField<PurchaseJournalSnapshot, Object?>?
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
