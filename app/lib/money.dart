const lakh = 100000;
const crore = 10000000;

String _trim(double value, int decimals) {
  final text = value.toStringAsFixed(decimals);
  return text.contains('.') ? text.replaceFirst(RegExp(r'\.?0+$'), '') : text;
}

/// 99295798 becomes "9.93 crore" and 6468901 becomes "65 lakh", the way people say prices.
String money(num rupees) {
  final amount = rupees.abs();
  // 99.5 lakh and up would round to "100 lakh", so it is already a crore.
  if (amount >= 99.5 * lakh) return '${_trim(amount / crore, 2)} crore';
  if (amount >= 10 * lakh) return '${(amount / lakh).round()} lakh';
  if (amount >= lakh) return '${_trim(amount / lakh, 1)} lakh';
  return '${(amount / 1000).round()} thousand';
}

/// "8 marla", "1 kanal", "2.5 kanal". A kanal is 20 marla.
String plotSize(double marla) =>
    marla >= 20 ? '${_trim(marla / 20, 1)} kanal' : '${_trim(marla, 1)} marla';

/// 11229 becomes "11,229".
String thousands(int n) =>
    n.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');

const _months = [
  'January', 'February', 'March', 'April', 'May', 'June', //
  'July', 'August', 'September', 'October', 'November', 'December',
];

/// "2019-07" becomes "July 2019".
String monthName(String yearMonth) {
  final parts = yearMonth.split('-');
  return '${_months[int.parse(parts[1]) - 1]} ${parts[0]}';
}
