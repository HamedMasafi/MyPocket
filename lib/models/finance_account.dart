enum AccountDetailsKind { general, bank, person }

class FinanceAccount {
  final String id;
  final String? parentId;
  final String name;
  final int openingBalance;
  final String icon;
  final bool canPay;
  final bool canReceive;
  final AccountDetailsKind detailsKind;
  final String? bankName;
  final String? branch;
  final String? accountNumber;
  final String? iban;
  final String? cardNumber;
  final String? cardExpiry;
  final String? cvv2;
  final String? firstName;
  final String? lastName;
  final String? phone;

  const FinanceAccount({
    required this.id,
    required this.parentId,
    required this.name,
    this.openingBalance = 0,
    this.icon = 'folder',
    this.canPay = false,
    this.canReceive = false,
    this.detailsKind = AccountDetailsKind.general,
    this.bankName,
    this.branch,
    this.accountNumber,
    this.iban,
    this.cardNumber,
    this.cardExpiry,
    this.cvv2,
    this.firstName,
    this.lastName,
    this.phone,
  });

  bool get isRoot => parentId == null;

  Map<String, dynamic> toJson() => {
        'id': id,
        'parentId': parentId,
        'name': name,
        'openingBalance': openingBalance,
        'icon': icon,
        'canPay': canPay,
        'canReceive': canReceive,
        'detailsKind': detailsKind.name,
        'bankName': bankName,
        'branch': branch,
        'accountNumber': accountNumber,
        'iban': iban,
        'cardNumber': cardNumber,
        'cardExpiry': cardExpiry,
        'cvv2': cvv2,
        'firstName': firstName,
        'lastName': lastName,
        'phone': phone,
      };

  factory FinanceAccount.fromJson(Map<String, dynamic> json) => FinanceAccount(
        id: json['id'] as String,
        parentId: json['parentId'] as String?,
        name: json['name'] as String,
        openingBalance: json['openingBalance'] as int? ?? 0,
        icon: json['icon'] as String? ?? 'folder',
        canPay: json['canPay'] as bool? ?? false,
        canReceive: json['canReceive'] as bool? ?? false,
        detailsKind: AccountDetailsKind.values.firstWhere(
          (kind) => kind.name == json['detailsKind'],
          orElse: () => json['parentId'] == 'bank'
              ? AccountDetailsKind.bank
              : AccountDetailsKind.general,
        ),
        bankName: json['bankName'] as String?,
        branch: json['branch'] as String?,
        accountNumber: json['accountNumber'] as String?,
        iban: json['iban'] as String?,
        cardNumber: json['cardNumber'] as String?,
        cardExpiry: json['cardExpiry'] as String?,
        cvv2: json['cvv2'] as String?,
        firstName: json['firstName'] as String?,
        lastName: json['lastName'] as String?,
        phone: json['phone'] as String?,
      );
}

// These root IDs are stable across app versions.
const accountRoots = [
  FinanceAccount(
      id: 'expense',
      parentId: null,
      name: 'هزینه',
      icon: 'expense',
      canPay: true),
  FinanceAccount(
      id: 'asset',
      parentId: null,
      name: 'دارایی',
      icon: 'wallet',
      canPay: true,
      canReceive: true),
  FinanceAccount(
      id: 'income',
      parentId: null,
      name: 'درآمد',
      icon: 'income',
      canReceive: true),
  FinanceAccount(
      id: 'cash',
      parentId: null,
      name: 'صندوق',
      icon: 'cash',
      canPay: true,
      canReceive: true),
  FinanceAccount(
      id: 'bank',
      parentId: null,
      name: 'بانک',
      icon: 'bank',
      canPay: true,
      canReceive: true),
  FinanceAccount(
      id: 'people',
      parentId: null,
      name: 'اشخاص',
      icon: 'person',
      canPay: true,
      canReceive: true),
  FinanceAccount(
      id: 'wallet',
      parentId: null,
      name: 'کیف پول',
      icon: 'wallet',
      canPay: true,
      canReceive: true),
];

Set<String> accountSubtree(List<FinanceAccount> accounts, String id) {
  final found = <String>{id};
  var changed = true;
  while (changed) {
    changed = false;
    for (final account in accounts) {
      if (found.contains(account.parentId) && found.add(account.id))
        changed = true;
    }
  }
  return found;
}
