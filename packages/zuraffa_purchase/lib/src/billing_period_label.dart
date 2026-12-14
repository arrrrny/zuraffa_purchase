/// The ISO-8601 label of a billing [period] — `P1M` for a month, `P1Y` for a
/// year, `P7D` otherwise.
///
/// The store adapter and the subscription store derive the same label for the
/// same period, so it lives here once.
String billingPeriodLabel(Duration period) {
  final days = period.inDays;
  // Compare the quotient against the day count instead of testing the
  // remainder: a remainder test is invariant under a negated divisor
  // (Dart's `%` is Euclidean), so it leaves an equivalent mutant.
  final years = days ~/ 365;
  if (days > 0 && years * 365 == days) return 'P${years}Y';
  final months = days ~/ 31;
  if (days > 0 && months * 31 == days) return 'P${months}M';
  return 'P${days}D';
}
