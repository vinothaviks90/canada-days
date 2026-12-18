import 'package:canadadays/presence.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('full days away (IRCC: departure + return days count as in Canada)', () {
    test('same-day return = 0', () {
      expect(Trip(DateTime(2024, 6, 1), DateTime(2024, 6, 1), 'X').fullDaysAway, 0);
    });
    test('next-day return = 0', () {
      expect(Trip(DateTime(2024, 6, 1), DateTime(2024, 6, 2), 'X').fullDaysAway, 0);
    });
    test('Jun 1 to Jun 11 = 9 full days', () {
      expect(Trip(DateTime(2024, 6, 1), DateTime(2024, 6, 11), 'X').fullDaysAway, 9);
    });
  });

  group('citizenship presence', () {
    test('4 full years as PR, no trips = 1461 days', () {
      final r = calculatePresence(
        asOf: DateTime(2026, 1, 1),
        prDate: DateTime(2022, 1, 1),
        trips: const [],
      );
      expect(r.prDaysInWindow, 1461); // 2022,2023,2025 = 365; 2024 = 366
      expect(r.citizenshipDays, 1461);
      expect(r.citizenshipEligible, isTrue);
    });

    test('a 9-full-day trip subtracts exactly 9', () {
      final r = calculatePresence(
        asOf: DateTime(2026, 1, 1),
        prDate: DateTime(2022, 1, 1),
        trips: [Trip(DateTime(2024, 6, 1), DateTime(2024, 6, 11), 'India')],
      );
      expect(r.absenceDaysInWindow, 9);
      expect(r.citizenshipDays, 1461 - 9);
    });

    test('pre-PR time in window credits half days', () {
      // Window starts 2021-01-01. Pre-PR: 2021 full year in Canada = 365
      // days -> 182.5 credit -> total floored.
      final r = calculatePresence(
        asOf: DateTime(2026, 1, 1),
        prDate: DateTime(2022, 1, 1),
        prePrStart: DateTime(2020, 1, 1),
        trips: const [],
      );
      expect(r.prePrCredit, 182.5);
      expect(r.citizenshipDays, 1461 + 182);
    });

    test('pre-PR credit is capped at 365', () {
      final r = calculatePresence(
        asOf: DateTime(2026, 1, 1),
        prDate: DateTime(2025, 1, 1),
        prePrStart: DateTime(2015, 1, 1),
        trips: const [],
      );
      expect(r.prePrCredit, 365);
    });

    test('days before the 5-year window do not count', () {
      final r = calculatePresence(
        asOf: DateTime(2026, 1, 1),
        prDate: DateTime(2015, 1, 1),
        trips: const [],
      );
      // Window 2021-01-01..2026-01-01 = 1826 days (one leap year, 2024).
      expect(r.citizenshipDays, 1826);
    });
  });

  group('PR residency obligation (730 days, no pre-PR credit)', () {
    test('2 years as PR meets it exactly with leap year', () {
      final r = calculatePresence(
        asOf: DateTime(2026, 1, 1),
        prDate: DateTime(2024, 1, 1),
        trips: const [],
      );
      expect(r.prObligationDays, 731);
      expect(r.prObligationMet, isTrue);
      expect(r.citizenshipEligible, isFalse);
    });
  });

  group('earliest eligibility + planned trip', () {
    test('earliest date is when the count first reaches 1095', () {
      final e = earliestCitizenshipDate(
        from: DateTime(2025, 6, 1),
        prDate: DateTime(2023, 6, 1),
        trips: const [],
      );
      expect(e, DateTime(2026, 5, 31));
    });

    test('planned trip shifts eligibility by its full days away', () {
      final impact = plannedTripImpact(
        applyDate: DateTime(2026, 6, 1),
        prDate: DateTime(2023, 6, 1),
        trips: const [],
        planned: Trip(DateTime(2026, 1, 1), DateTime(2026, 1, 21), 'India'),
      );
      // Trip has 19 full days away, all inside the window at apply date.
      expect(impact.withoutTrip - impact.withTrip, 19);
      expect(impact.eligibilityShiftDays, 19);
    });
  });
}
