class FiscalYear {
  final String id;
  final String name;
  final DateTime start, end;
  final bool closed;
  const FiscalYear(
      {required this.id,
      required this.name,
      required this.start,
      required this.end,
      this.closed = false});
  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'start': start.toIso8601String(),
        'end': end.toIso8601String(),
        'closed': closed
      };
  factory FiscalYear.fromJson(Map<String, dynamic> j) => FiscalYear(
      id: j['id'] as String,
      name: j['name'] as String,
      start: DateTime.parse(j['start'] as String),
      end: DateTime.parse(j['end'] as String),
      closed: j['closed'] as bool);
  FiscalYear close() =>
      FiscalYear(id: id, name: name, start: start, end: end, closed: true);
  static DateTime day(DateTime d) => DateTime(d.year, d.month, d.day);
  bool permits(DateTime date, DateTime now) =>
      !closed &&
      day(now).isBefore(day(end)) &&
      !day(date).isBefore(day(start)) &&
      !day(date).isAfter(day(end));
}
