import 'package:flutter_test/flutter_test.dart';
import 'package:mypocket/models/entry.dart';

void main() {
  test('entry survives JSON round trip', () {
    final entry = Entry(
      id: '1', kind: EntryKind.expense, amount: 12000,
      category: 'غذا', note: '', date: DateTime(2026, 12, 20),
    );
    final restored = Entry.fromJson(entry.toJson());
    expect(restored.id, entry.id);
    expect(restored.kind, entry.kind);
    expect(restored.amount, entry.amount);
    expect(restored.category, entry.category);
    expect(restored.date, entry.date);
  });
}
