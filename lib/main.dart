import 'package:flutter/material.dart';
import 'presence.dart';

void main() => runApp(const CanadaDaysApp());

const kDisclaimer =
    'Calculator and information only — not immigration advice. Always verify '
    'your numbers with IRCC\'s official physical presence calculator before '
    'you apply. Prototype v0.1: data is kept in memory only and is lost when '
    'the app closes.';

String fmt(DateTime? d) {
  if (d == null) return 'Not set';
  const months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
  ];
  return '${months[d.month - 1]} ${d.day}, ${d.year}';
}

class Member {
  String name;
  String relation;
  bool isMinor;
  DateTime prDate;
  DateTime? prePrStart;
  int taxYearsFiled;
  String languageProof;
  DateTime? passportExpiry;
  DateTime? prCardExpiry;
  List<Trip> trips;
  bool sample;

  Member({
    required this.name,
    required this.relation,
    required this.isMinor,
    required this.prDate,
    this.prePrStart,
    this.taxYearsFiled = 0,
    this.languageProof = 'None',
    this.passportExpiry,
    this.prCardExpiry,
    List<Trip>? trips,
    this.sample = false,
  }) : trips = trips ?? [];

  PresenceResult presence(DateTime asOf) => calculatePresence(
        asOf: asOf,
        prDate: prDate,
        prePrStart: prePrStart,
        trips: trips,
      );

  DateTime? earliest(DateTime asOf) => earliestCitizenshipDate(
        from: asOf,
        prDate: prDate,
        prePrStart: prePrStart,
        trips: trips,
      );
}

class CanadaDaysApp extends StatelessWidget {
  const CanadaDaysApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'CanadaDays',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFFD80621)),
        useMaterial3: true,
      ),
      home: const HomePage(),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final List<Member> members = [];
  DateTime get today => dateOnly(DateTime.now());

  void _loadSample() {
    setState(() {
      members.removeWhere((m) => m.sample);
      members.addAll([
        Member(
          name: 'Arun Kumar (Sample)',
          relation: 'Self',
          isMinor: false,
          prDate: DateTime(2022, 3, 15),
          prePrStart: DateTime(2019, 9, 1),
          taxYearsFiled: 4,
          languageProof: 'IELTS or CELPIP (from PR)',
          passportExpiry: DateTime(2028, 5, 20),
          prCardExpiry: DateTime(2027, 3, 31),
          sample: true,
          trips: [
            Trip(DateTime(2023, 12, 20), DateTime(2024, 1, 10), 'India'),
            Trip(DateTime(2025, 6, 1), DateTime(2025, 6, 15), 'India'),
          ],
        ),
        Member(
          name: 'Priya Kumar (Sample)',
          relation: 'Spouse',
          isMinor: false,
          prDate: DateTime(2023, 8, 1),
          taxYearsFiled: 2,
          languageProof: 'None',
          passportExpiry: DateTime(2029, 1, 15),
          prCardExpiry: DateTime(2028, 8, 31),
          sample: true,
          trips: [
            Trip(DateTime(2024, 12, 15), DateTime(2025, 1, 20), 'India'),
          ],
        ),
        Member(
          name: 'Child Kumar (Sample)',
          relation: 'Child',
          isMinor: true,
          prDate: DateTime(2022, 3, 15),
          passportExpiry: DateTime(2027, 9, 1),
          prCardExpiry: DateTime(2027, 3, 31),
          sample: true,
        ),
      ]);
    });
  }

  Future<void> _addMember() async {
    final m = await Navigator.push<Member>(
      context,
      MaterialPageRoute(builder: (_) => const MemberEditPage()),
    );
    if (m != null) setState(() => members.add(m));
  }

  Widget _familyCard() {
    final adults = members.where((m) => !m.isMinor).toList();
    if (adults.isEmpty) return const SizedBox.shrink();
    DateTime? latest;
    var allEligibleNow = true;
    for (final a in adults) {
      final e = a.earliest(today) ?? today;
      if (a.presence(today).citizenshipDays < 1095) allEligibleNow = false;
      if (latest == null || e.isAfter(latest)) latest = e;
    }
    return Card(
      color: const Color(0xFFFFF3E0),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Family apply plan',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            if (allEligibleNow)
              const Text('All adults are presence-eligible today. '
                  'Check tax, language and documents for each member before '
                  'filing as a group.')
            else
              Text('If you apply as one group, the family date is set by '
                  'the last adult: ${fmt(latest)}. Applying separately can '
                  'let eligible members file earlier — many families apply '
                  'ready-members first, spouse later.'),
          ],
        ),
      ),
    );
  }

  Widget _memberCard(Member m) {
    final r = m.presence(today);
    final e = m.earliest(today);
    final pct = (r.citizenshipDays / 1095).clamp(0.0, 1.0).toDouble();
    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.all(12),
        title: Text(m.name,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${m.relation} - PR since ${fmt(m.prDate)}'),
            const SizedBox(height: 6),
            if (m.isMinor)
              const Text('Minor — the adult 1,095-day rule does not apply '
                  'when applying with a parent. See checklist inside.')
            else ...[
              LinearProgressIndicator(value: pct),
              const SizedBox(height: 4),
              Text('Citizenship: ${r.citizenshipDays} / 1,095 days'
                  '${r.citizenshipEligible ? ' — ELIGIBLE' : ' — ${r.daysNeededForCitizenship} days to go'}'),
              Text('PR obligation: ${r.prObligationDays} / 730 days'
                  '${r.prObligationMet ? ' — met' : ''}'),
              Text(r.citizenshipEligible
                  ? 'Earliest apply date: already reached'
                  : 'Earliest apply date: ${fmt(e)}'),
            ],
          ],
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: () async {
          await Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => MemberDetailPage(member: m)),
          );
          setState(() {});
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('CanadaDays — Family Journey'),
        backgroundColor: const Color(0xFFD80621),
        foregroundColor: Colors.white,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Card(
            child: Padding(
              padding: EdgeInsets.all(12),
              child: Text(kDisclaimer, style: TextStyle(fontSize: 12)),
            ),
          ),
          const SizedBox(height: 8),
          _familyCard(),
          const SizedBox(height: 8),
          const Text('Family members',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          if (members.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text('No members yet. Add your first family member, '
                    'or load the sample family to see how the app works. '
                    'Sample data is fictional and labelled Sample.'),
              ),
            ),
          for (final m in members) _memberCard(m),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _addMember,
            icon: const Icon(Icons.person_add),
            label: const Text('Add family member'),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _loadSample,
            icon: const Icon(Icons.science),
            label: const Text('Load sample family (demo)'),
          ),
          if (members.any((m) => m.sample))
            TextButton(
              onPressed: () =>
                  setState(() => members.removeWhere((m) => m.sample)),
              child: const Text('Clear sample data'),
            ),
        ],
      ),
    );
  }
}

