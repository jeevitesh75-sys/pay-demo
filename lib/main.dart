import 'dart:convert';
import 'dart:js_interop';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

@JS('app.prepareQr')
external void _prepareQr(String url);
@JS('app.shareQr')
external JSPromise<JSString> _shareQr(String url);
@JS('app.saveQr')
external void _saveQr(String url, String name);
@JS('app.api')
external JSPromise<JSString> _api(String method, String query, String body);
@JS('app.pickQr')
external JSPromise<JSString> _pickQr();

Future<Map<String, dynamic>> api(String method, {Map<String, dynamic>? body}) async {
  final res = await _api(method, '', body == null ? '' : jsonEncode(body)).toDart;
  return jsonDecode(res.toDart) as Map<String, dynamic>;
}

void main() => runApp(const PayApp());

const seed = Color(0xFF5B2EE5);

class PayApp extends StatelessWidget {
  const PayApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Pay Demo',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: seed),
          inputDecorationTheme: const InputDecorationTheme(border: OutlineInputBorder()),
          filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52))),
          outlinedButtonTheme: OutlinedButtonThemeData(style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52))),
        ),
        home: const HomePage(),
      );
}

class Frame extends StatelessWidget {
  const Frame({super.key, required this.title, required this.children});
  final String title;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(title)),
        body: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: ListView(padding: const EdgeInsets.all(20), children: children),
          ),
        ),
      );
}

void say(BuildContext context, String text) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

void go(BuildContext context, Widget page) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

class HomePage extends StatelessWidget {
  const HomePage({super.key});
  @override
  Widget build(BuildContext context) => Frame(title: 'Welcome', children: [
        const SizedBox(height: 30),
        const Icon(Icons.account_balance_wallet_rounded, size: 80, color: seed),
        const SizedBox(height: 16),
        const Text('Who are you?', textAlign: TextAlign.center, style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
        const SizedBox(height: 28),
        FilledButton.icon(onPressed: () => go(context, const BusinessPage()), icon: const Icon(Icons.store), label: const Text('Business')),
        const SizedBox(height: 14),
        OutlinedButton.icon(onPressed: () => go(context, const ClientPage()), icon: const Icon(Icons.person), label: const Text('Client')),
      ]);
}

class BusinessPage extends StatefulWidget {
  const BusinessPage({super.key});
  @override
  State<BusinessPage> createState() => _BusinessPageState();
}

class _BusinessPageState extends State<BusinessPage> {
  final name = TextEditingController();
  final upi = TextEditingController();
  String? qrText, qrImage;
  bool busy = false;

  @override
  void dispose() {
    name.dispose();
    upi.dispose();
    super.dispose();
  }

  Future<void> pick() async {
    final j = jsonDecode((await _pickQr().toDart).toDart) as Map<String, dynamic>;
    if (!mounted) return;
    if (j['error'] != null) return say(context, j['error'] as String);
    final text = j['text'] as String?;
    if (text == null) return;
    if (!text.toLowerCase().startsWith('upi://pay?')) return say(context, 'This is not a UPI payment QR');
    setState(() {
      qrText = text;
      qrImage = j['image'] as String;
      final pa = Uri.tryParse(text)?.queryParameters['pa'];
      if (upi.text.trim().isEmpty && pa != null) upi.text = pa;
    });
  }

  Future<void> save() async {
    if (name.text.trim().isEmpty || upi.text.trim().isEmpty || qrText == null) {
      return say(context, 'Enter name, UPI ID and upload your QR');
    }
    setState(() => busy = true);
    final j = await api('POST', body: {'action': 'business', 'name': name.text, 'upiId': upi.text.trim(), 'qrText': qrText, 'qrImage': qrImage});
    if (!mounted) return;
    setState(() => busy = false);
    if (j['error'] != null) return say(context, j['error'] as String);
    say(context, 'Registered. Clients can pay you now.');
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) => Frame(title: 'Business', children: [
        TextField(controller: name, decoration: const InputDecoration(labelText: 'Business name')),
        const SizedBox(height: 14),
        TextField(controller: upi, decoration: const InputDecoration(labelText: 'UPI ID (example: name@ybl)')),
        const SizedBox(height: 14),
        OutlinedButton.icon(onPressed: pick, icon: const Icon(Icons.qr_code), label: Text(qrImage == null ? 'Upload your QR' : 'Change QR')),
        if (qrImage != null)
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: Image.memory(base64Decode(qrImage!.split(',').last), height: 240),
          ),
        const SizedBox(height: 20),
        FilledButton(onPressed: busy ? null : save, child: Text(busy ? 'Saving...' : 'Register')),
        const SizedBox(height: 14),
        TextButton.icon(onPressed: () => go(context, const DeletePage()), icon: const Icon(Icons.delete), label: const Text('Delete a business')),
      ]);
}

class DeletePage extends StatefulWidget {
  const DeletePage({super.key});
  @override
  State<DeletePage> createState() => _DeletePageState();
}

