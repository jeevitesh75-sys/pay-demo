// Builds the link that opens a UPI app, using the exact data inside the business's QR.
const upiApps = [
  (name: 'PhonePe', package: 'com.phonepe.app', ios: 'phonepe://pay', scheme: 'phonepe'),
  (name: 'Google Pay', package: 'com.google.android.apps.nbu.paisa.user', ios: 'tez://upi/pay', scheme: 'tez'),
  (name: 'Paytm', package: 'net.one97.paytm', ios: 'paytmmp://pay', scheme: 'paytmmp'),
];

/// Keeps every field from the QR untouched and only sets the amount.
String queryWithAmount(String qrText, double amount) {
  final raw = qrText.substring(qrText.indexOf('?') + 1);
  final parts = raw.split('&').where((p) {
    final k = p.split('=').first.toLowerCase();
    return p.isNotEmpty && k != 'am' && k != 'cu';
  }).toList();
  parts.add('am=${amount.toStringAsFixed(2)}');
  parts.add('cu=INR');
  return parts.join('&');
}

String payLink(String qrText, double amount, String package, String iosBase, bool ios) {
  final q = queryWithAmount(qrText, amount);
  if (ios) return '$iosBase?$q';
  return 'intent://pay?$q#Intent;scheme=upi;package=$package;end';
}

/// Opens the app only (used with "scan the saved QR").
String openAppLink(String package, String scheme, bool ios) =>
    ios ? '$scheme://' : 'intent://#Intent;scheme=$scheme;package=$package;end';
