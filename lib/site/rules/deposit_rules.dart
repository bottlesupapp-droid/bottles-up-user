/// How much of a table deposit counts toward the bottle bill. The website's rule, written the same way (its checkout and its booking page use `_shared/depositAllocation.ts`; a test
/// here reads that file, so a change there is noticed here).
///
/// A venue's deposit has terms (`site_venues.deposit_terms`). Until a combination existed the whole deposit was either a credit (BottlesUp's switch `deposit_is_credit` on) or not. A
/// COMBINATION splits the deposit into three shares, in whole percents that add up to 100: a reservation fee and admission (neither counts toward the bottle bill) and a
/// minimum-spend credit (the only share that does). Everything is whole cents.
library;

/// The three shares of a combination deposit, in whole percents.
class DepositParts {
  const DepositParts({required this.reservationFeePct, required this.minimumSpendCreditPct, required this.admissionPct});

  final int reservationFeePct;
  final int minimumSpendCreditPct;
  final int admissionPct;

  @override
  bool operator ==(Object other) => other is DepositParts && other.reservationFeePct == reservationFeePct && other.minimumSpendCreditPct == minimumSpendCreditPct && other.admissionPct == admissionPct;

  @override
  int get hashCode => Object.hash(reservationFeePct, minimumSpendCreditPct, admissionPct);

  @override
  String toString() => 'DepositParts(fee $reservationFeePct%, credit $minimumSpendCreditPct%, admission $admissionPct%)';
}

/// A deposit split into its three shares, in cents.
class DepositSplit {
  const DepositSplit({required this.reservationFeeCents, required this.minimumSpendCreditCents, required this.admissionCents});

  final int reservationFeeCents;
  final int minimumSpendCreditCents;
  final int admissionCents;

  @override
  bool operator ==(Object other) =>
      other is DepositSplit && other.reservationFeeCents == reservationFeeCents && other.minimumSpendCreditCents == minimumSpendCreditCents && other.admissionCents == admissionCents;

  @override
  int get hashCode => Object.hash(reservationFeeCents, minimumSpendCreditCents, admissionCents);

  @override
  String toString() => 'DepositSplit(fee $reservationFeeCents, credit $minimumSpendCreditCents, admission $admissionCents)';
}

// A share is a whole number from 0 to 100 (JSON may give 50 or 50.0: both are whole).
int? _share(Object? v) {
  if (v is! num || !v.isFinite || v != v.truncate() || v < 0 || v > 100) return null;
  return v.toInt();
}

/// The three shares of a combination, read from deposit terms; null when the terms are not a valid combination (they are then treated as any single purpose).
DepositParts? combinationParts(Object? terms) {
  if (terms is! Map) return null;
  if (terms['purpose'] != 'combination') return null;
  final parts = terms['parts'];
  if (parts is! Map) return null;
  final fee = _share(parts['reservation_fee_pct']);
  final credit = _share(parts['minimum_spend_credit_pct']);
  final admission = _share(parts['admission_pct']);
  if (fee == null || credit == null || admission == null || fee + credit + admission != 100) return null;
  return DepositParts(reservationFeePct: fee, minimumSpendCreditPct: credit, admissionPct: admission);
}

/// The deposit split into its three shares. The credit and the admission are rounded DOWN and the reservation fee takes the remainder, so the three always add up to the deposit
/// exactly and the credit is never more than its share.
DepositSplit splitDeposit(int depositCents, DepositParts parts) {
  final deposit = depositCents < 0 ? 0 : depositCents;
  final credit = (deposit * parts.minimumSpendCreditPct) ~/ 100;
  final admission = (deposit * parts.admissionPct) ~/ 100;
  return DepositSplit(minimumSpendCreditCents: credit, admissionCents: admission, reservationFeeCents: deposit - credit - admission);
}

/// How much of the deposit counts toward the bottle bill. [depositIsCredit] is BottlesUp's switch for the venue and still comes first: with it off nothing is credited, whatever the
/// terms say. With it on, a combination credits only its credit share and anything else credits the whole deposit.
int creditedDepositCents({required int depositCents, required bool depositIsCredit, Object? terms}) {
  if (!depositIsCredit) return 0;
  final parts = combinationParts(terms);
  return parts == null ? depositCents : splitDeposit(depositCents, parts).minimumSpendCreditCents;
}
