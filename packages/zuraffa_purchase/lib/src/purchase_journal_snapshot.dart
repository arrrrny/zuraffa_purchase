import 'package:zorphy_annotation/zorphy_annotation.dart';
import 'package:zuraffa_purchase/src/entitlement_document.dart';

part 'purchase_journal_snapshot.zorphy.dart';

@ZorphyValue()
abstract class $PurchaseJournalSnapshot {
  String get userId;
  List<String> get transactionIds;
  EntitlementDocument get document;
}
