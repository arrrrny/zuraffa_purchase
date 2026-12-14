import 'dart:convert';

import 'package:test/test.dart';
import 'package:zuraffa_purchase/zuraffa_purchase.dart';
import 'package:zuraffa_subscriptions/zuraffa_subscriptions.dart'
    show EntitlementState;

void main() {
  group('EntitlementDocument', () {
    test('a grant adds the entry and stamps exactly its leaves as changed', () {
      final empty = emptyEntitlementDocument('user-1', now: 10);
      final granted = empty.apply(
        const GrantEntitlement(
          productId: 'pro.monthly',
          grantedAt: 1000,
          expiresAt: 5000,
        ),
      );

      expect(granted.entries.keys, ['pro.monthly']);
      expect(granted.grants('pro.monthly'), isTrue);
      expect(granted.revision, empty.revision + 1);
      expect(granted.generatedAt, greaterThanOrEqualTo(empty.generatedAt));
      expect(granted.changedLeavesFrom(empty), {
        const EntitlementLeaf('pro.monthly', EntitlementField.presence),
        const EntitlementLeaf('pro.monthly', EntitlementField.state),
        const EntitlementLeaf('pro.monthly', EntitlementField.grantedAt),
        const EntitlementLeaf('pro.monthly', EntitlementField.expiresAt),
      });
    });

    test('a patch that changes nothing keeps the revision', () {
      const grant = GrantEntitlement(
        productId: 'pro.monthly',
        grantedAt: 1000,
        expiresAt: 5000,
      );
      final granted = emptyEntitlementDocument('user-1').apply(grant);
      final again = granted.apply(grant);

      expect(again.revision, granted.revision);
      expect(again.changedLeavesFrom(granted), isEmpty);
      expect(again, granted);
    });

    test('a revoke flips the state to revoked and keeps the entry', () {
      final granted = emptyEntitlementDocument('user-1').apply(
        const GrantEntitlement(productId: 'pro.monthly', grantedAt: 1000),
      );
      final revoked = granted.apply(
        const RevokeEntitlement(productId: 'pro.monthly'),
      );

      expect(revoked.entries['pro.monthly']!.state, EntitlementState.revoked);
      expect(revoked.grants('pro.monthly'), isFalse);
      expect(revoked.changedLeavesFrom(granted), {
        const EntitlementLeaf('pro.monthly', EntitlementField.state),
      });
    });

    test('an expire flips the state to expired', () {
      final granted = emptyEntitlementDocument('user-1').apply(
        const GrantEntitlement(productId: 'pro.monthly', grantedAt: 1000),
      );
      final expired = granted.apply(
        const ExpireEntitlement(productId: 'pro.monthly'),
      );

      expect(expired.entries['pro.monthly']!.state, EntitlementState.expired);
      expect(expired.grants('pro.monthly'), isFalse);
    });

    test('a restore grants every entry it carries', () {
      final restored = emptyEntitlementDocument('user-1').apply(
        const RestoreEntitlements([
          EntitlementEntry.fromTrusted(
            productId: 'pro.monthly',
            state: EntitlementState.active,
            grantedAt: 1,
          ),
          EntitlementEntry.fromTrusted(
            productId: 'pro.yearly',
            state: EntitlementState.active,
            grantedAt: 2,
          ),
        ]),
      );

      expect(restored.entries.keys.toList()..sort(), [
        'pro.monthly',
        'pro.yearly',
      ]);
      expect(restored.grants('pro.yearly'), isTrue);
    });

    test('the wire form is normalized and round-trips', () {
      final document = emptyEntitlementDocument('user-1')
          .apply(const GrantEntitlement(productId: 'pro.yearly', grantedAt: 2))
          .apply(
            const GrantEntitlement(productId: 'pro.monthly', grantedAt: 1),
          );

      final wire = document.toWire();
      final entries = wire['entries']! as Map<String, Object?>;
      expect(entries.keys.toList(), ['pro.monthly', 'pro.yearly']);
      expect(EntitlementDocument.fromWire(wire).getOrThrow(), document);
    });

    test('nothing in the document carries a receipt or a store payload', () {
      final document = emptyEntitlementDocument(
        'user-1',
      ).apply(const GrantEntitlement(productId: 'pro.monthly', grantedAt: 1));

      final encoded = jsonEncode(document.toWire());
      for (final forbidden in sensitiveFieldNames) {
        expect(encoded, isNot(contains(forbidden)));
      }
    });

    test('leafValue reads the leaf it names', () {
      final document = emptyEntitlementDocument('user-1').apply(
        const GrantEntitlement(
          productId: 'pro.monthly',
          grantedAt: 1000,
          expiresAt: 5000,
        ),
      );

      expect(
        document.leafValue(
          const EntitlementLeaf('pro.monthly', EntitlementField.state),
        ),
        EntitlementState.active,
      );
      expect(
        document.leafValue(
          const EntitlementLeaf('pro.monthly', EntitlementField.expiresAt),
        ),
        5000,
      );
      expect(
        document.leafValue(
          const EntitlementLeaf('pro.yearly', EntitlementField.presence),
        ),
        isFalse,
      );
    });
  });
  test('a leaf describes itself', () {
    expect(
      const EntitlementLeaf('pro.monthly', EntitlementField.state).toString(),
      'EntitlementLeaf(pro.monthly.state)',
    );
  });

  group('EntitlementDocument identity helpers', () {
    test('an entry copies one field and keeps the rest', () {
      const entry = EntitlementEntry(
        productId: 'pro.monthly',
        grantedAt: 1000,
        expiresAt: 2000,
      );
      final copy = entry.copyWith(expiresAt: 3000);

      expect(copy.expiresAt, 3000);
      expect(copy.state, entry.state);
      expect(copy.grantedAt, entry.grantedAt);
    });

    test('entries hash and describe themselves', () {
      const entry = EntitlementEntry(
        productId: 'pro.monthly',
        grantedAt: 1000,
        expiresAt: 2000,
      );

      expect(
        entry.hashCode,
        const EntitlementEntry(
          productId: 'pro.monthly',
          grantedAt: 1000,
          expiresAt: 2000,
        ).hashCode,
      );
      expect(
        entry.toString(),
        'EntitlementEntry(pro.monthly, active, grantedAt: 1000, '
        'expiresAt: 2000)',
      );
    });

    test('entries differing in one field hash differently', () {
      const base = EntitlementEntry(
        productId: 'pro.monthly',
        grantedAt: 1000,
        expiresAt: 2000,
      );
      final variants = [
        const EntitlementEntry(
          productId: 'pro.yearly',
          grantedAt: 1000,
          expiresAt: 2000,
        ),
        base.copyWith(state: EntitlementState.expired),
        base.copyWith(grantedAt: 1001),
        base.copyWith(expiresAt: 2001),
      ];

      final hashes = {
        base.hashCode,
        for (final variant in variants) variant.hashCode,
      };
      expect(hashes, hasLength(variants.length + 1));
    });

    test('the entry hash combines every field in its declared order', () {
      const entry = EntitlementEntry(
        productId: 'pro.monthly',
        grantedAt: 1000,
        expiresAt: 2000,
      );

      expect(
        entry.hashCode,
        Object.hash('pro.monthly', entry.state, 1000, 2000),
      );
    });

    test('a document looks up entries and describes itself', () {
      final document = EntitlementDocument.empty(
        'user-1',
      ).apply(const GrantEntitlement(productId: 'pro.monthly', grantedAt: 1));

      expect(document.entryFor('pro.monthly')!.productId, 'pro.monthly');
      expect(document.entryFor('pro.yearly'), isNull);
      expect(document.hashCode, isA<int>());
      expect(document.toString(), contains('pro.monthly'));
    });

    test('a re-grant with a new expiry changes only expiresAt', () {
      final granted = EntitlementDocument.empty('user-1').apply(
        const GrantEntitlement(
          productId: 'pro.monthly',
          grantedAt: 1000,
          expiresAt: 2000,
        ),
      );
      final regranted = granted.apply(
        const GrantEntitlement(
          productId: 'pro.monthly',
          grantedAt: 1000,
          expiresAt: 3000,
        ),
      );

      expect(regranted.changedLeavesFrom(granted), {
        const EntitlementLeaf('pro.monthly', EntitlementField.expiresAt),
      });
    });

    test('a re-grant with a new timestamp changes only grantedAt', () {
      final granted = EntitlementDocument.empty('user-1').apply(
        const GrantEntitlement(productId: 'pro.monthly', grantedAt: 1000),
      );
      final regranted = granted.apply(
        const GrantEntitlement(productId: 'pro.monthly', grantedAt: 2000),
      );

      expect(regranted.changedLeavesFrom(granted), {
        const EntitlementLeaf('pro.monthly', EntitlementField.grantedAt),
      });
    });
  });
}
