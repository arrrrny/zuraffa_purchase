// dart format width=80
part of 'purchase_telemetry.dart';

// ignore_for_file: type=lint
final class _ZorphyCopyWithSentinel {
  const _ZorphyCopyWithSentinel();
}

const Object _sentinel = _ZorphyCopyWithSentinel();
bool _zorphyCopyWithIdentical(Object? a, Object? b) {
  return identical(a, b);
}

final class PurchaseUiEntitlementLeaf
    implements ZorphyValueBase, ZorphyBoundedWireEncodable {
  const PurchaseUiEntitlementLeaf.fromTrusted({
    required this.productId,
    required this.state,
    this.expiresAt,
    required this.label,
  });

  final String productId;

  final EntitlementState state;

  final int? expiresAt;

  final String label;

  static const PurchaseUiEntitlementLeafLenses lenses =
      PurchaseUiEntitlementLeafLenses();

  static const ZorphyValueDescriptor<PurchaseUiEntitlementLeaf> descriptor =
      _PurchaseUiEntitlementLeafDescriptor._();

  static const String productIdPointer = '/productId';

  static const String statePointer = '/state';

  static const String expiresAtPointer = '/expiresAt';

  static const String labelPointer = '/label';

  PurchaseUiEntitlementLeafCopyWith get copyWith =>
      _PurchaseUiEntitlementLeafCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is PurchaseUiEntitlementLeaf &&
        this.productId == other.productId &&
        this.state == other.state &&
        this.expiresAt == other.expiresAt &&
        this.label == other.label;
  }

  @override
  int get hashCode => Object.hashAll([productId, state, expiresAt, label]);

  @override
  String toString() =>
      'PurchaseUiEntitlementLeaf(productId: ${productId}, state: ${state}, expiresAt: ${expiresAt}, label: ${label})';

  static ZorphyBoundaryResult<PurchaseUiEntitlementLeaf> fromWire(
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
      return BoundaryErr<PurchaseUiEntitlementLeaf>(
        targetType: 'PurchaseUiEntitlementLeaf',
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
          'expiresAt',
          'label',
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
    final Object? raw_expiresAt = rawMap['expiresAt'];
    int? _expiresAt;
    if (raw_expiresAt != null) {
      _expiresAt = _boundaryAs<int>(
        raw_expiresAt,
        expiresAtPointer,
        violations,
      );
    }
    final Object? raw_label = rawMap['label'];
    final String? _label = _boundaryAs<String>(
      raw_label,
      labelPointer,
      violations,
    );
    if (violations.isNotEmpty) {
      return BoundaryErr<PurchaseUiEntitlementLeaf>(
        targetType: 'PurchaseUiEntitlementLeaf',
        violations: violations,
      );
    }
    return BoundaryOk<PurchaseUiEntitlementLeaf>(
      PurchaseUiEntitlementLeaf.fromTrusted(
        productId: _productId!,
        state: _state!,
        expiresAt: _expiresAt,
        label: _label!,
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding PurchaseUiEntitlementLeaf',
      );
    }
    final map = <String, Object?>{};
    map['productId'] = this.productId;
    map['state'] = EnumName(this.state).name;
    final _expiresAt = this.expiresAt;
    if (_expiresAt != null) {
      map['expiresAt'] = _expiresAt;
    }
    map['label'] = this.label;
    return map;
  }

  static ZorphyBoundaryResult<PurchaseUiEntitlementLeaf> fromJson(
    Map<String, dynamic> json,
  ) {
    return PurchaseUiEntitlementLeaf.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [PurchaseUiEntitlementLeaf].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<PurchaseUiEntitlementLeaf, Object?>? resolvePath(
    String pointer,
  ) {
    return switch (pointer) {
      productIdPointer => ZorphyLens<PurchaseUiEntitlementLeaf, Object?>(
        path: productIdPointer,
        get: (root) => root.productId,
        set: (root, value) => root.copyWith(productId: value as String),
      ),
      statePointer => ZorphyLens<PurchaseUiEntitlementLeaf, Object?>(
        path: statePointer,
        get: (root) => root.state,
        set: (root, value) => root.copyWith(state: value as EntitlementState),
      ),
      expiresAtPointer => ZorphyLens<PurchaseUiEntitlementLeaf, Object?>(
        path: expiresAtPointer,
        get: (root) => root.expiresAt,
        set: (root, value) => root.copyWith(expiresAt: value as int?),
      ),
      labelPointer => ZorphyLens<PurchaseUiEntitlementLeaf, Object?>(
        path: labelPointer,
        get: (root) => root.label,
        set: (root, value) => root.copyWith(label: value as String),
      ),
      _ => null,
    };
  }
}

abstract interface class PurchaseUiEntitlementLeafCopyWith {
  PurchaseUiEntitlementLeaf call({
    String? productId,
    EntitlementState? state,
    Object? expiresAt = _sentinel,
    String? label,
  });
}

final class _PurchaseUiEntitlementLeafCopyWith
    implements PurchaseUiEntitlementLeafCopyWith {
  const _PurchaseUiEntitlementLeafCopyWith(this._value);

  final PurchaseUiEntitlementLeaf _value;

  @override
  PurchaseUiEntitlementLeaf call({
    Object? productId,
    Object? state,
    Object? expiresAt = _sentinel,
    Object? label,
  }) {
    _value;
    return PurchaseUiEntitlementLeaf.fromTrusted(
      productId: productId == null ? _value.productId : productId as String,
      state: state == null ? _value.state : state as EntitlementState,
      expiresAt: _zorphyCopyWithIdentical(expiresAt, _sentinel)
          ? _value.expiresAt
          : expiresAt as int?,
      label: label == null ? _value.label : label as String,
    );
  }
}

class PurchaseUiEntitlementLeafMockData {
  PurchaseUiEntitlementLeafMockData._();

  static PurchaseUiEntitlementLeaf single({int seed = 0, int depth = 0}) {
    return PurchaseUiEntitlementLeaf.fromTrusted(
      productId: 'productid-${seed}',
      state: EntitlementState.values[seed % EntitlementState.values.length],
      expiresAt: seed % 97 + 919,
      label: 'label-${seed}',
    );
  }

  static PurchaseUiEntitlementLeaf? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<PurchaseUiEntitlementLeaf> list({int count = 10}) {
    return List<PurchaseUiEntitlementLeaf>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

class PurchaseUiEntitlementLeafWireFixtures {
  PurchaseUiEntitlementLeafWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return PurchaseUiEntitlementLeafMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(Map<String, Object?>.of(base)..remove('productId'));
    maps.add(Map<String, Object?>.of(base)..['productId'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('state'));
    maps.add(Map<String, Object?>.of(base)..['expiresAt'] = 'not-an-int');
    maps.add(Map<String, Object?>.of(base)..remove('label'));
    maps.add(Map<String, Object?>.of(base)..['label'] = 12345);
    return maps;
  }
}

final class PurchaseUiScreenDocument
    implements ZorphyValueBase, ZorphyBoundedWireEncodable {
  PurchaseUiScreenDocument.fromTrusted({
    required this.screenId,
    required this.userId,
    required List<PurchaseUiEntitlementLeaf> leaves,
  }) : leaves = List<PurchaseUiEntitlementLeaf>.unmodifiable(leaves);

  final String screenId;

  final String userId;

  final List<PurchaseUiEntitlementLeaf> leaves;

  static const PurchaseUiScreenDocumentLenses lenses =
      PurchaseUiScreenDocumentLenses();

  static const ZorphyValueDescriptor<PurchaseUiScreenDocument> descriptor =
      _PurchaseUiScreenDocumentDescriptor._();

  static const String screenIdPointer = '/screenId';

  static const String userIdPointer = '/userId';

  static const String leavesPointer = '/leaves';

  PurchaseUiScreenDocumentCopyWith get copyWith =>
      _PurchaseUiScreenDocumentCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is PurchaseUiScreenDocument &&
        this.screenId == other.screenId &&
        this.userId == other.userId &&
        ZorphyCollections.equals(this.leaves, other.leaves);
  }

  @override
  int get hashCode =>
      Object.hashAll([screenId, userId, ZorphyCollections.hash(leaves)]);

  @override
  String toString() =>
      'PurchaseUiScreenDocument(screenId: ${screenId}, userId: ${userId}, leaves: ${leaves})';

  static ZorphyBoundaryResult<PurchaseUiScreenDocument> fromWire(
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
      return BoundaryErr<PurchaseUiScreenDocument>(
        targetType: 'PurchaseUiScreenDocument',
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
        if (!<String>{'screenId', 'userId', 'leaves'}.contains(key)) {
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
    final Object? raw_screenId = rawMap['screenId'];
    final String? _screenId = _boundaryAs<String>(
      raw_screenId,
      screenIdPointer,
      violations,
    );
    final Object? raw_userId = rawMap['userId'];
    final String? _userId = _boundaryAs<String>(
      raw_userId,
      userIdPointer,
      violations,
    );
    final Object? raw_leaves = rawMap['leaves'];
    List<PurchaseUiEntitlementLeaf>? _leaves;
    final list_leaves = _boundaryList(raw_leaves, leavesPointer, violations);
    if (list_leaves != null) {
      final decoded_leaves = <PurchaseUiEntitlementLeaf>[];
      for (var i = 0; i < list_leaves.length; i++) {
        final path_leaves = leavesPointer + '[$i]';
        final element_leaves = _boundaryObject(
          list_leaves[i],
          path_leaves,
          violations,
        );
        if (element_leaves != null) {
          PurchaseUiEntitlementLeaf.fromWire(
            element_leaves,
            mode: mode,
            depth: depth + 1,
            maxDepth: maxDepth,
          ).fold(
            (value) => decoded_leaves.add(value),
            (error) => violations.addAll(
              _boundaryPrefix(error.violations, path_leaves),
            ),
          );
        }
      }
      _leaves = decoded_leaves;
    }
    if (violations.isNotEmpty) {
      return BoundaryErr<PurchaseUiScreenDocument>(
        targetType: 'PurchaseUiScreenDocument',
        violations: violations,
      );
    }
    return BoundaryOk<PurchaseUiScreenDocument>(
      PurchaseUiScreenDocument.fromTrusted(
        screenId: _screenId!,
        userId: _userId!,
        leaves: _leaves!,
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding PurchaseUiScreenDocument',
      );
    }
    final map = <String, Object?>{};
    map['screenId'] = this.screenId;
    map['userId'] = this.userId;
    map['leaves'] = this.leaves
        .map((e) => e.toWire(depth: depth + 1, maxDepth: maxDepth))
        .toList();
    return map;
  }

  static ZorphyBoundaryResult<PurchaseUiScreenDocument> fromJson(
    Map<String, dynamic> json,
  ) {
    return PurchaseUiScreenDocument.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [PurchaseUiScreenDocument].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<PurchaseUiScreenDocument, Object?>? resolvePath(
    String pointer,
  ) {
    return switch (pointer) {
      screenIdPointer => ZorphyLens<PurchaseUiScreenDocument, Object?>(
        path: screenIdPointer,
        get: (root) => root.screenId,
        set: (root, value) => root.copyWith(screenId: value as String),
      ),
      userIdPointer => ZorphyLens<PurchaseUiScreenDocument, Object?>(
        path: userIdPointer,
        get: (root) => root.userId,
        set: (root, value) => root.copyWith(userId: value as String),
      ),
      leavesPointer => ZorphyLens<PurchaseUiScreenDocument, Object?>(
        path: leavesPointer,
        get: (root) => root.leaves,
        set: (root, value) =>
            root.copyWith(leaves: value as List<PurchaseUiEntitlementLeaf>),
      ),
      _ => null,
    };
  }
}

abstract interface class PurchaseUiScreenDocumentCopyWith {
  PurchaseUiScreenDocument call({
    String? screenId,
    String? userId,
    List<PurchaseUiEntitlementLeaf>? leaves,
  });
}

final class _PurchaseUiScreenDocumentCopyWith
    implements PurchaseUiScreenDocumentCopyWith {
  const _PurchaseUiScreenDocumentCopyWith(this._value);

  final PurchaseUiScreenDocument _value;

  @override
  PurchaseUiScreenDocument call({
    Object? screenId,
    Object? userId,
    Object? leaves,
  }) {
    _value;
    return PurchaseUiScreenDocument.fromTrusted(
      screenId: screenId == null ? _value.screenId : screenId as String,
      userId: userId == null ? _value.userId : userId as String,
      leaves: leaves == null
          ? _value.leaves
          : leaves as List<PurchaseUiEntitlementLeaf>,
    );
  }
}

class PurchaseUiScreenDocumentMockData {
  PurchaseUiScreenDocumentMockData._();

  static PurchaseUiScreenDocument single({int seed = 0, int depth = 0}) {
    if (depth > 8) {
      throw UnsupportedError(
        'PurchaseUiScreenDocumentMockData cannot seed a cyclic contract graph: the nested chain is deeper than 8 levels',
      );
    }
    return PurchaseUiScreenDocument.fromTrusted(
      screenId: 'screenid-${seed}',
      userId: 'userid-${seed}',
      leaves: [
        ?PurchaseUiEntitlementLeafMockData.maybeSingle(
          seed: seed,
          depth: depth + 1,
        ),
      ],
    );
  }

  static PurchaseUiScreenDocument? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<PurchaseUiScreenDocument> list({int count = 10}) {
    return List<PurchaseUiScreenDocument>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

class PurchaseUiScreenDocumentWireFixtures {
  PurchaseUiScreenDocumentWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return PurchaseUiScreenDocumentMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(Map<String, Object?>.of(base)..remove('screenId'));
    maps.add(Map<String, Object?>.of(base)..['screenId'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('userId'));
    maps.add(Map<String, Object?>.of(base)..['userId'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('leaves'));
    maps.add(Map<String, Object?>.of(base)..['leaves'] = 'not-a-list');
    return maps;
  }
}

final class PurchaseTelemetryEvent
    implements ZorphyValueBase, ZorphyBoundedWireEncodable {
  PurchaseTelemetryEvent.fromTrusted({
    required this.name,
    required Map<String, Object?> attributes,
  }) : attributes = Map<String, Object?>.unmodifiable(attributes);

  final String name;

  final Map<String, Object?> attributes;

  static const PurchaseTelemetryEventLenses lenses =
      PurchaseTelemetryEventLenses();

  static const ZorphyValueDescriptor<PurchaseTelemetryEvent> descriptor =
      _PurchaseTelemetryEventDescriptor._();

  static const String namePointer = '/name';

  static const String attributesPointer = '/attributes';

  PurchaseTelemetryEventCopyWith get copyWith =>
      _PurchaseTelemetryEventCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is PurchaseTelemetryEvent &&
        this.name == other.name &&
        ZorphyCollections.equals(this.attributes, other.attributes);
  }

  @override
  int get hashCode =>
      Object.hashAll([name, ZorphyCollections.hash(attributes)]);

  @override
  String toString() =>
      'PurchaseTelemetryEvent(name: ${name}, attributes: ${attributes})';

  static ZorphyBoundaryResult<PurchaseTelemetryEvent> fromWire(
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
      return BoundaryErr<PurchaseTelemetryEvent>(
        targetType: 'PurchaseTelemetryEvent',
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
        if (!<String>{'name', 'attributes'}.contains(key)) {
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
    final Object? raw_name = rawMap['name'];
    final String? _name = _boundaryAs<String>(
      raw_name,
      namePointer,
      violations,
    );
    final Object? raw_attributes = rawMap['attributes'];
    Map<String, Object?>? _attributes;
    final map_attributes = _boundaryObject(
      raw_attributes,
      attributesPointer,
      violations,
    );
    if (map_attributes != null) {
      final decoded_attributes = <String, Object?>{};
      for (final entry in map_attributes.entries) {
        final path_attributes =
            attributesPointer + '/' + ZorphyPatchWire.pointerToken(entry.key);
        if (map_attributes[entry.key] == null) {
          decoded_attributes[entry.key] = null;
        } else {
          final element_attributes = _boundaryAs<Object?>(
            map_attributes[entry.key],
            path_attributes,
            violations,
          );
          if (element_attributes != null) {
            decoded_attributes[entry.key] = element_attributes;
          }
        }
      }
      _attributes = decoded_attributes;
    }
    if (violations.isNotEmpty) {
      return BoundaryErr<PurchaseTelemetryEvent>(
        targetType: 'PurchaseTelemetryEvent',
        violations: violations,
      );
    }
    return BoundaryOk<PurchaseTelemetryEvent>(
      PurchaseTelemetryEvent.fromTrusted(
        name: _name!,
        attributes: _attributes!,
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding PurchaseTelemetryEvent',
      );
    }
    final map = <String, Object?>{};
    map['name'] = this.name;
    map['attributes'] = this.attributes;
    return map;
  }

  static ZorphyBoundaryResult<PurchaseTelemetryEvent> fromJson(
    Map<String, dynamic> json,
  ) {
    return PurchaseTelemetryEvent.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [PurchaseTelemetryEvent].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<PurchaseTelemetryEvent, Object?>? resolvePath(
    String pointer,
  ) {
    return switch (pointer) {
      namePointer => ZorphyLens<PurchaseTelemetryEvent, Object?>(
        path: namePointer,
        get: (root) => root.name,
        set: (root, value) => root.copyWith(name: value as String),
      ),
      attributesPointer => ZorphyLens<PurchaseTelemetryEvent, Object?>(
        path: attributesPointer,
        get: (root) => root.attributes,
        set: (root, value) =>
            root.copyWith(attributes: value as Map<String, Object?>),
      ),
      _ => null,
    };
  }
}

abstract interface class PurchaseTelemetryEventCopyWith {
  PurchaseTelemetryEvent call({String? name, Map<String, Object?>? attributes});
}

final class _PurchaseTelemetryEventCopyWith
    implements PurchaseTelemetryEventCopyWith {
  const _PurchaseTelemetryEventCopyWith(this._value);

  final PurchaseTelemetryEvent _value;

  @override
  PurchaseTelemetryEvent call({Object? name, Object? attributes}) {
    _value;
    return PurchaseTelemetryEvent.fromTrusted(
      name: name == null ? _value.name : name as String,
      attributes: attributes == null
          ? _value.attributes
          : attributes as Map<String, Object?>,
    );
  }
}

class PurchaseTelemetryEventMockData {
  PurchaseTelemetryEventMockData._();

  static PurchaseTelemetryEvent single({int seed = 0, int depth = 0}) {
    return PurchaseTelemetryEvent.fromTrusted(
      name: 'name-${seed}',
      attributes: {},
    );
  }

  static PurchaseTelemetryEvent? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<PurchaseTelemetryEvent> list({int count = 10}) {
    return List<PurchaseTelemetryEvent>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

class PurchaseTelemetryEventWireFixtures {
  PurchaseTelemetryEventWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return PurchaseTelemetryEventMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(Map<String, Object?>.of(base)..remove('name'));
    maps.add(Map<String, Object?>.of(base)..['name'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('attributes'));
    maps.add(Map<String, Object?>.of(base)..['attributes'] = 'not-a-map');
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

/// Typed lenses over [PurchaseUiEntitlementLeaf] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `PurchaseUiEntitlementLeaf.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class PurchaseUiEntitlementLeafLenses {
  const PurchaseUiEntitlementLeafLenses();

  ZorphyLens<PurchaseUiEntitlementLeaf, String> get productId =>
      const ZorphyLens<PurchaseUiEntitlementLeaf, String>(
        path: PurchaseUiEntitlementLeaf.productIdPointer,
        get: _getProductId,
        set: _setProductId,
      );

  static String _getProductId(PurchaseUiEntitlementLeaf root) => root.productId;

  static PurchaseUiEntitlementLeaf _setProductId(
    PurchaseUiEntitlementLeaf root,
    String value,
  ) => root.copyWith(productId: value);

  ZorphyLens<PurchaseUiEntitlementLeaf, EntitlementState> get state =>
      const ZorphyLens<PurchaseUiEntitlementLeaf, EntitlementState>(
        path: PurchaseUiEntitlementLeaf.statePointer,
        get: _getState,
        set: _setState,
      );

  static EntitlementState _getState(PurchaseUiEntitlementLeaf root) =>
      root.state;

  static PurchaseUiEntitlementLeaf _setState(
    PurchaseUiEntitlementLeaf root,
    EntitlementState value,
  ) => root.copyWith(state: value);

  ZorphyLens<PurchaseUiEntitlementLeaf, int?> get expiresAt =>
      const ZorphyLens<PurchaseUiEntitlementLeaf, int?>(
        path: PurchaseUiEntitlementLeaf.expiresAtPointer,
        get: _getExpiresAt,
        set: _setExpiresAt,
      );

  static int? _getExpiresAt(PurchaseUiEntitlementLeaf root) => root.expiresAt;

  static PurchaseUiEntitlementLeaf _setExpiresAt(
    PurchaseUiEntitlementLeaf root,
    int? value,
  ) => root.copyWith(expiresAt: value);

  ZorphyLens<PurchaseUiEntitlementLeaf, String> get label =>
      const ZorphyLens<PurchaseUiEntitlementLeaf, String>(
        path: PurchaseUiEntitlementLeaf.labelPointer,
        get: _getLabel,
        set: _setLabel,
      );

  static String _getLabel(PurchaseUiEntitlementLeaf root) => root.label;

  static PurchaseUiEntitlementLeaf _setLabel(
    PurchaseUiEntitlementLeaf root,
    String value,
  ) => root.copyWith(label: value);
}

/// Typed lenses over [PurchaseUiScreenDocument] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `PurchaseUiScreenDocument.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class PurchaseUiScreenDocumentLenses {
  const PurchaseUiScreenDocumentLenses();

  ZorphyLens<PurchaseUiScreenDocument, String> get screenId =>
      const ZorphyLens<PurchaseUiScreenDocument, String>(
        path: PurchaseUiScreenDocument.screenIdPointer,
        get: _getScreenId,
        set: _setScreenId,
      );

  static String _getScreenId(PurchaseUiScreenDocument root) => root.screenId;

  static PurchaseUiScreenDocument _setScreenId(
    PurchaseUiScreenDocument root,
    String value,
  ) => root.copyWith(screenId: value);

  ZorphyLens<PurchaseUiScreenDocument, String> get userId =>
      const ZorphyLens<PurchaseUiScreenDocument, String>(
        path: PurchaseUiScreenDocument.userIdPointer,
        get: _getUserId,
        set: _setUserId,
      );

  static String _getUserId(PurchaseUiScreenDocument root) => root.userId;

  static PurchaseUiScreenDocument _setUserId(
    PurchaseUiScreenDocument root,
    String value,
  ) => root.copyWith(userId: value);

  ZorphyLens<PurchaseUiScreenDocument, List<PurchaseUiEntitlementLeaf>>
  get leaves =>
      const ZorphyLens<
        PurchaseUiScreenDocument,
        List<PurchaseUiEntitlementLeaf>
      >(
        path: PurchaseUiScreenDocument.leavesPointer,
        get: _getLeaves,
        set: _setLeaves,
      );

  static List<PurchaseUiEntitlementLeaf> _getLeaves(
    PurchaseUiScreenDocument root,
  ) => root.leaves;

  static PurchaseUiScreenDocument _setLeaves(
    PurchaseUiScreenDocument root,
    List<PurchaseUiEntitlementLeaf> value,
  ) => root.copyWith(leaves: value);
}

/// Typed lenses over [PurchaseTelemetryEvent] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `PurchaseTelemetryEvent.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class PurchaseTelemetryEventLenses {
  const PurchaseTelemetryEventLenses();

  ZorphyLens<PurchaseTelemetryEvent, String> get name =>
      const ZorphyLens<PurchaseTelemetryEvent, String>(
        path: PurchaseTelemetryEvent.namePointer,
        get: _getName,
        set: _setName,
      );

  static String _getName(PurchaseTelemetryEvent root) => root.name;

  static PurchaseTelemetryEvent _setName(
    PurchaseTelemetryEvent root,
    String value,
  ) => root.copyWith(name: value);

  ZorphyLens<PurchaseTelemetryEvent, Map<String, Object?>> get attributes =>
      const ZorphyLens<PurchaseTelemetryEvent, Map<String, Object?>>(
        path: PurchaseTelemetryEvent.attributesPointer,
        get: _getAttributes,
        set: _setAttributes,
      );

  static Map<String, Object?> _getAttributes(PurchaseTelemetryEvent root) =>
      root.attributes;

  static PurchaseTelemetryEvent _setAttributes(
    PurchaseTelemetryEvent root,
    Map<String, Object?> value,
  ) => root.copyWith(attributes: value);
}

/// Typed field descriptors over [PurchaseUiEntitlementLeaf] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `PurchaseUiEntitlementLeafFields.all`.
abstract final class PurchaseUiEntitlementLeafFields {
  static const ZorphyField<PurchaseUiEntitlementLeaf, String> productId =
      ZorphyField<PurchaseUiEntitlementLeaf, String>(
        name: 'productId',
        jsonKey: 'productId',
        pointer: PurchaseUiEntitlementLeaf.productIdPointer,
        get: _getProductId,
        set: _setProductId,
      );

  static const ZorphyField<PurchaseUiEntitlementLeaf, EntitlementState> state =
      ZorphyField<PurchaseUiEntitlementLeaf, EntitlementState>(
        name: 'state',
        jsonKey: 'state',
        pointer: PurchaseUiEntitlementLeaf.statePointer,
        get: _getState,
        set: _setState,
      );

  static const ZorphyField<PurchaseUiEntitlementLeaf, int?> expiresAt =
      ZorphyField<PurchaseUiEntitlementLeaf, int?>(
        name: 'expiresAt',
        jsonKey: 'expiresAt',
        pointer: PurchaseUiEntitlementLeaf.expiresAtPointer,
        get: _getExpiresAt,
        set: _setExpiresAt,
      );

  static const ZorphyField<PurchaseUiEntitlementLeaf, String> label =
      ZorphyField<PurchaseUiEntitlementLeaf, String>(
        name: 'label',
        jsonKey: 'label',
        pointer: PurchaseUiEntitlementLeaf.labelPointer,
        get: _getLabel,
        set: _setLabel,
      );

  static final List<ZorphyField<PurchaseUiEntitlementLeaf, Object?>> all =
      List.unmodifiable([
        productId.asObject,
        state.asObject,
        expiresAt.asObject,
        label.asObject,
      ]);

  static String _getProductId(PurchaseUiEntitlementLeaf root) => root.productId;

  static PurchaseUiEntitlementLeaf _setProductId(
    PurchaseUiEntitlementLeaf root,
    String value,
  ) => root.copyWith(productId: value);

  static EntitlementState _getState(PurchaseUiEntitlementLeaf root) =>
      root.state;

  static PurchaseUiEntitlementLeaf _setState(
    PurchaseUiEntitlementLeaf root,
    EntitlementState value,
  ) => root.copyWith(state: value);

  static int? _getExpiresAt(PurchaseUiEntitlementLeaf root) => root.expiresAt;

  static PurchaseUiEntitlementLeaf _setExpiresAt(
    PurchaseUiEntitlementLeaf root,
    int? value,
  ) => root.copyWith(expiresAt: value);

  static String _getLabel(PurchaseUiEntitlementLeaf root) => root.label;

  static PurchaseUiEntitlementLeaf _setLabel(
    PurchaseUiEntitlementLeaf root,
    String value,
  ) => root.copyWith(label: value);
}

/// Typed field descriptors over [PurchaseUiScreenDocument] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `PurchaseUiScreenDocumentFields.all`.
abstract final class PurchaseUiScreenDocumentFields {
  static const ZorphyField<PurchaseUiScreenDocument, String> screenId =
      ZorphyField<PurchaseUiScreenDocument, String>(
        name: 'screenId',
        jsonKey: 'screenId',
        pointer: PurchaseUiScreenDocument.screenIdPointer,
        get: _getScreenId,
        set: _setScreenId,
      );

  static const ZorphyField<PurchaseUiScreenDocument, String> userId =
      ZorphyField<PurchaseUiScreenDocument, String>(
        name: 'userId',
        jsonKey: 'userId',
        pointer: PurchaseUiScreenDocument.userIdPointer,
        get: _getUserId,
        set: _setUserId,
      );

  static const ZorphyField<
    PurchaseUiScreenDocument,
    List<PurchaseUiEntitlementLeaf>
  >
  leaves =
      ZorphyField<PurchaseUiScreenDocument, List<PurchaseUiEntitlementLeaf>>(
        name: 'leaves',
        jsonKey: 'leaves',
        pointer: PurchaseUiScreenDocument.leavesPointer,
        get: _getLeaves,
        set: _setLeaves,
      );

  static final List<ZorphyField<PurchaseUiScreenDocument, Object?>> all =
      List.unmodifiable([screenId.asObject, userId.asObject, leaves.asObject]);

  static String _getScreenId(PurchaseUiScreenDocument root) => root.screenId;

  static PurchaseUiScreenDocument _setScreenId(
    PurchaseUiScreenDocument root,
    String value,
  ) => root.copyWith(screenId: value);

  static String _getUserId(PurchaseUiScreenDocument root) => root.userId;

  static PurchaseUiScreenDocument _setUserId(
    PurchaseUiScreenDocument root,
    String value,
  ) => root.copyWith(userId: value);

  static List<PurchaseUiEntitlementLeaf> _getLeaves(
    PurchaseUiScreenDocument root,
  ) => root.leaves;

  static PurchaseUiScreenDocument _setLeaves(
    PurchaseUiScreenDocument root,
    List<PurchaseUiEntitlementLeaf> value,
  ) => root.copyWith(leaves: value);
}

/// Typed field descriptors over [PurchaseTelemetryEvent] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `PurchaseTelemetryEventFields.all`.
abstract final class PurchaseTelemetryEventFields {
  static const ZorphyField<PurchaseTelemetryEvent, String> name =
      ZorphyField<PurchaseTelemetryEvent, String>(
        name: 'name',
        jsonKey: 'name',
        pointer: PurchaseTelemetryEvent.namePointer,
        get: _getName,
        set: _setName,
      );

  static const ZorphyField<PurchaseTelemetryEvent, Map<String, Object?>>
  attributes = ZorphyField<PurchaseTelemetryEvent, Map<String, Object?>>(
    name: 'attributes',
    jsonKey: 'attributes',
    pointer: PurchaseTelemetryEvent.attributesPointer,
    get: _getAttributes,
    set: _setAttributes,
  );

  static final List<ZorphyField<PurchaseTelemetryEvent, Object?>> all =
      List.unmodifiable([name.asObject, attributes.asObject]);

  static String _getName(PurchaseTelemetryEvent root) => root.name;

  static PurchaseTelemetryEvent _setName(
    PurchaseTelemetryEvent root,
    String value,
  ) => root.copyWith(name: value);

  static Map<String, Object?> _getAttributes(PurchaseTelemetryEvent root) =>
      root.attributes;

  static PurchaseTelemetryEvent _setAttributes(
    PurchaseTelemetryEvent root,
    Map<String, Object?> value,
  ) => root.copyWith(attributes: value);
}

/// The reflection-free value descriptor for [PurchaseUiEntitlementLeaf] (arrrrny/zorphy#1167).
final class _PurchaseUiEntitlementLeafDescriptor
    implements ZorphyValueDescriptor<PurchaseUiEntitlementLeaf> {
  const _PurchaseUiEntitlementLeafDescriptor._();

  static final List<ZorphyDescriptorField<PurchaseUiEntitlementLeaf, Object?>>
  _descriptorAllFields = [
    (ZorphyDescriptorField<PurchaseUiEntitlementLeaf, Object?>(
      'productId',
      (entity) => entity.productId,
      (entity, value) => entity.copyWith(productId: value as String),
    )),
    (ZorphyDescriptorField<PurchaseUiEntitlementLeaf, Object?>(
      'state',
      (entity) => entity.state,
      (entity, value) => entity.copyWith(state: value as EntitlementState),
    )),
    (ZorphyDescriptorField<PurchaseUiEntitlementLeaf, Object?>(
      'expiresAt',
      (entity) => entity.expiresAt,
      (entity, value) => entity.copyWith(expiresAt: value as int?),
    )),
    (ZorphyDescriptorField<PurchaseUiEntitlementLeaf, Object?>(
      'label',
      (entity) => entity.label,
      (entity, value) => entity.copyWith(label: value as String),
    )),
  ];

  static final List<String> _descriptorPointers = [
    PurchaseUiEntitlementLeaf.productIdPointer,
    PurchaseUiEntitlementLeaf.statePointer,
    PurchaseUiEntitlementLeaf.expiresAtPointer,
    PurchaseUiEntitlementLeaf.labelPointer,
  ];

  static final List<String> _descriptorWirePointers = [
    PurchaseUiEntitlementLeaf.productIdPointer,
    PurchaseUiEntitlementLeaf.statePointer,
    PurchaseUiEntitlementLeaf.expiresAtPointer,
    PurchaseUiEntitlementLeaf.labelPointer,
  ];

  String get typeName {
    return 'PurchaseUiEntitlementLeaf';
  }

  List<ZorphyDescriptorField<PurchaseUiEntitlementLeaf, Object?>> get fields {
    return [
      ZorphyDescriptorField<PurchaseUiEntitlementLeaf, Object?>(
        'productId',
        (entity) => entity.productId,
        (entity, value) => entity.copyWith(productId: value as String),
      ),
      ZorphyDescriptorField<PurchaseUiEntitlementLeaf, Object?>(
        'state',
        (entity) => entity.state,
        (entity, value) => entity.copyWith(state: value as EntitlementState),
      ),
      ZorphyDescriptorField<PurchaseUiEntitlementLeaf, Object?>(
        'expiresAt',
        (entity) => entity.expiresAt,
        (entity, value) => entity.copyWith(expiresAt: value as int?),
      ),
      ZorphyDescriptorField<PurchaseUiEntitlementLeaf, Object?>(
        'label',
        (entity) => entity.label,
        (entity, value) => entity.copyWith(label: value as String),
      ),
    ];
  }

  Map<String, Object?> toWire(PurchaseUiEntitlementLeaf entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<PurchaseUiEntitlementLeaf> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return PurchaseUiEntitlementLeaf.fromWire(raw, mode: mode);
  }

  ZorphyDescriptorField<PurchaseUiEntitlementLeaf, Object?>? fieldByPath(
    String jsonPointer,
  ) {
    return _descriptorByPointer(jsonPointer);
  }

  static ZorphyDescriptorField<PurchaseUiEntitlementLeaf, Object?>?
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

/// The reflection-free value descriptor for [PurchaseUiScreenDocument] (arrrrny/zorphy#1167).
final class _PurchaseUiScreenDocumentDescriptor
    implements ZorphyValueDescriptor<PurchaseUiScreenDocument> {
  const _PurchaseUiScreenDocumentDescriptor._();

  static final List<ZorphyDescriptorField<PurchaseUiScreenDocument, Object?>>
  _descriptorAllFields = [
    (ZorphyDescriptorField<PurchaseUiScreenDocument, Object?>(
      'screenId',
      (entity) => entity.screenId,
      (entity, value) => entity.copyWith(screenId: value as String),
    )),
    (ZorphyDescriptorField<PurchaseUiScreenDocument, Object?>(
      'userId',
      (entity) => entity.userId,
      (entity, value) => entity.copyWith(userId: value as String),
    )),
    (ZorphyDescriptorField<PurchaseUiScreenDocument, Object?>(
      'leaves',
      (entity) => entity.leaves,
      (entity, value) =>
          entity.copyWith(leaves: value as List<PurchaseUiEntitlementLeaf>),
    )),
  ];

  static final List<String> _descriptorPointers = [
    PurchaseUiScreenDocument.screenIdPointer,
    PurchaseUiScreenDocument.userIdPointer,
    PurchaseUiScreenDocument.leavesPointer,
  ];

  static final List<String> _descriptorWirePointers = [
    PurchaseUiScreenDocument.screenIdPointer,
    PurchaseUiScreenDocument.userIdPointer,
    PurchaseUiScreenDocument.leavesPointer,
  ];

  String get typeName {
    return 'PurchaseUiScreenDocument';
  }

  List<ZorphyDescriptorField<PurchaseUiScreenDocument, Object?>> get fields {
    return [
      ZorphyDescriptorField<PurchaseUiScreenDocument, Object?>(
        'screenId',
        (entity) => entity.screenId,
        (entity, value) => entity.copyWith(screenId: value as String),
      ),
      ZorphyDescriptorField<PurchaseUiScreenDocument, Object?>(
        'userId',
        (entity) => entity.userId,
        (entity, value) => entity.copyWith(userId: value as String),
      ),
      ZorphyDescriptorField<PurchaseUiScreenDocument, Object?>(
        'leaves',
        (entity) => entity.leaves,
        (entity, value) =>
            entity.copyWith(leaves: value as List<PurchaseUiEntitlementLeaf>),
      ),
    ];
  }

  Map<String, Object?> toWire(PurchaseUiScreenDocument entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<PurchaseUiScreenDocument> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return PurchaseUiScreenDocument.fromWire(raw, mode: mode);
  }

  ZorphyDescriptorField<PurchaseUiScreenDocument, Object?>? fieldByPath(
    String jsonPointer,
  ) {
    return _descriptorByPointer(jsonPointer);
  }

  static ZorphyDescriptorField<PurchaseUiScreenDocument, Object?>?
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

/// The reflection-free value descriptor for [PurchaseTelemetryEvent] (arrrrny/zorphy#1167).
final class _PurchaseTelemetryEventDescriptor
    implements ZorphyValueDescriptor<PurchaseTelemetryEvent> {
  const _PurchaseTelemetryEventDescriptor._();

  static final List<ZorphyDescriptorField<PurchaseTelemetryEvent, Object?>>
  _descriptorAllFields = [
    (ZorphyDescriptorField<PurchaseTelemetryEvent, Object?>(
      'name',
      (entity) => entity.name,
      (entity, value) => entity.copyWith(name: value as String),
    )),
    (ZorphyDescriptorField<PurchaseTelemetryEvent, Object?>(
      'attributes',
      (entity) => entity.attributes,
      (entity, value) =>
          entity.copyWith(attributes: value as Map<String, Object?>),
    )),
  ];

  static final List<String> _descriptorPointers = [
    PurchaseTelemetryEvent.namePointer,
    PurchaseTelemetryEvent.attributesPointer,
  ];

  static final List<String> _descriptorWirePointers = [
    PurchaseTelemetryEvent.namePointer,
    PurchaseTelemetryEvent.attributesPointer,
  ];

  String get typeName {
    return 'PurchaseTelemetryEvent';
  }

  List<ZorphyDescriptorField<PurchaseTelemetryEvent, Object?>> get fields {
    return [
      ZorphyDescriptorField<PurchaseTelemetryEvent, Object?>(
        'name',
        (entity) => entity.name,
        (entity, value) => entity.copyWith(name: value as String),
      ),
      ZorphyDescriptorField<PurchaseTelemetryEvent, Object?>(
        'attributes',
        (entity) => entity.attributes,
        (entity, value) =>
            entity.copyWith(attributes: value as Map<String, Object?>),
      ),
    ];
  }

  Map<String, Object?> toWire(PurchaseTelemetryEvent entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<PurchaseTelemetryEvent> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return PurchaseTelemetryEvent.fromWire(raw, mode: mode);
  }

  ZorphyDescriptorField<PurchaseTelemetryEvent, Object?>? fieldByPath(
    String jsonPointer,
  ) {
    return _descriptorByPointer(jsonPointer);
  }

  static ZorphyDescriptorField<PurchaseTelemetryEvent, Object?>?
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
