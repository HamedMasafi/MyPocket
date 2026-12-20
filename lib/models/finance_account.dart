class FinanceAccount {
  final String id;
  final String? parentId;
  final String name;
  final int openingBalance;
  final String icon;
  final bool canPay;
  final bool canReceive;

  const FinanceAccount({
    required this.id,
    required this.parentId,
    required this.name,
    this.openingBalance = 0,
    this.icon = 'folder',
    this.canPay = false,
    this.canReceive = false,
  });

  bool get isRoot => parentId == null;

  Map<String, dynamic> toJson() => {
    'id': id, 'parentId': parentId, 'name': name,
    'openingBalance': openingBalance, 'icon': icon,
    'canPay': canPay, 'canReceive': canReceive,
  };

  factory FinanceAccount.fromJson(Map<String, dynamic> json) => FinanceAccount(
    id: json['id'] as String,
    parentId: json['parentId'] as String?,
    name: json['name'] as String,
    openingBalance: json['openingBalance'] as int? ?? 0,
    icon: json['icon'] as String? ?? 'folder',
    canPay: json['canPay'] as bool? ?? false,
    canReceive: json['canReceive'] as bool? ?? false,
  );
}

// These root IDs are stable across app versions.
const accountRoots = [
  FinanceAccount(id: 'expense', parentId: null, name: 'هزینه', icon: 'expense', canPay: true),
  FinanceAccount(id: 'income', parentId: null, name: 'درآمد', icon: 'income', canReceive: true),
  FinanceAccount(id: 'cash', parentId: null, name: 'صندوق', icon: 'cash', canPay: true, canReceive: true),
  FinanceAccount(id: 'bank', parentId: null, name: 'بانک', icon: 'bank', canPay: true, canReceive: true),
  FinanceAccount(id: 'wallet', parentId: null, name: 'کیف پول', icon: 'wallet', canPay: true, canReceive: true),
];

Set<String> accountSubtree(List<FinanceAccount> accounts, String id) {
  final found = <String>{id};
  var changed = true;
  while (changed) {
    changed = false;
    for (final account in accounts) {
      if (found.contains(account.parentId) && found.add(account.id)) changed = true;
    }
  }
  return found;
}