// ---------------- Member detail ----------------

class MemberDetailPage extends StatefulWidget {
  final Member member;
  const MemberDetailPage({super.key, required this.member});
  @override
  State<MemberDetailPage> createState() => _MemberDetailPageState();
}

class _MemberDetailPageState extends State<MemberDetailPage> {
  Member get m => widget.member;
  DateTime get today => dateOnly(DateTime.now());

  DateTime? _planDepart;
  DateTime? _planReturn;
  final _planDest = TextEditingController(text: 'India');
  String _planResult = '';

  Future<DateTime?> _pick(DateTime? initial) => showDatePicker(
        context: context,
        initialDate: initial ?? today,
        firstDate: DateTime(2000),
        lastDate: DateTime(2035),
      );

  Widget _docRow(String label, DateTime? expiry) {
    if (expiry == null) {
      return ListTile(
          title: Text(label), subtitle: const Text('Expiry not set'));
    }
    final days = dateOnly(expiry).difference(today).inDays;
    final color = days < 0
        ? Colors.red
        : days < 180
            ? Colors.orange
            : Colors.green;
    final status = days < 0
        ? 'EXPIRED ${-days} days ago'
        : '$days days left';
    return ListTile(
      title: Text(label),
      subtitle: Text('Expires ${fmt(expiry)}'),
      trailing: Chip(
        label: Text(status, style: const TextStyle(color: Colors.white)),
        backgroundColor: color,
      ),
    );
  }

  Widget _check(String label, bool ok, String hint) {
    return ListTile(
      leading: Icon(ok ? Icons.check_circle : Icons.cancel,
          color: ok ? Colors.green : Colors.red),
      title: Text(label),
      subtitle: Text(hint),
    );
  }

