class FiscalYear {
  final String id, name;
  final DateTime start, end;
  final bool closed, openingsConfirmed;
  final Map<String, int> bankOpeningRial;
  const FiscalYear(
      {required this.id,
      required this.name,
      required this.start,
      required this.end,
      this.closed = false,
      this.openingsConfirmed = false,
      this.bankOpeningRial = const {}});
  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'start': start.toIso8601String(),
        'end': end.toIso8601String(),
        'closed': closed,
        'openingsConfirmed': openingsConfirmed,
        'bankOpeningRial': bankOpeningRial
      };
  factory FiscalYear.fromJson(Map<String, dynamic> j) => FiscalYear(
      id: j['id'] as String,
      name: j['name'] as String,
      start: DateTime.parse(j['start'] as String),
      end: DateTime.parse(j['end'] as String),
      closed: j['closed'] as bool,
      openingsConfirmed: j['openingsConfirmed'] as bool? ?? false,
      bankOpeningRial: (j['bankOpeningRial'] as Map?)
              ?.map((k, v) => MapEntry(k as String, v as int)) ??
          const {});
  FiscalYear close() => FiscalYear(
      id: id,
      name: name,
      start: start,
      end: end,
      closed: true,
      openingsConfirmed: openingsConfirmed,
      bankOpeningRial: bankOpeningRial);
  FiscalYear confirmOpenings(Map<String, int> balances) => FiscalYear(
      id: id,
      name: name,
      start: start,
      end: end,
      closed: closed,
      openingsConfirmed: true,
      bankOpeningRial: balances);
  static DateTime day(DateTime d) => DateTime(d.year, d.month, d.day);
  bool permits(DateTime date, DateTime now) =>
      !closed &&
      openingsConfirmed &&
      day(now).isBefore(day(end)) &&
      !day(date).isBefore(day(start)) &&
      !day(date).isAfter(day(end));
}
