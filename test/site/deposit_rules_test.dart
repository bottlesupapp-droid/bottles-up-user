import 'package:bottles_up_user/site/rules/deposit_rules.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_website.dart';
import '../support/website_files.dart';

void main() {
  group('combinationParts', () {
    test('reads the three shares of a valid combination', () {
      expect(combinationParts(combinationTerms(30, 50, 20)), const DepositParts(reservationFeePct: 30, minimumSpendCreditPct: 50, admissionPct: 20));
    });

    test('anything that is not a valid combination is null: no terms, other purposes, shares that do not add to 100, shares out of range, shares that are not whole numbers', () {
      for (final terms in <Object?>[
        null,
        'x',
        42,
        <String, Object?>{},
        {'purpose': 'reservation_fee'},
        {'purpose': 'admission'},
        {'purpose': 'minimum_spend_credit'},
        {'purpose': 'combination'},
        {'purpose': 'combination', 'parts': 'x'},
        combinationTerms(30, 50, 19),
        combinationTerms(30, 50, 21),
        combinationTerms(-10, 60, 50),
        combinationTerms(101, 0, 0),
        {
          'purpose': 'combination',
          'parts': {'reservation_fee_pct': 33.5, 'minimum_spend_credit_pct': 33.5, 'admission_pct': 33}
        },
        {
          'purpose': 'combination',
          'parts': {'reservation_fee_pct': '30', 'minimum_spend_credit_pct': 50, 'admission_pct': 20}
        },
        // 30.9 + 50 + 20 would add up to 100 if the fraction were cut off, which is not what the website does.
        {
          'purpose': 'combination',
          'parts': {'reservation_fee_pct': 30.9, 'minimum_spend_credit_pct': 50, 'admission_pct': 20}
        },
        {
          'purpose': 'combination',
          'parts': {'reservation_fee_pct': 30, 'minimum_spend_credit_pct': 50}
        },
      ]) {
        expect(combinationParts(terms), isNull, reason: '$terms');
      }
    });

    test('a share written as 50.0 is whole, as in the website (JSON does not tell 50 from 50.0)', () {
      expect(
          combinationParts({
            'purpose': 'combination',
            'parts': {'reservation_fee_pct': 30.0, 'minimum_spend_credit_pct': 50.0, 'admission_pct': 20.0}
          }),
          const DepositParts(reservationFeePct: 30, minimumSpendCreditPct: 50, admissionPct: 20));
    });

    test('all of it can be one share', () {
      expect(combinationParts(combinationTerms(0, 100, 0))?.minimumSpendCreditPct, 100);
      expect(combinationParts(combinationTerms(100, 0, 0))?.reservationFeePct, 100);
    });
  });

  group('splitDeposit', () {
    test('rounds the credit and the admission down and gives the reservation fee the remainder, so the three add up to the deposit (the website\'s own worked example)', () {
      expect(splitDeposit(10001, const DepositParts(reservationFeePct: 33, minimumSpendCreditPct: 33, admissionPct: 34)),
          const DepositSplit(reservationFeeCents: 3301, minimumSpendCreditCents: 3300, admissionCents: 3400));
    });

    test('always adds up to the deposit, whatever the shares', () {
      for (final deposit in [0, 1, 99, 100, 10001, 20000, 123457, 3000000]) {
        for (final credit in [0, 1, 33, 50, 99, 100]) {
          for (final admission in [0, 20, 100 - credit]) {
            if (credit + admission > 100) continue;
            final p = DepositParts(reservationFeePct: 100 - credit - admission, minimumSpendCreditPct: credit, admissionPct: admission);
            final s = splitDeposit(deposit, p);
            expect(s.reservationFeeCents + s.minimumSpendCreditCents + s.admissionCents, deposit, reason: '$deposit $p');
            expect(s.minimumSpendCreditCents, lessThanOrEqualTo((deposit * credit) / 100), reason: 'never more than its share');
          }
        }
      }
    });

    test('a negative deposit is nothing', () {
      expect(splitDeposit(-5, const DepositParts(reservationFeePct: 0, minimumSpendCreditPct: 100, admissionPct: 0)),
          const DepositSplit(reservationFeeCents: 0, minimumSpendCreditCents: 0, admissionCents: 0));
    });
  });

  group('creditedDepositCents (the website\'s examples worked by hand)', () {
    test('a combination credits its credit share', () {
      expect(creditedDepositCents(depositCents: 20000, depositIsCredit: true, terms: combinationTerms(30, 50, 20)), 10000);
    });

    test('any other purpose, or no terms at all, credits the whole deposit', () {
      expect(creditedDepositCents(depositCents: 20000, depositIsCredit: true, terms: {'purpose': 'minimum_spend_credit'}), 20000);
      expect(creditedDepositCents(depositCents: 20000, depositIsCredit: true), 20000);
      expect(creditedDepositCents(depositCents: 20000, depositIsCredit: true, terms: combinationTerms(30, 50, 19)), 20000, reason: 'not a valid combination');
    });

    test('BottlesUp\'s switch comes first: with it off nothing is credited, whatever the terms say', () {
      expect(creditedDepositCents(depositCents: 20000, depositIsCredit: false, terms: combinationTerms(30, 50, 20)), 0);
      expect(creditedDepositCents(depositCents: 20000, depositIsCredit: false), 0);
    });
  });

  // The website decides what is charged and what is due at the club; the app only previews it. These read the website's file (skipped when it is not checked out beside the app), so
  // a change to the rule there is noticed here and the port above is brought into step.
  group('agrees with the website\'s _shared/depositAllocation.ts', () {
    final skip = websiteIsHere ? null : websiteMissing;

    test('the same shares, the same rounding, the same order of the switch and the terms', () {
      final ts = readFunctionFile('_shared/depositAllocation.ts');
      expect(ts, contains("t.purpose !== 'combination'"));
      expect(ts, contains('p.reservation_fee_pct'));
      expect(ts, contains('p.minimum_spend_credit_pct'));
      expect(ts, contains('p.admission_pct'));
      expect(ts, contains('fee + credit + admission !== 100'));
      expect(ts, contains("typeof v === 'number' && Number.isInteger(v) && v >= 0 && v <= 100"));
      expect(ts, contains('Math.floor((deposit * parts.minimumSpendCreditPct) / 100)'));
      expect(ts, contains('Math.floor((deposit * parts.admissionPct) / 100)'));
      expect(ts, contains('reservationFeeCents: deposit - minimumSpendCreditCents - admissionCents'));
      expect(ts, contains('if (!opts.depositIsCredit) return 0;'));
      expect(ts, contains('return parts ? splitDeposit(opts.depositCents, parts).minimumSpendCreditCents : opts.depositCents;'));
    }, skip: skip);
  });
}