  void _calcPlan() {
    if (_planDepart == null || _planReturn == null) {
      setState(() => _planResult = 'Pick departure and return dates first.');
      return;
    }
    final planned = Trip(_planDepart!, _planReturn!, _planDest.text);
    final impact = plannedTripImpact(
      applyDate: today,
      prDate: m.prDate,
      prePrStart: m.prePrStart,
      trips: m.trips,
      planned: planned,
    );
    final r = m.presence(today);
    setState(() {
      _planResult = 'This trip has ${planned.fullDaysAway} full days away.\n'
          'Citizenship days on ${fmt(today)}: ${impact.withoutTrip} without '
          'the trip, ${impact.withTrip} with it.\n'
          '${r.maxExtraDaysAway >= 0 ? 'You could be away ${r.maxExtraDaysAway} more full days today and still meet 1,095.' : 'You still need ${-r.maxExtraDaysAway} more days in Canada before any extra trip keeps eligibility.'}\n'
          'Eligibility date shifts by ${impact.eligibilityShiftDays} days if you take this trip.';
    });
  }

  String _reportText() {
    final r = m.presence(today);
    final e = m.earliest(today);
    final b = StringBuffer();
    b.writeln('CANADADAYS PRESENCE REPORT (prototype — verify with IRCC)');
    b.writeln('Member: ${m.name} (${m.relation})');
    b.writeln('PR date: ${fmt(m.prDate)}');
    if (m.prePrStart != null) {
      b.writeln('In Canada before PR from: ${fmt(m.prePrStart)} '
          '(half-day credit ${r.prePrCredit}, capped at 365)');
    }
    b.writeln('As of: ${fmt(today)}');
    b.writeln('Citizenship presence: ${r.citizenshipDays} / 1,095 days');
    b.writeln('PR obligation presence: ${r.prObligationDays} / 730 days');
    b.writeln('Full absence days in window: ${r.absenceDaysInWindow}');
    b.writeln(r.citizenshipEligible
        ? 'Earliest citizenship apply date: already reached'
        : 'Earliest citizenship apply date: ${fmt(e)}');
    b.writeln('Tax years filed: ${m.taxYearsFiled} of last 5 (need 3)');
    b.writeln('Language proof: ${m.languageProof}');
    b.writeln('');
    b.writeln('TRIPS (departure and return days count as in Canada):');
    if (m.trips.isEmpty) b.writeln('  None recorded');
    for (final t in m.trips) {
      b.writeln('  ${fmt(t.depart)} to ${fmt(t.returnDate)} — '
          '${t.destination} — ${t.fullDaysAway} full days away');
    }
    b.writeln('');
    b.writeln(kDisclaimer);
    return b.toString();
  }

