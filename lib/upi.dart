// Builds the link that opens a UPI app, using the data inside the business's QR.
// No amount is added: the client types it inside the UPI app.
const upiApps = [
  (name: 'PhonePe', package: 'com.phonepe.app', ios: 'phonepe://pay', scheme: 'phonepe'),
  (name: 'Google Pay', package: 'com.google.android.apps.nbu.paisa.user', ios: 'tez://upi/pay', scheme: 'tez'),
  (name: 'Paytm', package: 'net.one97.paytm', ios: 'paytmmp://pay', scheme: 'paytmmp'),
  (name: 'FamApp', package: 'com.fampay.in', ios: 'upi://pay', scheme: ''),
];

/// Every field from the QR stays untouched; a fixed amount is removed.
String qrQuery(String qrText) => qrText
    .substring(qrText.indexOf('?') + 1)
    .split('&')
    .where((p) => p.isNotEmpty && p.split('=').first.toLowerCase() != 'am')
    .join('&');

String payLink(String qrText, String package, String iosBase, bool ios) {
  final q = qrQuery(qrText);
  if (ios) return '$iosBase?$q';
  return 'intent://pay?$q#Intent;scheme=upi;package=$package;end';
}

/// Opens the app only (used with "scan the saved QR").
String openAppLink(String package, String scheme, bool ios) =>
    ios ? '$scheme://' : 'intent://#Intent;scheme=$scheme;package=$package;end';
