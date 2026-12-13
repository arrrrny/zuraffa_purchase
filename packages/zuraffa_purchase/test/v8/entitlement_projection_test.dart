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
      initial: EntitlementDocument.empty('user-1'),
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
      initial: EntitlementDocument.empty('user-1'),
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
    final row = store.read(Entitlement.descriptor, 'ent-pro.monthly');
    expect(row, isNotNull);
    expect(row!.productId, 'pro.monthly');
    expect(row.state, EntitlementState.active);
  });

  test('an identical patch emits nothing', () async {
    final projection = EntitlementProjection(
      store: store,
      initial: EntitlementDocument.empty('user-1'),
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
      initial: EntitlementDocument.empty(
        'user-1',
      ).apply(const GrantEntitlement(productId: 'pro.monthly', grantedAt: 1)),
    );
    final handle = projection.watch(
      const EntitlementLeaf('pro.monthly', EntitlementField.presence),
    );

    expect(await handle.changes.first, isTrue);
    addTearDown(handle.close);
  });
}