  @override
  Widget build(BuildContext context) {
    final r = m.presence(today);
    return Scaffold(
      appBar: AppBar(
        title: Text(m.name),
        backgroundColor: const Color(0xFFD80621),
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.edit),
            onPressed: () async {
              final edited = await Navigator.push<Member>(
                context,
                MaterialPageRoute(
                    builder: (_) => MemberEditPage(existing: m)),
              );
              if (edited != null) setState(() {});
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Presence today',
                      style:
                          TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  if (m.isMinor)
                    const Text('Minor member: the adult 1,095-day presence '
                        'rule does not apply when a minor applies with a '
                        'parent. Counts below are shown for record only.')
                  else ...[
                    Text('Citizenship: ${r.citizenshipDays} / 1,095 days '
                        '(${r.citizenshipEligible ? 'ELIGIBLE' : '${r.daysNeededForCitizenship} to go'})'),
                    Text('PR obligation: ${r.prObligationDays} / 730 days '
                        '(${r.prObligationMet ? 'met' : '${r.daysNeededForPr} to go'})'),
                    Text('Pre-PR credit: ${r.prePrCredit} days'),
                    Text('Full absence days (last 5 years): '
                        '${r.absenceDaysInWindow}'),
                    Text(r.citizenshipEligible
                        ? 'Earliest apply date: already reached'
                        : 'Earliest apply date: ${fmt(m.earliest(today))}'),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          const Text('Trips outside Canada',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          if (m.trips.isEmpty)
            const Text('No trips recorded. Departure and return days count '
                'as days in Canada; only full days between them are away.'),
          for (final t in m.trips)
            ListTile(
              title: Text('${fmt(t.depart)} → ${fmt(t.returnDate)}'),
              subtitle:
                  Text('${t.destination} — ${t.fullDaysAway} full days away'),
              trailing: IconButton(
                icon: const Icon(Icons.delete_outline),
                onPressed: () => setState(() => m.trips.remove(t)),
              ),
            ),
          OutlinedButton.icon(
            onPressed: () async {
              final t = await Navigator.push<Trip>(
                context,
                MaterialPageRoute(builder: (_) => const TripAddPage()),
              );
              if (t != null) setState(() => m.trips.add(t));
            },
            icon: const Icon(Icons.flight_takeoff),
            label: const Text('Add trip'),
          ),
          const SizedBox(height: 16),
          const Text('Safe-to-Travel: plan a trip',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          Row(children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () async {
                  final d = await _pick(_planDepart);
                  if (d != null) setState(() => _planDepart = d);
                },
                child: Text('Leave: ${fmt(_planDepart)}'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton(
                onPressed: () async {
                  final d = await _pick(_planReturn);
                  if (d != null) setState(() => _planReturn = d);
                },
                child: Text('Return: ${fmt(_planReturn)}'),
              ),
            ),
          ]),
          TextField(
            controller: _planDest,
            decoration: const InputDecoration(labelText: 'Destination'),
          ),
          const SizedBox(height: 8),
          FilledButton(
              onPressed: _calcPlan,
              child: const Text('What does this trip do to my date?')),
          if (_planResult.isNotEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Text(_planResult),
              ),
            ),
          const SizedBox(height: 16),
          const Text('Readiness checklist',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          _check('Physical presence (citizenship)',
              m.isMinor || r.citizenshipEligible,
              m.isMinor
                  ? 'Not required for a minor applying with a parent'
                  : '${r.citizenshipDays} / 1,095 days'),
          _check('PR residency obligation', r.prObligationMet,
              '${r.prObligationDays} / 730 days in last 5 years'),
          _check('Tax filed 3 of last 5 years', m.isMinor || m.taxYearsFiled >= 3,
              m.isMinor
                  ? 'Not required for minors'
                  : '${m.taxYearsFiled} years filed'),
          _check('Language proof (age 18–54)', m.isMinor || m.languageProof != 'None',
              m.languageProof),
          const SizedBox(height: 8),
          const Text('Documents',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          _docRow('Passport', m.passportExpiry),
          _docRow('PR card', m.prCardExpiry),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => Scaffold(
                    appBar: AppBar(title: const Text('Presence report')),
                    body: Padding(
                      padding: const EdgeInsets.all(16),
                      child: SingleChildScrollView(
                          child: SelectableText(_reportText())),
                    ),
                  ),
                ),
              );
            },
            icon: const Icon(Icons.description),
            label: const Text('View presence report (text)'),
          ),
          const SizedBox(height: 8),
          const Text(kDisclaimer, style: TextStyle(fontSize: 12)),
        ],
      ),
    );
  }
}

// ---------------- Add trip ----------------

class TripAddPage extends StatefulWidget {
  const TripAddPage({super.key});
  @override
  State<TripAddPage> createState() => _TripAddPageState();
}

class _TripAddPageState extends State<TripAddPage> {
  DateTime? _depart;
  DateTime? _return;
  final _dest = TextEditingController();

