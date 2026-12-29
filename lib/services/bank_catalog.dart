import 'sms_bank_catalog.dart';

const bankCatalog = <String, String>{
  'blu': 'بلوبانک',
  'melli': 'ملی',
  'mellat': 'ملت',
  'pasargad': 'پاسارگاد',
  'saderat': 'صادرات',
  'tejarat': 'تجارت',
  'mehr': 'قرض الحسنه مهرایران',
  'khavarmiane': 'خاورمیانه',
  'resalat': 'قرض الحسنه رسالت',
  'parsian': 'پارسیان',
  'saman': 'سامان',
  'maskan': 'مسکن',
  'sepah': 'سپه',
  'keshavarzi': 'کشاورزی',
  'pod': 'سرزمین هوشمند پاد',
  'eghtesadnovin': 'اقتصاد نوین',
  'gardeshgari': 'گردشگری',
  'fardabank': 'فردا',
  'postbank': 'پست بانک',
  'refah': 'رفاه',
  'karafarin': 'کارآفرین',
  'shahr': 'شهر',
  'sina': 'سینا',
  'tosee': 'توسعه',
  'sanatomadan': 'صنعت و معدن'
};

String? bankLogoKey(String? name) {
  if (name == null || name.trim().isEmpty) return null;
  String normalized(String s) => s
      .replaceAll('ي', 'ی')
      .replaceAll('ك', 'ک')
      .replaceAll(RegExp(r'[\\s‌_-]'), '')
      .replaceAll('بانک', '')
      .trim();
  final n = normalized(name);
  if (n.isEmpty) return null;
  for (final entry in bankCatalog.entries) {
    final candidate = normalized(entry.value);
    if (n == candidate || n.contains(candidate) || candidate.contains(n))
      return entry.key;
  }
  if (n.contains('مهرایران') || n == 'مهر') return 'mehr';
  return null;
}

String bankImageKey(String? bankName) {
  if (bankName == null || bankName.isEmpty) return 'mellat';
  final lower = bankName.toLowerCase().replaceAll('بانک', '').trim();
  // Direct filename match first - look up by catalog value
  for (final entry in bankCatalog.entries) {
    final candidate = entry.value.toString().toLowerCase();
    if (candidate == lower || lower.contains(candidate) || candidate.contains(lower)) {
      // Return the catalog key which maps to assets/cards/KEY.png
      return entry.key;
    }
  }
  // Fallback: try direct name mapping
  return 'mellat';
}

String smsCatalogKey(String id) => id == 'khavar' ? 'khavarmiane' : id;
String? smsSenderHint(String sender, Iterable<String> ids) {
  final logo = bankLogoKey(sender);
  final lower = sender.toLowerCase();
  for (final id in ids) {
    if (smsCatalogKey(id) == logo || lower == id.toLowerCase()) return id;
  }
  return null;
}

String? bankIdForSms(String? name) {
  if (name == null) return null;
  String normalize(String value) => value
      .replaceAll('ي', 'ی')
      .replaceAll('ك', 'ک')
      .replaceAll(RegExp(r'[\s‌()_-]'), '')
      .replaceAll('بانک', '')
      .replaceAll('موسسه', '')
      .trim();
  final key = normalize(name);
  if (key.isEmpty) return null;
  for (final item in smsBankNames.entries) {
    if (normalize(item.value) == key) return item.key;
  }
  final logo = bankLogoKey(name);
  if (logo == 'khavarmiane') return 'khavar';
  return logo != null && smsBankNames.containsKey(logo) ? logo : null;
}
