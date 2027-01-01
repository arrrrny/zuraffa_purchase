import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_purchase/zuraffa_purchase.dart';
import 'package:zuraffa_subscriptions/zuraffa_subscriptions.dart'
    show Entitlement, EntitlementState;

void main() {
  late ZfaStore store;

  setUp(() {
    final registry = ZfaTypeRegistry()..register(Entitlement.descriptor);
    store = ZfaStore(registry: registry);
  });

  test('a patch drives only the subscribed leaves', () async {
    final projection = EntitlementProjection(
      store: store,
      initial: emptyEntitlementDocument('user-1'),
    );
    final monthly = projection.watch(
      const EntitlementLeaf('pro.monthly', EntitlementField.state),
    );
    final yearly = projection.watch(
      const EntitlementLeaf('pro.yearly', EntitlementField.state),
    );
    final monthlyEvents = <Object?>[];
    final yearlyEvents = <Object?>[];
    monthly.changes.listen(monthlyEvents.add);
    yearly.changes.listen(yearlyEvents.add);
    await pumpEventQueue();
    monthlyEvents.clear(); // drop the current-value replays
    yearlyEvents.clear();

    projection.apply(
      const GrantEntitlement(productId: 'pro.monthly', grantedAt: 1),
    );
    await pumpEventQueue();

    expect(monthlyEvents, [EntitlementState.active]);
    expect(
      yearlyEvents,
      isEmpty,
      reason: 'a leaf nobody patched is never driven',
    );
    addTearDown(monthly.close);
    addTearDown(yearly.close);
  });

  test('the patch is written through the ZfaStore backend', () {
    final projection = EntitlementProjection(
      store: store,
      initial: emptyEntitlementDocument('user-1'),
    );
    final before = store.revision;

    projection.apply(
      const GrantEntitlement(productId: 'pro.monthly', grantedAt: 1),
    );

    expect(
      store.revision,
      greaterThan(before),
      reason: 'the entitlement row is persisted through the store',
    );
    final row = store.read(Entitlement.descriptor, 'ent-user-1-pro.monthly');
    expect(row, isNotNull);
    expect(row!.productId, 'pro.monthly');
    expect(row.state, EntitlementState.active);
  });

  test('an identical patch emits nothing', () async {
    final projection = EntitlementProjection(
      store: store,
      initial: emptyEntitlementDocument('user-1'),
    );
    const grant = GrantEntitlement(productId: 'pro.monthly', grantedAt: 1);
    projection.apply(grant);
    final handle = projection.watch(
      const EntitlementLeaf('pro.monthly', EntitlementField.state),
    );
    final events = <Object?>[];
    handle.changes.listen(events.add);
    await pumpEventQueue();
    events.clear(); // drop the current-value replay

    projection.apply(grant);
    await pumpEventQueue();

    expect(events, isEmpty, reason: 'unchanged leaves are not re-emitted');
    addTearDown(handle.close);
  });

  test('a handle replays the current value on listen', () async {
    final projection = EntitlementProjection(
      store: store,
      initial: emptyEntitlementDocument(
        'user-1',
      ).apply(const GrantEntitlement(productId: 'pro.monthly', grantedAt: 1)),
    );
    final handle = projection.watch(
      const EntitlementLeaf('pro.monthly', EntitlementField.presence),
    );

    expect(await handle.changes.first, isTrue);
    addTearDown(handle.close);
  });

  test('a change applied before listen is replayed exactly once', () async {
    final projection = EntitlementProjection(
      store: store,
      initial: emptyEntitlementDocument('user-1'),
    );
    final handle = projection.watch(
      const EntitlementLeaf('pro.monthly', EntitlementField.expiresAt),
    );
    projection.apply(
      const GrantEntitlement(
        productId: 'pro.monthly',
        grantedAt: 1,
        expiresAt: 5000,
      ),
    );

    final events = <Object?>[];
    handle.changes.listen(events.add);
    await pumpEventQueue();

    expect(events, [5000]);
    addTearDown(handle.close);
  });

  test('two watchers of one leaf each get a live subscription', () async {
    final projection = EntitlementProjection(
      store: store,
      initial: emptyEntitlementDocument('user-1'),
    );
    const leaf = EntitlementLeaf('pro.monthly', EntitlementField.expiresAt);
    final first = projection.watch(leaf);
    final second = projection.watch(leaf);
    expect(identical(first, second), isFalse);

    final firstEvents = <Object?>[];
    final secondEvents = <Object?>[];
    first.changes.listen(firstEvents.add);
    second.changes.listen(secondEvents.add);
    await pumpEventQueue();
    firstEvents.clear();
    secondEvents.clear();

    projection.apply(
      const GrantEntitlement(
        productId: 'pro.monthly',
        grantedAt: 1,
        expiresAt: 5000,
      ),
    );
    await pumpEventQueue();
    expect(firstEvents, [5000]);
    expect(secondEvents, [5000]);

    await first.close();
    projection.apply(
      const GrantEntitlement(
        productId: 'pro.monthly',
        grantedAt: 1,
        expiresAt: 6000,
      ),
    );
    await pumpEventQueue();
    expect(secondEvents, [5000, 6000]);

    final third = projection.watch(leaf);
    expect(await third.changes.first, 6000);
    addTearDown(second.close);
    addTearDown(third.close);
  });
  test('a handle exposes its latest value', () async {
    final projection = EntitlementProjection(
      store: store,
      initial: emptyEntitlementDocument('user-1'),
    );
    final handle = projection.watch(
      const EntitlementLeaf('pro.monthly', EntitlementField.presence),
    );

    final events = <Object?>[];
    final subscription = handle.changes.listen(events.add);
    expect(handle.value, isFalse);
    projection.apply(
      const GrantEntitlement(productId: 'pro.monthly', grantedAt: 1),
    );
    expect(handle.value, isTrue);

    await handle.close();
    await subscription.cancel();
    expect(events, contains(true));
  });

  test('dispose releases every open subscription', () async {
    final projection = EntitlementProjection(
      store: store,
      initial: emptyEntitlementDocument('user-1'),
    );
    final first = projection.watch(
      const EntitlementLeaf('pro.monthly', EntitlementField.state),
    );
    final second = projection.watch(
      const EntitlementLeaf('pro.yearly', EntitlementField.state),
    );

    final firstDone = first.changes.toList();
    final secondDone = second.changes.toList();

    await projection.dispose();

    expect(await firstDone, [null]);
    expect(await secondDone, [null]);
  });

  test('two accounts persist separate rows', () {
    final first = EntitlementProjection(
      store: store,
      initial: emptyEntitlementDocument('user-1'),
    );
    first.apply(const GrantEntitlement(productId: 'pro.monthly', grantedAt: 1));

    final second = EntitlementProjection(
      store: store,
      initial: emptyEntitlementDocument('user-2'),
    );
    second.apply(
      const GrantEntitlement(productId: 'pro.monthly', grantedAt: 2),
    );

    final firstRow = store.read(
      Entitlement.descriptor,
      'ent-user-1-pro.monthly',
    );
    final secondRow = store.read(
      Entitlement.descriptor,
      'ent-user-2-pro.monthly',
    );
    expect(firstRow, isNotNull);
    expect(secondRow, isNotNull);
    expect(firstRow!.userId, 'user-1');
    expect(secondRow!.userId, 'user-2');
  });

  test('dispose completes when a watched leaf was never listened to', () async {
    final projection = EntitlementProjection(
      store: store,
      initial: emptyEntitlementDocument('user-1'),
    );
    projection.watch(
      const EntitlementLeaf('pro.monthly', EntitlementField.state),
    );
    // No listener: a single-subscription controller's close() future never
    // completes without one, so awaiting it would hang dispose() forever.
    await projection.dispose().timeout(const Duration(seconds: 1));
  });

  test('a handle whose listener was cancelled closes within a bound', () async {
    final projection = EntitlementProjection(
      store: store,
      initial: emptyEntitlementDocument('user-1'),
    );
    final handle = projection.watch(
      const EntitlementLeaf('pro.monthly', EntitlementField.state),
    );
    final subscription = handle.changes.listen((_) {});
    await subscription.cancel();
    await handle.close().timeout(const Duration(seconds: 1));
  });
}