  Future<DateTime?> _pick(DateTime? initial) => showDatePicker(
        context: context,
        initialDate: initial ?? DateTime.now(),
        firstDate: DateTime(2000),
        lastDate: DateTime(2035),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Add trip')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            OutlinedButton(
              onPressed: () async {
                final d = await _pick(_depart);
                if (d != null) setState(() => _depart = d);
              },
              child: Text('Departure: ${fmt(_depart)}'),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: () async {
                final d = await _pick(_return);
                if (d != null) setState(() => _return = d);
              },
              child: Text('Return: ${fmt(_return)}'),
            ),
            TextField(
              controller: _dest,
              decoration: const InputDecoration(labelText: 'Destination'),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () {
                if (_depart == null || _return == null) return;
                if (_return!.isBefore(_depart!)) return;
                Navigator.pop(
                  context,
                  Trip(_depart!, _return!,
                      _dest.text.isEmpty ? 'Trip' : _dest.text),
                );
              },
              child: const Text('Save trip'),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------- Add / edit member ----------------

class MemberEditPage extends StatefulWidget {
  final Member? existing;
  const MemberEditPage({super.key, this.existing});
  @override
  State<MemberEditPage> createState() => _MemberEditPageState();
}

class _MemberEditPageState extends State<MemberEditPage> {
  late final TextEditingController _name;
  String _relation = 'Self';
  bool _isMinor = false;
  DateTime? _prDate;
  DateTime? _prePrStart;
  int _taxYears = 0;
  String _language = 'None';
  DateTime? _passportExpiry;
  DateTime? _prCardExpiry;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _name = TextEditingController(text: e?.name ?? '');
    if (e != null) {
      _relation = e.relation;
      _isMinor = e.isMinor;
      _prDate = e.prDate;
      _prePrStart = e.prePrStart;
      _taxYears = e.taxYearsFiled;
      _language = e.languageProof;
      _passportExpiry = e.passportExpiry;
      _prCardExpiry = e.prCardExpiry;
    }
  }

  Future<DateTime?> _pick(DateTime? initial) => showDatePicker(
        context: context,
        initialDate: initial ?? DateTime.now(),
        firstDate: DateTime(1990),
        lastDate: DateTime(2040),
      );

  Widget _dateBtn(String label, DateTime? value, ValueChanged<DateTime?> set) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(children: [
        Expanded(child: Text('$label: ${fmt(value)}')),
        TextButton(
          onPressed: () async {
            final d = await _pick(value);
            if (d != null) setState(() => set(d));
          },
          child: const Text('Pick'),
        ),
        if (value != null)
          TextButton(
            onPressed: () => setState(() => set(null)),
            child: const Text('Clear'),
          ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
          title: Text(widget.existing == null ? 'Add member' : 'Edit member')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _name,
            decoration: const InputDecoration(labelText: 'Full name'),
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            value: _relation,
            decoration: const InputDecoration(labelText: 'Relation'),
            items: const ['Self', 'Spouse', 'Child', 'Parent', 'Other']
                .map((r) => DropdownMenuItem(value: r, child: Text(r)))
                .toList(),
            onChanged: (v) => setState(() => _relation = v ?? 'Self'),
          ),
          SwitchListTile(
            title: const Text('Minor (under 18)'),
            value: _isMinor,
            onChanged: (v) => setState(() => _isMinor = v),
          ),
          _dateBtn('PR landing date', _prDate, (d) => _prDate = d),
          _dateBtn('In Canada before PR from (optional)', _prePrStart,
              (d) => _prePrStart = d),
          const SizedBox(height: 8),
          Row(children: [
            const Expanded(child: Text('Tax years filed (of last 5)')),
            IconButton(
              onPressed: () =>
                  setState(() => _taxYears = (_taxYears - 1).clamp(0, 5)),
              icon: const Icon(Icons.remove_circle_outline),
            ),
            Text('$_taxYears', style: const TextStyle(fontSize: 18)),
            IconButton(
              onPressed: () =>
                  setState(() => _taxYears = (_taxYears + 1).clamp(0, 5)),
              icon: const Icon(Icons.add_circle_outline),
            ),
          ]),
          DropdownButtonFormField<String>(
            value: _language,
            decoration: const InputDecoration(labelText: 'Language proof'),
            items: const [
              'None',
              'IELTS or CELPIP (from PR)',
              'Canadian diploma / degree',
              'Other'
            ]
                .map((r) => DropdownMenuItem(value: r, child: Text(r)))
                .toList(),
            onChanged: (v) => setState(() => _language = v ?? 'None'),
          ),
          _dateBtn('Passport expiry', _passportExpiry,
              (d) => _passportExpiry = d),
          _dateBtn('PR card expiry', _prCardExpiry, (d) => _prCardExpiry = d),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () {
              if (_name.text.trim().isEmpty || _prDate == null) return;
              final e = widget.existing;
              if (e != null) {
                e.name = _name.text.trim();
                e.relation = _relation;
                e.isMinor = _isMinor;
                e.prDate = _prDate!;
                e.prePrStart = _prePrStart;
                e.taxYearsFiled = _taxYears;
                e.languageProof = _language;
                e.passportExpiry = _passportExpiry;
                e.prCardExpiry = _prCardExpiry;
                Navigator.pop(context, e);
              } else {
                Navigator.pop(
                  context,
                  Member(
                    name: _name.text.trim(),
                    relation: _relation,
                    isMinor: _isMinor,
                    prDate: _prDate!,
                    prePrStart: _prePrStart,
                    taxYearsFiled: _taxYears,
                    languageProof: _language,
                    passportExpiry: _passportExpiry,
                    prCardExpiry: _prCardExpiry,
                  ),
                );
              }
            },
            child: const Text('Save member'),
          ),
        ],
      ),
    );
  }
}
