enum EntryKind { income, expense, transfer }

class Entry {
  final String id;
  final EntryKind kind;
  final int amount;
  final int rialRemainder;
  int get amountInRial => amount * 10 + rialRemainder;
  final String category;
  final String note;
  final DateTime date;
  final String? sourceAccountId;
  final String? destinationAccountId;
  final List<String> memberIds;
  final String? smsId, fiscalYearId;

  const Entry({
    required this.id,
    required this.kind,
    required this.amount,
    this.rialRemainder = 0,
    required this.category,
    required this.note,
    required this.date,
    this.sourceAccountId,
    this.destinationAccountId,
    this.memberIds = const [],
    this.smsId,
    this.fiscalYearId,
  });

  Entry withYear(String? yearId) => Entry(
      id: id,
      kind: kind,
      amount: amount,
      rialRemainder: rialRemainder,
      category: category,
      note: note,
      date: date,
      sourceAccountId: sourceAccountId,
      destinationAccountId: destinationAccountId,
      memberIds: memberIds,
      smsId: smsId,
      fiscalYearId: yearId);

  Map<String, dynamic> toJson() => {
        'id': id,
        'kind': kind.name,
        'amount': amount,
        'rialRemainder': rialRemainder,
        'category': category,
        'note': note,
        'date': date.toIso8601String(),
        'sourceAccountId': sourceAccountId,
        'destinationAccountId': destinationAccountId,
        'memberIds': memberIds,
        'smsId': smsId,
        'fiscalYearId': fiscalYearId,
      };

  factory Entry.fromJson(Map<String, dynamic> json) => Entry(
        id: json['id'] as String,
        kind: EntryKind.values.byName(json['kind'] as String),
        amount: json['amount'] as int,
        rialRemainder: json['rialRemainder'] as int? ?? 0,
        category: json['category'] as String,
        note: json['note'] as String,
        date: DateTime.parse(json['date'] as String),
        sourceAccountId: json['sourceAccountId'] as String?,
        destinationAccountId: json['destinationAccountId'] as String?,
        smsId: json['smsId'] as String?,
        fiscalYearId: json['fiscalYearId'] as String?,
        memberIds: (json['memberIds'] as List?)?.cast<String>() ?? const [],
      );
}
