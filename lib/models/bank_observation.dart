class BankObservation {
  final String id, accountId, source;
  final DateTime at;
  final int balanceRial;
  const BankObservation(
      {required this.id,
      required this.accountId,
      required this.at,
      required this.balanceRial,
      required this.source});
  Map<String, dynamic> toJson() => {
        'id': id,
        'accountId': accountId,
        'at': at.toIso8601String(),
        'balanceRial': balanceRial,
        'source': source
      };
  factory BankObservation.fromJson(Map<String, dynamic> j) => BankObservation(
      id: j['id'] as String,
      accountId: j['accountId'] as String,
      at: DateTime.parse(j['at'] as String),
      balanceRial: j['balanceRial'] as int,
      source: j['source'] as String);
}
