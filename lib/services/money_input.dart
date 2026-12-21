String formatToman(int rial) {
  final sign = rial < 0 ? '-' : '';
  final n = rial.abs();
  return '$sign${n ~/ 10}${n % 10 == 0 ? '' : '.${n % 10}'}';
}

// Accepts one decimal digit, keeping amounts exact in rials.
int? parseTomanRial(String text) {
  const fa = '۰۱۲۳۴۵۶۷۸۹', ar = '٠١٢٣٤٥٦٧٨٩';
  var s =
      text.trim().replaceAll(',', '').replaceAll('٬', '').replaceAll('٫', '.');
  for (var i = 0; i < 10; i++) {
    s = s.replaceAll(fa[i], '$i').replaceAll(ar[i], '$i');
  }
  final m = RegExp(r'^(-?)([0-9]+)(?:\.([0-9]))?$').firstMatch(s);
  if (m == null) return null;
  final whole = int.tryParse(m.group(2)!);
  if (whole == null || whole > 900719925474099) return null;
  final value = whole * 10 + (int.tryParse(m.group(3) ?? '') ?? 0);
  return m.group(1) == '-' ? -value : value;
}
