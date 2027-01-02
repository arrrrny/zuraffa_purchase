// dart format width=80
part of 'migration.dart';

// ignore_for_file: type=lint
final class _ZorphyCopyWithSentinel {
  const _ZorphyCopyWithSentinel();
}

const Object _sentinel = _ZorphyCopyWithSentinel();
bool _zorphyCopyWithIdentical(Object? a, Object? b) {
  return identical(a, b);
}

final class LegacyPurchaseResult
    implements ZorphyValueBase, ZorphyBoundedWireEncodable {
  const LegacyPurchaseResult.fromTrusted({
    required this.status,
    required this.productId,
    required this.transactionId,
    required this.purchasedAt,
    this.expiresAt,
    this.pendingFinish,
    this.receipt,
  });

  final String status;

  final String productId;

  final String transactionId;

  final int purchasedAt;

  final int? expiresAt;

  final bool? pendingFinish;

  final String? receipt;

  static const LegacyPurchaseResultLenses lenses = LegacyPurchaseResultLenses();

  static const ZorphyValueDescriptor<LegacyPurchaseResult> descriptor =
      _LegacyPurchaseResultDescriptor._();

  static const String statusPointer = '/status';

  static const String productIdPointer = '/product_id';

  static const String transactionIdPointer = '/transaction_id';

  static const String purchasedAtPointer = '/purchased_at';

  static const String expiresAtPointer = '/expires_at';

  static const String pendingFinishPointer = '/pending_finish';

  static const String receiptPointer = '/receipt';

  LegacyPurchaseResultCopyWith get copyWith =>
      _LegacyPurchaseResultCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is LegacyPurchaseResult &&
        this.status == other.status &&
        this.productId == other.productId &&
        this.transactionId == other.transactionId &&
        this.purchasedAt == other.purchasedAt &&
        this.expiresAt == other.expiresAt &&
        this.pendingFinish == other.pendingFinish &&
        this.receipt == other.receipt;
  }

  @override
  int get hashCode => Object.hashAll([
    status,
    productId,
    transactionId,
    purchasedAt,
    expiresAt,
    pendingFinish,
    receipt,
  ]);

  @override
  String toString() =>
      'LegacyPurchaseResult(status: ${status}, productId: ${productId}, transactionId: ${transactionId}, purchasedAt: ${purchasedAt}, expiresAt: ${expiresAt}, pendingFinish: ${pendingFinish}, receipt: ${receipt})';

  static ZorphyBoundaryResult<LegacyPurchaseResult> fromWire(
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
      return BoundaryErr<LegacyPurchaseResult>(
        targetType: 'LegacyPurchaseResult',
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
          'status',
          'product_id',
          'transaction_id',
          'purchased_at',
          'expires_at',
          'pending_finish',
          'receipt',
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
    final Object? raw_status = rawMap['status'];
    final String? _status = _boundaryAs<String>(
      raw_status,
      statusPointer,
      violations,
    );
    final Object? raw_productId = rawMap['product_id'];
    final String? _productId = _boundaryAs<String>(
      raw_productId,
      productIdPointer,
      violations,
    );
    final Object? raw_transactionId = rawMap['transaction_id'];
    final String? _transactionId = _boundaryAs<String>(
      raw_transactionId,
      transactionIdPointer,
      violations,
    );
    final Object? raw_purchasedAt = rawMap['purchased_at'];
    final int? _purchasedAt = _boundaryAs<int>(
      raw_purchasedAt,
      purchasedAtPointer,
      violations,
    );
    final Object? raw_expiresAt = rawMap['expires_at'];
    int? _expiresAt;
    if (raw_expiresAt != null) {
      _expiresAt = _boundaryAs<int>(
        raw_expiresAt,
        expiresAtPointer,
        violations,
      );
    }
    final Object? raw_pendingFinish = rawMap['pending_finish'];
    bool? _pendingFinish;
    if (raw_pendingFinish != null) {
      _pendingFinish = _boundaryAs<bool>(
        raw_pendingFinish,
        pendingFinishPointer,
        violations,
      );
    }
    final Object? raw_receipt = rawMap['receipt'];
    String? _receipt;
    if (raw_receipt != null) {
      _receipt = _boundaryAs<String>(raw_receipt, receiptPointer, violations);
    }
    if (violations.isNotEmpty) {
      return BoundaryErr<LegacyPurchaseResult>(
        targetType: 'LegacyPurchaseResult',
        violations: violations,
      );
    }
    return BoundaryOk<LegacyPurchaseResult>(
      LegacyPurchaseResult.fromTrusted(
        status: _status!,
        productId: _productId!,
        transactionId: _transactionId!,
        purchasedAt: _purchasedAt!,
        expiresAt: _expiresAt,
        pendingFinish: _pendingFinish,
        receipt: _receipt,
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding LegacyPurchaseResult',
      );
    }
    final map = <String, Object?>{};
    map['status'] = this.status;
    map['product_id'] = this.productId;
    map['transaction_id'] = this.transactionId;
    map['purchased_at'] = this.purchasedAt;
    final _expiresAt = this.expiresAt;
    if (_expiresAt != null) {
      map['expires_at'] = _expiresAt;
    }
    final _pendingFinish = this.pendingFinish;
    if (_pendingFinish != null) {
      map['pending_finish'] = _pendingFinish;
    }
    final _receipt = this.receipt;
    if (_receipt != null) {
      map['receipt'] = _receipt;
    }
    return map;
  }

  static ZorphyBoundaryResult<LegacyPurchaseResult> fromJson(
    Map<String, dynamic> json,
  ) {
    return LegacyPurchaseResult.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [LegacyPurchaseResult].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<LegacyPurchaseResult, Object?>? resolvePath(
    String pointer,
  ) {
    return switch (pointer) {
      statusPointer => ZorphyLens<LegacyPurchaseResult, Object?>(
        path: statusPointer,
        get: (root) => root.status,
        set: (root, value) => root.copyWith(status: value as String),
      ),
      productIdPointer => ZorphyLens<LegacyPurchaseResult, Object?>(
        path: productIdPointer,
        get: (root) => root.productId,
        set: (root, value) => root.copyWith(productId: value as String),
      ),
      transactionIdPointer => ZorphyLens<LegacyPurchaseResult, Object?>(
        path: transactionIdPointer,
        get: (root) => root.transactionId,
        set: (root, value) => root.copyWith(transactionId: value as String),
      ),
      purchasedAtPointer => ZorphyLens<LegacyPurchaseResult, Object?>(
        path: purchasedAtPointer,
        get: (root) => root.purchasedAt,
        set: (root, value) => root.copyWith(purchasedAt: value as int),
      ),
      expiresAtPointer => ZorphyLens<LegacyPurchaseResult, Object?>(
        path: expiresAtPointer,
        get: (root) => root.expiresAt,
        set: (root, value) => root.copyWith(expiresAt: value as int?),
      ),
      pendingFinishPointer => ZorphyLens<LegacyPurchaseResult, Object?>(
        path: pendingFinishPointer,
        get: (root) => root.pendingFinish,
        set: (root, value) => root.copyWith(pendingFinish: value as bool?),
      ),
      receiptPointer => ZorphyLens<LegacyPurchaseResult, Object?>(
        path: receiptPointer,
        get: (root) => root.receipt,
        set: (root, value) => root.copyWith(receipt: value as String?),
      ),
      _ => null,
    };
  }
}

abstract interface class LegacyPurchaseResultCopyWith {
  LegacyPurchaseResult call({
    String? status,
    String? productId,
    String? transactionId,
    int? purchasedAt,
    Object? expiresAt = _sentinel,
    Object? pendingFinish = _sentinel,
    Object? receipt = _sentinel,
  });
}

final class _LegacyPurchaseResultCopyWith
    implements LegacyPurchaseResultCopyWith {
  const _LegacyPurchaseResultCopyWith(this._value);

  final LegacyPurchaseResult _value;

  @override
  LegacyPurchaseResult call({
    Object? status,
    Object? productId,
    Object? transactionId,
    Object? purchasedAt,
    Object? expiresAt = _sentinel,
    Object? pendingFinish = _sentinel,
    Object? receipt = _sentinel,
  }) {
    _value;
    return LegacyPurchaseResult.fromTrusted(
      status: status == null ? _value.status : status as String,
      productId: productId == null ? _value.productId : productId as String,
      transactionId: transactionId == null
          ? _value.transactionId
          : transactionId as String,
      purchasedAt: purchasedAt == null
          ? _value.purchasedAt
          : purchasedAt as int,
      expiresAt: _zorphyCopyWithIdentical(expiresAt, _sentinel)
          ? _value.expiresAt
          : expiresAt as int?,
      pendingFinish: _zorphyCopyWithIdentical(pendingFinish, _sentinel)
          ? _value.pendingFinish
          : pendingFinish as bool?,
      receipt: _zorphyCopyWithIdentical(receipt, _sentinel)
          ? _value.receipt
          : receipt as String?,
    );
  }
}

class LegacyPurchaseResultMockData {
  LegacyPurchaseResultMockData._();

  static LegacyPurchaseResult single({int seed = 0, int depth = 0}) {
    return LegacyPurchaseResult.fromTrusted(
      status: 'status-${seed}',
      productId: 'productid-${seed}',
      transactionId: 'transactionid-${seed}',
      purchasedAt: seed % 97 + 990,
      expiresAt: seed % 97 + 919,
      pendingFinish: seed.isEven,
      receipt: 'receipt-${seed}',
    );
  }

  static LegacyPurchaseResult? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<LegacyPurchaseResult> list({int count = 10}) {
    return List<LegacyPurchaseResult>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

class LegacyPurchaseResultWireFixtures {
  LegacyPurchaseResultWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return LegacyPurchaseResultMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(Map<String, Object?>.of(base)..remove('status'));
    maps.add(Map<String, Object?>.of(base)..['status'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('product_id'));
    maps.add(Map<String, Object?>.of(base)..['product_id'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('transaction_id'));
    maps.add(Map<String, Object?>.of(base)..['transaction_id'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('purchased_at'));
    maps.add(Map<String, Object?>.of(base)..['purchased_at'] = 'not-an-int');
    maps.add(Map<String, Object?>.of(base)..['expires_at'] = 'not-an-int');
    maps.add(Map<String, Object?>.of(base)..['pending_finish'] = 'not-a-bool');
    maps.add(Map<String, Object?>.of(base)..['receipt'] = 12345);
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

/// Typed lenses over [LegacyPurchaseResult] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `LegacyPurchaseResult.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class LegacyPurchaseResultLenses {
  const LegacyPurchaseResultLenses();

  ZorphyLens<LegacyPurchaseResult, String> get status =>
      const ZorphyLens<LegacyPurchaseResult, String>(
        path: LegacyPurchaseResult.statusPointer,
        get: _getStatus,
        set: _setStatus,
      );

  static String _getStatus(LegacyPurchaseResult root) => root.status;

  static LegacyPurchaseResult _setStatus(
    LegacyPurchaseResult root,
    String value,
  ) => root.copyWith(status: value);

  ZorphyLens<LegacyPurchaseResult, String> get productId =>
      const ZorphyLens<LegacyPurchaseResult, String>(
        path: LegacyPurchaseResult.productIdPointer,
        get: _getProductId,
        set: _setProductId,
      );

  static String _getProductId(LegacyPurchaseResult root) => root.productId;

  static LegacyPurchaseResult _setProductId(
    LegacyPurchaseResult root,
    String value,
  ) => root.copyWith(productId: value);

  ZorphyLens<LegacyPurchaseResult, String> get transactionId =>
      const ZorphyLens<LegacyPurchaseResult, String>(
        path: LegacyPurchaseResult.transactionIdPointer,
        get: _getTransactionId,
        set: _setTransactionId,
      );

  static String _getTransactionId(LegacyPurchaseResult root) =>
      root.transactionId;

  static LegacyPurchaseResult _setTransactionId(
    LegacyPurchaseResult root,
    String value,
  ) => root.copyWith(transactionId: value);

  ZorphyLens<LegacyPurchaseResult, int> get purchasedAt =>
      const ZorphyLens<LegacyPurchaseResult, int>(
        path: LegacyPurchaseResult.purchasedAtPointer,
        get: _getPurchasedAt,
        set: _setPurchasedAt,
      );

  static int _getPurchasedAt(LegacyPurchaseResult root) => root.purchasedAt;

  static LegacyPurchaseResult _setPurchasedAt(
    LegacyPurchaseResult root,
    int value,
  ) => root.copyWith(purchasedAt: value);

  ZorphyLens<LegacyPurchaseResult, int?> get expiresAt =>
      const ZorphyLens<LegacyPurchaseResult, int?>(
        path: LegacyPurchaseResult.expiresAtPointer,
        get: _getExpiresAt,
        set: _setExpiresAt,
      );

  static int? _getExpiresAt(LegacyPurchaseResult root) => root.expiresAt;

  static LegacyPurchaseResult _setExpiresAt(
    LegacyPurchaseResult root,
    int? value,
  ) => root.copyWith(expiresAt: value);

  ZorphyLens<LegacyPurchaseResult, bool?> get pendingFinish =>
      const ZorphyLens<LegacyPurchaseResult, bool?>(
        path: LegacyPurchaseResult.pendingFinishPointer,
        get: _getPendingFinish,
        set: _setPendingFinish,
      );

  static bool? _getPendingFinish(LegacyPurchaseResult root) =>
      root.pendingFinish;

  static LegacyPurchaseResult _setPendingFinish(
    LegacyPurchaseResult root,
    bool? value,
  ) => root.copyWith(pendingFinish: value);

  ZorphyLens<LegacyPurchaseResult, String?> get receipt =>
      const ZorphyLens<LegacyPurchaseResult, String?>(
        path: LegacyPurchaseResult.receiptPointer,
        get: _getReceipt,
        set: _setReceipt,
      );

  static String? _getReceipt(LegacyPurchaseResult root) => root.receipt;

  static LegacyPurchaseResult _setReceipt(
    LegacyPurchaseResult root,
    String? value,
  ) => root.copyWith(receipt: value);
}

/// Typed field descriptors over [LegacyPurchaseResult] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `LegacyPurchaseResultFields.all`.
abstract final class LegacyPurchaseResultFields {
  static const ZorphyField<LegacyPurchaseResult, String> status =
      ZorphyField<LegacyPurchaseResult, String>(
        name: 'status',
        jsonKey: 'status',
        pointer: LegacyPurchaseResult.statusPointer,
        get: _getStatus,
        set: _setStatus,
      );

  static const ZorphyField<LegacyPurchaseResult, String> productId =
      ZorphyField<LegacyPurchaseResult, String>(
        name: 'productId',
        jsonKey: 'product_id',
        pointer: LegacyPurchaseResult.productIdPointer,
        wireName: 'product_id',
        get: _getProductId,
        set: _setProductId,
      );

  static const ZorphyField<LegacyPurchaseResult, String> transactionId =
      ZorphyField<LegacyPurchaseResult, String>(
        name: 'transactionId',
        jsonKey: 'transaction_id',
        pointer: LegacyPurchaseResult.transactionIdPointer,
        wireName: 'transaction_id',
        get: _getTransactionId,
        set: _setTransactionId,
      );

  static const ZorphyField<LegacyPurchaseResult, int> purchasedAt =
      ZorphyField<LegacyPurchaseResult, int>(
        name: 'purchasedAt',
        jsonKey: 'purchased_at',
        pointer: LegacyPurchaseResult.purchasedAtPointer,
        wireName: 'purchased_at',
        get: _getPurchasedAt,
        set: _setPurchasedAt,
      );

  static const ZorphyField<LegacyPurchaseResult, int?> expiresAt =
      ZorphyField<LegacyPurchaseResult, int?>(
        name: 'expiresAt',
        jsonKey: 'expires_at',
        pointer: LegacyPurchaseResult.expiresAtPointer,
        wireName: 'expires_at',
        get: _getExpiresAt,
        set: _setExpiresAt,
      );

  static const ZorphyField<LegacyPurchaseResult, bool?> pendingFinish =
      ZorphyField<LegacyPurchaseResult, bool?>(
        name: 'pendingFinish',
        jsonKey: 'pending_finish',
        pointer: LegacyPurchaseResult.pendingFinishPointer,
        wireName: 'pending_finish',
        get: _getPendingFinish,
        set: _setPendingFinish,
      );

  static const ZorphyField<LegacyPurchaseResult, String?> receipt =
      ZorphyField<LegacyPurchaseResult, String?>(
        name: 'receipt',
        jsonKey: 'receipt',
        pointer: LegacyPurchaseResult.receiptPointer,
        get: _getReceipt,
        set: _setReceipt,
      );

  static final List<ZorphyField<LegacyPurchaseResult, Object?>> all =
      List.unmodifiable([
        status.asObject,
        productId.asObject,
        transactionId.asObject,
        purchasedAt.asObject,
        expiresAt.asObject,
        pendingFinish.asObject,
        receipt.asObject,
      ]);

  static String _getStatus(LegacyPurchaseResult root) => root.status;

  static LegacyPurchaseResult _setStatus(
    LegacyPurchaseResult root,
    String value,
  ) => root.copyWith(status: value);

  static String _getProductId(LegacyPurchaseResult root) => root.productId;

  static LegacyPurchaseResult _setProductId(
    LegacyPurchaseResult root,
    String value,
  ) => root.copyWith(productId: value);

  static String _getTransactionId(LegacyPurchaseResult root) =>
      root.transactionId;

  static LegacyPurchaseResult _setTransactionId(
    LegacyPurchaseResult root,
    String value,
  ) => root.copyWith(transactionId: value);

  static int _getPurchasedAt(LegacyPurchaseResult root) => root.purchasedAt;

  static LegacyPurchaseResult _setPurchasedAt(
    LegacyPurchaseResult root,
    int value,
  ) => root.copyWith(purchasedAt: value);

  static int? _getExpiresAt(LegacyPurchaseResult root) => root.expiresAt;

  static LegacyPurchaseResult _setExpiresAt(
    LegacyPurchaseResult root,
    int? value,
  ) => root.copyWith(expiresAt: value);

  static bool? _getPendingFinish(LegacyPurchaseResult root) =>
      root.pendingFinish;

  static LegacyPurchaseResult _setPendingFinish(
    LegacyPurchaseResult root,
    bool? value,
  ) => root.copyWith(pendingFinish: value);

  static String? _getReceipt(LegacyPurchaseResult root) => root.receipt;

  static LegacyPurchaseResult _setReceipt(
    LegacyPurchaseResult root,
    String? value,
  ) => root.copyWith(receipt: value);
}

/// The reflection-free value descriptor for [LegacyPurchaseResult] (arrrrny/zorphy#1167).
final class _LegacyPurchaseResultDescriptor
    implements ZorphyValueDescriptor<LegacyPurchaseResult> {
  const _LegacyPurchaseResultDescriptor._();

  static final List<ZorphyDescriptorField<LegacyPurchaseResult, Object?>>
  _descriptorAllFields = [
    (ZorphyDescriptorField<LegacyPurchaseResult, Object?>(
      'status',
      (entity) => entity.status,
      (entity, value) => entity.copyWith(status: value as String),
    )),
    (ZorphyDescriptorField<LegacyPurchaseResult, Object?>(
      'productId',
      (entity) => entity.productId,
      (entity, value) => entity.copyWith(productId: value as String),
    )),
    (ZorphyDescriptorField<LegacyPurchaseResult, Object?>(
      'transactionId',
      (entity) => entity.transactionId,
      (entity, value) => entity.copyWith(transactionId: value as String),
    )),
    (ZorphyDescriptorField<LegacyPurchaseResult, Object?>(
      'purchasedAt',
      (entity) => entity.purchasedAt,
      (entity, value) => entity.copyWith(purchasedAt: value as int),
    )),
    (ZorphyDescriptorField<LegacyPurchaseResult, Object?>(
      'expiresAt',
      (entity) => entity.expiresAt,
      (entity, value) => entity.copyWith(expiresAt: value as int?),
    )),
    (ZorphyDescriptorField<LegacyPurchaseResult, Object?>(
      'pendingFinish',
      (entity) => entity.pendingFinish,
      (entity, value) => entity.copyWith(pendingFinish: value as bool?),
    )),
    (ZorphyDescriptorField<LegacyPurchaseResult, Object?>(
      'receipt',
      (entity) => entity.receipt,
      (entity, value) => entity.copyWith(receipt: value as String?),
    )),
  ];

  static final List<String> _descriptorPointers = [
    LegacyPurchaseResult.statusPointer,
    LegacyPurchaseResult.productIdPointer,
    LegacyPurchaseResult.transactionIdPointer,
    LegacyPurchaseResult.purchasedAtPointer,
    LegacyPurchaseResult.expiresAtPointer,
    LegacyPurchaseResult.pendingFinishPointer,
    LegacyPurchaseResult.receiptPointer,
  ];

  static final List<String> _descriptorWirePointers = [
    LegacyPurchaseResult.statusPointer,
    '/product_id',
    '/transaction_id',
    '/purchased_at',
    '/expires_at',
    '/pending_finish',
    LegacyPurchaseResult.receiptPointer,
  ];

  String get typeName {
    return 'LegacyPurchaseResult';
  }

  List<ZorphyDescriptorField<LegacyPurchaseResult, Object?>> get fields {
    return [
      ZorphyDescriptorField<LegacyPurchaseResult, Object?>(
        'status',
        (entity) => entity.status,
        (entity, value) => entity.copyWith(status: value as String),
      ),
      ZorphyDescriptorField<LegacyPurchaseResult, Object?>(
        'productId',
        (entity) => entity.productId,
        (entity, value) => entity.copyWith(productId: value as String),
      ),
      ZorphyDescriptorField<LegacyPurchaseResult, Object?>(
        'transactionId',
        (entity) => entity.transactionId,
        (entity, value) => entity.copyWith(transactionId: value as String),
      ),
      ZorphyDescriptorField<LegacyPurchaseResult, Object?>(
        'purchasedAt',
        (entity) => entity.purchasedAt,
        (entity, value) => entity.copyWith(purchasedAt: value as int),
      ),
      ZorphyDescriptorField<LegacyPurchaseResult, Object?>(
        'expiresAt',
        (entity) => entity.expiresAt,
        (entity, value) => entity.copyWith(expiresAt: value as int?),
      ),
      ZorphyDescriptorField<LegacyPurchaseResult, Object?>(
        'pendingFinish',
        (entity) => entity.pendingFinish,
        (entity, value) => entity.copyWith(pendingFinish: value as bool?),
      ),
      ZorphyDescriptorField<LegacyPurchaseResult, Object?>(
        'receipt',
        (entity) => entity.receipt,
        (entity, value) => entity.copyWith(receipt: value as String?),
      ),
    ];
  }

  Map<String, Object?> toWire(LegacyPurchaseResult entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<LegacyPurchaseResult> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return LegacyPurchaseResult.fromWire(raw, mode: mode);
  }

  ZorphyDescriptorField<LegacyPurchaseResult, Object?>? fieldByPath(
    String jsonPointer,
  ) {
    return _descriptorByPointer(jsonPointer);
  }

  static ZorphyDescriptorField<LegacyPurchaseResult, Object?>?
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
