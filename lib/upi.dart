// Same method as PayConfirm (Engine.payLink / stripAmount / isMerchant).
const _drop = {'am', 'mam', 'tn', 'tr', 'tid', 'url'};

/// The business's own QR text, with no amount and no one-time fields.
String cleanQuery(String qrText) => qrText
    .substring(qrText.indexOf('?') + 1)
    .split('&')
    .where((p) => p.isNotEmpty && !_drop.contains(p.split('=').first.toLowerCase()))
    .join('&');

String payLink(String qrText) => 'upi://pay?${cleanQuery(qrText)}';

/// FamApp IDs (@fam) declined link payments in testing: scan only.
bool isScanOnly(String upiId, String qrText) => upiId.toLowerCase().endsWith('@fam') || isMerchant(upiId, qrText);

/// Business / merchant UPI IDs refuse link payments, so the client must scan the QR.
bool isMerchant(String upiId, String qrText) {
  for (final p in cleanQuery(qrText).split('&')) {
    if (p.toLowerCase().startsWith('mc=')) {
      final v = p.substring(3).trim();
      if (v.isNotEmpty && v != '0000') return true;
    }
  }
  return RegExp(r'^q\d{6,}@', caseSensitive: false).hasMatch(upiId);
}

/// iPhone has no app chooser, so each app needs its own link.
const iosApps = [
  (name: 'PhonePe', base: 'phonepe://pay'),
  (name: 'Google Pay', base: 'gpay://upi/pay'),
  (name: 'Paytm', base: 'paytmmp://pay'),
];
