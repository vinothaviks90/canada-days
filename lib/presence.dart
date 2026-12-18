/// Physical-presence calculations for Canadian PR & citizenship.
///
/// Rules implemented (IRCC, simplified and documented in-app):
/// - Citizenship: 1,095 days physically present in Canada in the 5 years
///   before the application date. The application date itself is not counted.
/// - Time in Canada as a temporary resident before PR counts as half a day
///   per day, up to a maximum credit of 365 days.
/// - For a trip, the departure day and the return day both count as days
///   in Canada; only the full days in between count as absences.
/// - PR residency obligation: 730 days physically present in Canada in
///   any 5-year period (pre-PR time does not count).
///
/// This is a calculator for information only, not immigration advice.
library;

DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

class Trip {
  final DateTime depart;
  final DateTime returnDate;
  final String destination;
  const Trip(this.depart, this.returnDate, this.destination);

  /// Full days away: days strictly between departure and return.
  int get fullDaysAway {
    final days = dateOnly(returnDate).difference(dateOnly(depart)).inDays - 1;
    return days < 0 ? 0 : days;
  }

  /// The set of full absence dates (depart+1 .. return-1).
  Iterable<DateTime> absenceDates() sync* {
    var d = dateOnly(depart).add(const Duration(days: 1));
    final end = dateOnly(returnDate);
    while (d.isBefore(end)) {
      yield d;
      d = d.add(const Duration(days: 1));
    }
  }
}

class PresenceResult {
  final int citizenshipDays; // includes pre-PR half credit, floored
  final double prePrCredit;
  final int prDaysInWindow;
  final int absenceDaysInWindow;
  final int prObligationDays; // PR days in Canada in last 5 years, no credit
  const PresenceResult({
    required this.citizenshipDays,
    required this.prePrCredit,
    required this.prDaysInWindow,
    required this.absenceDaysInWindow,
    required this.prObligationDays,
  });
  bool get citizenshipEligible => citizenshipDays >= 1095;
  bool get prObligationMet => prObligationDays >= 730;
  int get daysNeededForCitizenship =>
      citizenshipDays >= 1095 ? 0 : 1095 - citizenshipDays;
  int get daysNeededForPr =>
      prObligationDays >= 730 ? 0 : 730 - prObligationDays;

  /// Extra full days the person could spend outside Canada today and
  /// still meet the 1,095-day citizenship count on [asOf].
  int get maxExtraDaysAway => citizenshipDays - 1095;
}

DateTime fiveYearWindowStart(DateTime asOf) {
  final a = dateOnly(asOf);
  return DateTime(a.year - 5, a.month, a.day);
}

PresenceResult calculatePresence({
  required DateTime asOf,
  required DateTime prDate,
  DateTime? prePrStart,
  required List<Trip> trips,
}) {
  final end = dateOnly(asOf); // exclusive
  final start = fiveYearWindowStart(asOf);
  final pr = dateOnly(prDate);

  final absenceSet = <DateTime>{};
  for (final t in trips) {
    for (final d in t.absenceDates()) {
      if (!d.isBefore(start) && d.isBefore(end)) absenceSet.add(d);
    }
  }

  // PR period days inside the window.
  final prStart = pr.isAfter(start) ? pr : start;
  var prDays = 0;
  var prAbsences = 0;
  if (prStart.isBefore(end)) {
    prDays = end.difference(prStart).inDays;
    for (final d in absenceSet) {
      if (!d.isBefore(prStart)) prAbsences++;
    }
  }
  final prPresence = prDays - prAbsences;

  // Pre-PR temporary-resident credit: half a day per day in Canada
  // before PR, inside the window, capped at 365 credited days.
  var credit = 0.0;
  if (prePrStart != null) {
    final preStartRaw = dateOnly(prePrStart);
    final preStart = preStartRaw.isAfter(start) ? preStartRaw : start;
    final preEnd = pr.isBefore(end) ? pr : end;
    if (preStart.isBefore(preEnd)) {
      var preDays = preEnd.difference(preStart).inDays;
      var preAbsences = 0;
      for (final d in absenceSet) {
        if (!d.isBefore(preStart) && d.isBefore(preEnd)) preAbsences++;
      }
      preDays -= preAbsences;
      if (preDays > 0) {
        credit = preDays * 0.5;
        if (credit > 365) credit = 365;
      }
    }
  }

  return PresenceResult(
    citizenshipDays: (prPresence + credit).floor(),
    prePrCredit: credit,
    prDaysInWindow: prPresence,
    absenceDaysInWindow: prAbsences,
    prObligationDays: prPresence,
  );
}

/// Earliest date (searching forward from [from], up to 4 years) on which
/// the citizenship presence reaches 1,095 days. Returns null if not
/// reached within the search horizon. Future trips already entered are
/// honoured because they are in [trips].
DateTime? earliestCitizenshipDate({
  required DateTime from,
  required DateTime prDate,
  DateTime? prePrStart,
  required List<Trip> trips,
}) {
  var candidate = dateOnly(from);
  final horizon = candidate.add(const Duration(days: 1461));
  while (!candidate.isAfter(horizon)) {
    final r = calculatePresence(
      asOf: candidate,
      prDate: prDate,
      prePrStart: prePrStart,
      trips: trips,
    );
    if (r.citizenshipDays >= 1095) return candidate;
    candidate = candidate.add(const Duration(days: 1));
  }
  return null;
}

/// How a planned trip changes things: returns the citizenship day count
/// on [applyDate] if the planned trip is taken, versus if it is not.
({int withoutTrip, int withTrip, int eligibilityShiftDays}) plannedTripImpact({
  required DateTime applyDate,
  required DateTime prDate,
  DateTime? prePrStart,
  required List<Trip> trips,
  required Trip planned,
}) {
  final without = calculatePresence(
    asOf: applyDate,
    prDate: prDate,
    prePrStart: prePrStart,
    trips: trips,
  );
  final withR = calculatePresence(
    asOf: applyDate,
    prDate: prDate,
    prePrStart: prePrStart,
    trips: [...trips, planned],
  );
  // Search from the PR date so a trip before the eligibility date shows
  // its true shift, instead of clamping both dates to the apply date.
  final eWithout = earliestCitizenshipDate(
    from: prDate,
    prDate: prDate,
    prePrStart: prePrStart,
    trips: trips,
  );
  final eWith = earliestCitizenshipDate(
    from: prDate,
    prDate: prDate,
    prePrStart: prePrStart,
    trips: [...trips, planned],
  );
  var shift = 0;
  if (eWithout != null && eWith != null) {
    shift = eWith.difference(eWithout).inDays;
  }
  return (
    withoutTrip: without.citizenshipDays,
    withTrip: withR.citizenshipDays,
    eligibilityShiftDays: shift,
  );
}