class _DeletePageState extends State<DeletePage> {
  List<Map<String, dynamic>>? businesses;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    final j = await api('GET');
    if (!mounted) return;
    if (j['error'] != null) return say(context, j['error'] as String);
    setState(() => businesses = (j['businesses'] as List).cast<Map<String, dynamic>>());
  }

  Future<void> remove(Map<String, dynamic> b) async {
    final pin = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text('Delete ${b['name']}?'),
        content: TextField(controller: pin, obscureText: true, decoration: const InputDecoration(labelText: 'Admin PIN')),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialog).pop(false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.of(dialog).pop(true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok != true) return;
    final j = await api('POST', body: {'action': 'delete', 'id': b['id'], 'pin': pin.text.trim()});
    if (!mounted) return;
    say(context, j['error'] as String? ?? 'Deleted');
    if (j['error'] == null) await load();
  }

  @override
  Widget build(BuildContext context) {
    final list = businesses;
    return Frame(title: 'Delete a business', children: [
      if (list == null) const Center(child: CircularProgressIndicator()),
      if (list != null && list.isEmpty) const Text('No businesses.'),
      for (final b in list ?? <Map<String, dynamic>>[])
        Card(
          child: ListTile(
            title: Text(b['name'] as String),
            subtitle: Text(b['upiId'] as String),
            trailing: IconButton(icon: const Icon(Icons.delete), onPressed: () => remove(b)),
          ),
        ),
    ]);
  }
}

class ClientPage extends StatefulWidget {
  const ClientPage({super.key});
  @override
  State<ClientPage> createState() => _ClientPageState();
}

class _ClientPageState extends State<ClientPage> {
  final name = TextEditingController();
  List<Map<String, dynamic>>? businesses;
  bool busy = false;

  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  Future<void> enter() async {
    if (name.text.trim().isEmpty) return say(context, 'Enter your name');
    setState(() => busy = true);
    var j = await api('POST', body: {'action': 'client', 'name': name.text});
    if (j['error'] == null) j = await api('GET');
    if (!mounted) return;
    setState(() {
      busy = false;
      if (j['error'] == null) businesses = (j['businesses'] as List).cast<Map<String, dynamic>>();
    });
    if (j['error'] != null) say(context, j['error'] as String);
  }

  @override
  Widget build(BuildContext context) {
    final list = businesses;
    if (list == null) {
      return Frame(title: 'Client', children: [
        TextField(controller: name, decoration: const InputDecoration(labelText: 'Your name'), onSubmitted: (_) => enter()),
        const SizedBox(height: 20),
        FilledButton(onPressed: busy ? null : enter, child: Text(busy ? 'Please wait...' : 'Continue')),
      ]);
    }
    return Frame(title: 'Choose a business', children: [
      if (list.isEmpty) const Text('No business has registered yet.'),
      for (final b in list)
        Card(
          child: ListTile(
            leading: const CircleAvatar(child: Icon(Icons.store)),
            title: Text(b['name'] as String),
            subtitle: Text(b['upiId'] as String),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => go(context, PayPage(business: b)),
          ),
        ),
    ]);
  }
}

class PayPage extends StatefulWidget {
  const PayPage({super.key, required this.business});
  final Map<String, dynamic> business;
  @override
  State<PayPage> createState() => _PayPageState();
}

class _PayPageState extends State<PayPage> {
  String get url => '/api/data?qr=${widget.business['id']}';

  @override
  void initState() {
    super.initState();
    _prepareQr(url); // load early so the share sheet opens right on tap
  }

  Future<void> share() async {
    final result = (await _shareQr(url).toDart).toDart;
    if (!mounted || result == 'ok') return;
    say(context, 'Could not share here. Tap Save QR, then scan it from your UPI app.');
  }

  Future<void> copy() async {
    await Clipboard.setData(ClipboardData(text: widget.business['upiId'] as String));
    if (mounted) say(context, 'UPI ID copied');
  }

  @override
  Widget build(BuildContext context) => Frame(title: widget.business['name'] as String, children: [
        Text(widget.business['upiId'] as String, textAlign: TextAlign.center),
        const SizedBox(height: 16),
        FilledButton.icon(onPressed: share, icon: const Icon(Icons.payments), label: const Text('Pay with UPI app')),
        const SizedBox(height: 6),
        const Text('Choose PhonePe or your UPI app, then type the amount.', textAlign: TextAlign.center),
        const SizedBox(height: 24),
        Image.network(url, height: 260),
        const SizedBox(height: 12),
        OutlinedButton.icon(onPressed: () => _saveQr(url, 'pay-qr.jpg'), icon: const Icon(Icons.download), label: const Text('Save QR')),
        const SizedBox(height: 12),
        OutlinedButton.icon(onPressed: copy, icon: const Icon(Icons.copy), label: const Text('Copy UPI ID')),
      ]);
}
