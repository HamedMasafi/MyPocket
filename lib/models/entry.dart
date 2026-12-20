enum EntryKind { income, expense }

class Entry {
  final String id;
  final EntryKind kind;
  final int amount;
  final String category;
  final String note;
  final DateTime date;

  const Entry({
    required this.id,
    required this.kind,
    required this.amount,
    required this.category,
    required this.note,
    required this.date,
  });

  Map<String, dynamic> toJson() => {
    'id': id, 'kind': kind.name, 'amount': amount,
    'category': category, 'note': note, 'date': date.toIso8601String(),
  };

  factory Entry.fromJson(Map<String, dynamic> json) => Entry(
    id: json['id'] as String,
    kind: EntryKind.values.byName(json['kind'] as String),
    amount: json['amount'] as int,
    category: json['category'] as String,
    note: json['note'] as String,
    date: DateTime.parse(json['date'] as String),
  );
}
