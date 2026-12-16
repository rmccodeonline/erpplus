/// تنسيق الأرقام والمبالغ
String formatMoney(num v, {int decimals = 0}) {
  final neg = v < 0;
  final fixed = v.abs().toStringAsFixed(decimals);
  final parts = fixed.split('.');
  final intPart = parts[0];
  final buf = StringBuffer();
  for (var i = 0; i < intPart.length; i++) {
    if (i > 0 && (intPart.length - i) % 3 == 0) buf.write(',');
    buf.write(intPart[i]);
  }
  final res = parts.length > 1 ? '$buf.${parts[1]}' : buf.toString();
  return neg ? '-$res' : res;
}

String two(int n) => n.toString().padLeft(2, '0');

String formatDateTime(DateTime d) =>
    '${d.year}/${two(d.month)}/${two(d.day)}  ${two(d.hour)}:${two(d.minute)}';

String formatTime(DateTime d) => '${two(d.hour)}:${two(d.minute)}';

/// تحويل نص إلى رقم (يدعم الأرقام العربية والفواصل)
double parseNum(String s) {
  const ar = '٠١٢٣٤٥٦٧٨٩';
  const fa = '۰۱۲۳۴۵۶۷۸۹';
  var t = s.trim();
  for (var i = 0; i < 10; i++) {
    t = t.replaceAll(ar[i], '$i').replaceAll(fa[i], '$i');
  }
  t = t.replaceAll('٫', '.').replaceAll(',', '').replaceAll('،', '');
  return double.tryParse(t) ?? 0;
}

/// كمية بدون أصفار زائدة
String formatQty(num v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);
