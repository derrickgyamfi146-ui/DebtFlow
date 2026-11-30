import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _url = String.fromEnvironment('SUPABASE_URL');
const _anonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (_url.isNotEmpty && _anonKey.isNotEmpty) {
    await Supabase.initialize(url: _url, anonKey: _anonKey);
  }
  runApp(const DebtFlowApp());
}

class DebtFlowApp extends StatelessWidget {
  const DebtFlowApp({super.key});

  @override
  Widget build(BuildContext context) {
    const navy = Color(0xFF10243A);
    const green = Color(0xFF15966B);
    return MaterialApp(
      title: 'DebtFlow',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: green, brightness: Brightness.light),
        scaffoldBackgroundColor: const Color(0xFFF5F7FA),
        appBarTheme: const AppBarTheme(backgroundColor: navy, foregroundColor: Colors.white),
        cardTheme: CardThemeData(
          elevation: 0,
          color: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        ),
      ),
      home: _url.isEmpty || _anonKey.isEmpty
          ? const ConfigurationScreen()
          : const AuthGate(),
    );
  }
}

class ConfigurationScreen extends StatelessWidget {
  const ConfigurationScreen({super.key});
  @override
  Widget build(BuildContext context) => const Scaffold(
    body: Center(child: Padding(
      padding: EdgeInsets.all(28),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.account_balance_wallet_outlined, size: 56, color: Color(0xFF15966B)),
        SizedBox(height: 16),
        Text('DebtFlow', style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold)),
        SizedBox(height: 8),
        Text('Connect a Supabase project to begin. Configure SUPABASE_URL and SUPABASE_ANON_KEY using --dart-define.',
          textAlign: TextAlign.center),
      ]),
    )),
  );
}

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});
  @override
  Widget build(BuildContext context) => StreamBuilder<AuthState>(
    stream: Supabase.instance.client.auth.onAuthStateChange,
    builder: (context, snapshot) {
      final session = Supabase.instance.client.auth.currentSession;
      return session == null ? const SignInScreen() : const WorkspaceScreen();
    },
  );
}

class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key});
  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _register = false;
  bool _busy = false;
  String? _error;
  String? _notice;

  Future<void> _submit() async {
    final email = _email.text.trim();
    if (email.isEmpty || !email.contains('@')) {
      setState(() { _error = 'Enter a valid email address.'; _notice = null; });
      return;
    }
    if (_password.text.length < 6) {
      setState(() { _error = 'Your password must be at least 6 characters.'; _notice = null; });
      return;
    }
    setState(() { _busy = true; _error = null; _notice = null; });
    try {
      final auth = Supabase.instance.client.auth;
      if (_register) {
        final response = await auth.signUp(email: email, password: _password.text);
        if (response.session == null) {
          setState(() => _notice = 'Account request received. Check your email inbox (and spam folder) and tap the confirmation link before signing in.');
        } else {
          setState(() => _notice = 'Your account is ready. You can now sign in.');
        }
      } else {
        await auth.signInWithPassword(email: email, password: _password.text);
      }
    } on AuthException catch (e) {
      setState(() => _error = e.message);
    } catch (e) {
      setState(() => _error = 'Connection problem. Check your internet and try again. Details: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resendConfirmation() async {
    final email = _email.text.trim();
    if (email.isEmpty || !email.contains('@')) {
      setState(() => _error = 'Enter your email address first.');
      return;
    }
    setState(() { _busy = true; _error = null; });
    try {
      await Supabase.instance.client.auth.resend(type: OtpType.signup, email: email);
      if (mounted) setState(() => _notice = 'Confirmation email sent. Check your inbox and spam folder. If you just requested one, wait before requesting again.');
    } on AuthException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (e) {
      if (mounted) setState(() => _error = 'Could not resend the email. Check your connection. Details: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() { _email.dispose(); _password.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 440),
      child: SingleChildScrollView(padding: const EdgeInsets.all(24), child: Card(
        child: Padding(padding: const EdgeInsets.all(24), child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Icon(Icons.account_balance_wallet, color: Color(0xFF15966B), size: 48),
            const SizedBox(height: 12),
            const Text('DebtFlow', textAlign: TextAlign.center, style: TextStyle(fontSize: 30, fontWeight: FontWeight.bold, color: Color(0xFF10243A))),
            const SizedBox(height: 6),
            Text(_register ? 'Create your business account' : 'Sign in to your business workspace', textAlign: TextAlign.center),
            const SizedBox(height: 24),
            TextField(controller: _email, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Email', border: OutlineInputBorder())),
            const SizedBox(height: 14),
            TextField(controller: _password, obscureText: true, decoration: const InputDecoration(labelText: 'Password', border: OutlineInputBorder())),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: const TextStyle(color: Colors.red)),
            ],
            if (_notice != null) ...[
              const SizedBox(height: 12),
              Text(_notice!, style: const TextStyle(color: Color(0xFF137A58))),
              if (_register)
                TextButton(
                  onPressed: _busy ? null : _resendConfirmation,
                  child: const Text('Resend confirmation email'),
                ),
            ],
            const SizedBox(height: 18),
            FilledButton(
              onPressed: _busy ? null : _submit,
              child: _busy ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2)) : Text(_register ? 'Create account' : 'Sign in'),
            ),
            TextButton(
              onPressed: _busy ? null : () => setState(() => _register = !_register),
              child: Text(_register ? 'Already have an account? Sign in' : 'New to DebtFlow? Create account'),
            ),
          ],
        )),
      )),
    )),
  );
}

class CustomerDetailScreen extends StatefulWidget {
  final String businessId;
  final Map<String, dynamic> customer;
  const CustomerDetailScreen({super.key, required this.businessId, required this.customer});

  @override
  State<CustomerDetailScreen> createState() => _CustomerDetailScreenState();
}

class _CustomerDetailScreenState extends State<CustomerDetailScreen> {
  bool loading = true;
  String? error;
  List<Map<String, dynamic>> debts = [];
  List<Map<String, dynamic>> payments = [];

  @override
  void initState() { super.initState(); load(); }

  String money(int pesewas) => 'GH₵ ' + (pesewas / 100).toStringAsFixed(2);

  Future<void> load() async {
    setState(() { loading = true; error = null; });
    try {
      final client = Supabase.instance.client;
      final customerId = widget.customer['id'] as String;
      final debtRows = await client.from('debt_balances')
          .select('id,description,original_amount_pesewas,paid_amount_pesewas,balance_pesewas,due_date,created_at')
          .eq('business_id', widget.businessId)
          .eq('customer_id', customerId)
          .order('created_at', ascending: false);
      final paymentRows = await client.from('payments')
          .select('id,amount_pesewas,method,reference,notes,received_at')
          .eq('business_id', widget.businessId)
          .eq('customer_id', customerId)
          .order('received_at', ascending: false);
      if (mounted) setState(() {
        debts = List<Map<String, dynamic>>.from(debtRows);
        payments = List<Map<String, dynamic>>.from(paymentRows);
        loading = false;
      });
    } catch (e) {
      if (mounted) setState(() { error = e.toString(); loading = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    final totalOwed = debts.fold<int>(0, (sum, d) => sum + (d['balance_pesewas'] as num).toInt());
    final totalPaid = debts.fold<int>(0, (sum, d) => sum + (d['paid_amount_pesewas'] as num).toInt());
    final totalOriginal = debts.fold<int>(0, (sum, d) => sum + (d['original_amount_pesewas'] as num).toInt());
    final name = widget.customer['full_name'] as String;
    final phone = (widget.customer['phone'] as String?) ?? '';
    return Scaffold(
      appBar: AppBar(title: const Text('Customer profile'), actions: [
        IconButton(onPressed: load, icon: const Icon(Icons.refresh)),
      ]),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : error != null
              ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text('Could not load customer history: ' + error!)))
              : RefreshIndicator(
                  onRefresh: load,
                  child: ListView(padding: const EdgeInsets.all(16), children: [
                    CircleAvatar(radius: 34, child: Text(name.isEmpty ? '?' : name[0].toUpperCase(), style: const TextStyle(fontSize: 26))),
                    const SizedBox(height: 10),
                    Text(name, textAlign: TextAlign.center, style: const TextStyle(fontSize: 23, fontWeight: FontWeight.bold)),
                    if (phone.isNotEmpty) Text(phone, textAlign: TextAlign.center),
                    const SizedBox(height: 18),
                    Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(children: [
                      _totalRow('Total credit', money(totalOriginal)),
                      _totalRow('Total paid', money(totalPaid)),
                      const Divider(),
                      _totalRow('Remaining balance', money(totalOwed), bold: true),
                    ]))),
                    const SizedBox(height: 18),
                    const Text('Debt history', style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
                    if (debts.isEmpty) const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: Text('No debts recorded for this customer.')),
                    ...debts.map((d) {
                      final balance = (d['balance_pesewas'] as num).toInt();
                      final paid = (d['paid_amount_pesewas'] as num).toInt();
                      final original = (d['original_amount_pesewas'] as num).toInt();
                      return Card(child: ListTile(
                        title: Text(d['description'] as String),
                        subtitle: Text('Started: ' + (d['created_at'] as String).substring(0, 10) + '\nPaid: ' + money(paid) + ' of ' + money(original)),
                        isThreeLine: true,
                        trailing: Text(balance == 0 ? 'Paid' : money(balance), style: TextStyle(fontWeight: FontWeight.bold, color: balance == 0 ? Colors.green : Colors.deepOrange)),
                      ));
                    }),
                    const SizedBox(height: 18),
                    const Text('Payment history', style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
                    if (payments.isEmpty) const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: Text('No payments recorded yet.')),
                    ...payments.map((p) => Card(child: ListTile(
                      leading: const CircleAvatar(child: Icon(Icons.payments_outlined)),
                      title: Text(money((p['amount_pesewas'] as num).toInt())),
                      subtitle: Text((p['method'] as String).replaceAll('_', ' ').toUpperCase() + ' • ' + (p['received_at'] as String).substring(0, 16).replaceFirst('T', ' ')),
                    ))),
                  ]),
                ),
    );
  }

  Widget _totalRow(String label, String value, {bool bold = false}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(children: [
      Expanded(child: Text(label, style: TextStyle(fontWeight: bold ? FontWeight.bold : FontWeight.normal))),
      Text(value, style: TextStyle(fontWeight: FontWeight.bold, fontSize: bold ? 18 : 15)),
    ]),
  );
}


class ReportsScreen extends StatelessWidget {
  final String businessName;
  final List<Map<String, dynamic>> customers;
  final List<Map<String, dynamic>> debts;
  final List<Map<String, dynamic>> payments;
  const ReportsScreen({super.key, required this.businessName, required this.customers, required this.debts, required this.payments});

  String money(int p) => 'GH₵ ' + (p / 100).toStringAsFixed(2);

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final monthRows = payments.where((p) {
      final date = DateTime.tryParse(p['received_at'] as String? ?? '');
      return date != null && date.year == now.year && date.month == now.month;
    }).toList();
    final allPaid = payments.fold<int>(0, (sum, p) => sum + (p['amount_pesewas'] as num).toInt());
    final monthPaid = monthRows.fold<int>(0, (sum, p) => sum + (p['amount_pesewas'] as num).toInt());
    final outstanding = debts.fold<int>(0, (sum, d) => sum + (d['balance_pesewas'] as num).toInt());
    final overdue = debts.where((d) {
      final due = DateTime.tryParse(d['due_date'] as String? ?? '');
      return (d['balance_pesewas'] as num).toInt() > 0 && due != null && due.isBefore(DateTime(now.year, now.month, now.day));
    }).toList();
    final methodTotals = <String, int>{};
    for (final p in monthRows) {
      final method = (p['method'] as String? ?? 'other').replaceAll('_', ' ');
      methodTotals[method] = (methodTotals[method] ?? 0) + (p['amount_pesewas'] as num).toInt();
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Business reports')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Text(businessName, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
        Text('Report for ${now.year}-${now.month.toString().padLeft(2, '0')}'),
        const SizedBox(height: 12),
        _reportCard('Collected this month', money(monthPaid), Icons.payments, Colors.green),
        _reportCard('Total collected (all time)', money(allPaid), Icons.account_balance_wallet, Colors.blue),
        _reportCard('Outstanding balance', money(outstanding), Icons.pending_actions, Colors.deepOrange),
        _reportCard('Overdue debts', '${overdue.length} debts • ${money(overdue.fold<int>(0, (sum, d) => sum + (d['balance_pesewas'] as num).toInt()))}', Icons.warning_amber, Colors.red),
        const SizedBox(height: 16),
        const Text('Collections by payment method this month', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        if (methodTotals.isEmpty) const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: Text('No payments recorded this month.')),
        ...methodTotals.entries.map((e) => Card(child: ListTile(title: Text(e.key.toUpperCase()), trailing: Text(money(e.value), style: const TextStyle(fontWeight: FontWeight.bold))))),
        const SizedBox(height: 16),
        const Text('Largest outstanding balances', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        ...(() {
          final totals = <String, int>{};
          for (final d in debts) {
            final id = d['customer_id'] as String;
            totals[id] = (totals[id] ?? 0) + (d['balance_pesewas'] as num).toInt();
          }
          final sorted = totals.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
          return sorted.take(5).map((e) {
            final match = customers.where((c) => c['id'] == e.key);
            final name = match.isEmpty ? 'Customer' : match.first['full_name'] as String;
            return Card(child: ListTile(title: Text(name), trailing: Text(money(e.value), style: const TextStyle(fontWeight: FontWeight.bold))));
          });
        })(),
      ]),
    );
  }

  Widget _reportCard(String title, String value, IconData icon, Color color) => Card(
    child: ListTile(
      leading: CircleAvatar(backgroundColor: color.withValues(alpha: 0.12), child: Icon(icon, color: color)),
      title: Text(title, style: const TextStyle(color: Colors.black54)),
      subtitle: Text(value, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold, color: Color(0xFF10243A))),
    ),
  );
}

class WorkspaceScreen extends StatefulWidget {
  const WorkspaceScreen({super.key});
  @override
  State<WorkspaceScreen> createState() => _WorkspaceScreenState();
}

class _WorkspaceScreenState extends State<WorkspaceScreen> {
  bool loading = true;
  String? businessId;
  String businessName = '';
  List<Map<String, dynamic>> customers = [];
  List<Map<String, dynamic>> debts = [];
  List<Map<String, dynamic>> payments = [];
  String customerSearch = '';
  String? error;

  @override
  void initState() { super.initState(); load(); }

  Future<void> load() async {
    setState(() { loading = true; error = null; });
    try {
      final rows = await Supabase.instance.client.from('businesses').select('id,name').order('created_at');
      if (rows.isEmpty) {
        if (mounted) setState(() { businessId = null; loading = false; });
        return;
      }
      businessId = rows.first['id'] as String;
      businessName = rows.first['name'] as String;
      final c = await Supabase.instance.client.from('customers').select('id,full_name,phone,notes').eq('business_id', businessId!).eq('is_archived', false).order('full_name');
      final d = await Supabase.instance.client.from('debt_balances').select('id,customer_id,description,original_amount_pesewas,paid_amount_pesewas,balance_pesewas,due_date,created_at').eq('business_id', businessId!);
      final p = await Supabase.instance.client.from('payments').select('id,customer_id,amount_pesewas,method,received_at').eq('business_id', businessId!).order('received_at', ascending: false);
      if (mounted) setState(() { customers = List<Map<String,dynamic>>.from(c); debts = List<Map<String,dynamic>>.from(d); payments = List<Map<String,dynamic>>.from(p); loading = false; });
    } catch (e) { if (mounted) setState(() { error = e.toString(); loading = false; }); }
  }

  Future<void> createBusiness() async {
    final name = TextEditingController();
    final phone = TextEditingController();
    final city = TextEditingController();
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('Set up your business'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: name, decoration: const InputDecoration(labelText: 'Business name')),
        TextField(controller: phone, decoration: const InputDecoration(labelText: 'Phone number (optional)')),
        TextField(controller: city, decoration: const InputDecoration(labelText: 'Town or city (optional)')),
      ]),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save'))],
    ));
    if (ok == true && name.text.trim().length >= 2) {
      try {
        await Supabase.instance.client.rpc('create_business_for_current_user', params: {
          'p_name': name.text.trim(), 'p_phone': phone.text.trim(), 'p_city': city.text.trim(),
        });
        await load();
      } catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not save business: ' + e.toString()))); }
    }
    name.dispose(); phone.dispose(); city.dispose();
  }

  Future<void> addCustomer() async {
    final name = TextEditingController();
    final phone = TextEditingController();
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('Add customer'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: name, decoration: const InputDecoration(labelText: 'Customer name')),
        TextField(controller: phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Phone number (optional)')),
      ]),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save'))],
    ));
    if (ok == true && name.text.trim().isNotEmpty) {
      try {
        await Supabase.instance.client.from('customers').insert({
          'business_id': businessId,
          'full_name': name.text.trim(),
          'phone': phone.text.trim(),
          'created_by': Supabase.instance.client.auth.currentUser!.id,
        });
        await load();
      } catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not save customer: ' + e.toString()))); }
    }
    name.dispose(); phone.dispose();
  }

  Future<void> editCustomer(Map<String, dynamic> customer) async {
    final name = TextEditingController(text: customer['full_name'] as String? ?? '');
    final phone = TextEditingController(text: customer['phone'] as String? ?? '');
    final notes = TextEditingController(text: customer['notes'] as String? ?? '');
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('Edit customer'),
      content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: name, decoration: const InputDecoration(labelText: 'Customer name')),
        TextField(controller: phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Phone number')),
        TextField(controller: notes, maxLines: 3, decoration: const InputDecoration(labelText: 'Notes (optional)')),
      ])),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save changes'))],
    ));
    if (ok == true && name.text.trim().isNotEmpty) {
      try {
        await Supabase.instance.client.from('customers').update({
          'full_name': name.text.trim(),
          'phone': phone.text.trim(),
          'notes': notes.text.trim(),
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        }).eq('id', customer['id']).eq('business_id', businessId!);
        await load();
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Customer updated.')));
      } catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not update customer: ' + e.toString()))); }
    }
    name.dispose(); phone.dispose(); notes.dispose();
  }

  Future<void> addDebt() async {
    if (customers.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Add a customer first.')));
      return;
    }
    String selected = customers.first['id'] as String;
    final description = TextEditingController();
    final amount = TextEditingController();
    DateTime? dueDate;
    final ok = await showDialog<bool>(context: context, builder: (ctx) => StatefulBuilder(builder: (ctx, update) => AlertDialog(
      title: const Text('Record a debt'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        DropdownButtonFormField<String>(
          value: selected, isExpanded: true,
          decoration: const InputDecoration(labelText: 'Customer'),
          items: customers.map((c) => DropdownMenuItem<String>(value: c['id'] as String, child: Text(c['full_name'] as String))).toList(),
          onChanged: (v) { if (v != null) update(() { selected = v; }); },
        ),
        TextField(controller: description, decoration: const InputDecoration(labelText: 'What did they take?')),
        TextField(controller: amount, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Amount in GH₵')),
        const SizedBox(height: 8),
        Align(alignment: Alignment.centerLeft, child: TextButton.icon(
          onPressed: () async {
            final picked = await showDatePicker(context: ctx, initialDate: dueDate ?? DateTime.now().add(const Duration(days: 7)), firstDate: DateTime(2000), lastDate: DateTime.now().add(const Duration(days: 3650)));
            if (picked != null) update(() { dueDate = picked; });
          },
          icon: const Icon(Icons.event),
          label: Text(dueDate == null ? 'Set due date (optional)' : 'Due: ${dueDate!.year}-${dueDate!.month.toString().padLeft(2, '0')}-${dueDate!.day.toString().padLeft(2, '0')}'),
        )),
      ]),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save debt'))],
    )));
    final value = double.tryParse(amount.text.trim());
    if (ok == true && description.text.trim().isNotEmpty && value != null && value > 0) {
      try {
        await Supabase.instance.client.from('debts').insert({
          'business_id': businessId, 'customer_id': selected,
          'description': description.text.trim(),
          'original_amount_pesewas': (value * 100).round(),
          'due_date': dueDate == null ? null : dueDate!.toIso8601String().substring(0, 10),
          'created_by': Supabase.instance.client.auth.currentUser!.id,
        });
        await load();
      } catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not save debt: ' + e.toString()))); }
    } else if (ok == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Enter a description and a valid amount.')));
    }
    description.dispose(); amount.dispose();
  }

  Future<void> recordPayment(Map<String, dynamic> debt) async {
    final amount = TextEditingController();
    final balancePesewas = (debt['balance_pesewas'] as num).toInt();
    amount.text = (balancePesewas / 100).toStringAsFixed(2);
    String method = 'cash';
    final ok = await showDialog<bool>(context: context, builder: (ctx) => StatefulBuilder(builder: (ctx, update) => AlertDialog(
      title: const Text('Record a payment'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        Text('Remaining: GH₵ ' + (balancePesewas / 100).toStringAsFixed(2)),
        TextField(controller: amount, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Amount received (GH₵)')),
        DropdownButtonFormField<String>(
          value: method,
          decoration: const InputDecoration(labelText: 'How did they pay?'),
          items: const [
            DropdownMenuItem(value: 'cash', child: Text('Cash')),
            DropdownMenuItem(value: 'momo', child: Text('Mobile Money')),
            DropdownMenuItem(value: 'bank_transfer', child: Text('Bank transfer')),
            DropdownMenuItem(value: 'other', child: Text('Other')),
          ],
          onChanged: (v) { if (v != null) update(() { method = v; }); },
        ),
      ]),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save payment'))],
    )));
    final value = double.tryParse(amount.text.trim());
    final paidPesewas = value == null ? 0 : (value * 100).round();
    if (ok == true && paidPesewas > 0 && paidPesewas <= balancePesewas) {
      try {
        await Supabase.instance.client.rpc('record_payment', params: {
          'p_business_id': businessId,
          'p_customer_id': debt['customer_id'],
          'p_amount_pesewas': paidPesewas,
          'p_method': method,
          'p_allocations': [{'debt_id': debt['id'], 'amount_pesewas': paidPesewas}],
          'p_reference': null,
          'p_notes': null,
        });
        await load();
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Payment saved.')));
      } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not save payment: ' + e.toString())));
      }
    } else if (ok == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Enter an amount above zero, not more than the remaining debt.')));
    }
    amount.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (loading) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (error != null) return Scaffold(body: Center(child: Padding(padding: const EdgeInsets.all(24), child: Text('Could not load DebtFlow: ' + error!))));
    if (businessId == null) return Scaffold(
      appBar: AppBar(title: const Text('DebtFlow'), actions: [IconButton(onPressed: () => Supabase.instance.client.auth.signOut(), icon: const Icon(Icons.logout))]),
      body: Center(child: Padding(padding: const EdgeInsets.all(24), child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.storefront, size: 54, color: Color(0xFF15966B)),
        const Text('Set up your business', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
        const Text('Add your shop or business to get started.', textAlign: TextAlign.center),
        const SizedBox(height: 16),
        FilledButton(onPressed: createBusiness, child: const Text('Create my business')),
      ]))),
    );
    final openDebts = debts.where((d) => (d['balance_pesewas'] as num).toInt() > 0).toList();
    final total = debts.fold<int>(0, (sum, d) => sum + (d['balance_pesewas'] as num).toInt());
    final totalCredit = debts.fold<int>(0, (sum, d) => sum + (d['original_amount_pesewas'] as num).toInt());
    final now = DateTime.now();
    final monthPaid = payments.where((p) { final date = DateTime.tryParse(p['received_at'] as String? ?? ''); return date != null && date.year == now.year && date.month == now.month; }).fold<int>(0, (sum, p) => sum + (p['amount_pesewas'] as num).toInt());
    final overdueDebts = openDebts.where((d) { final due = DateTime.tryParse(d['due_date'] as String? ?? ''); return due != null && due.isBefore(DateTime(now.year, now.month, now.day)); }).toList();
    String money(int p) => 'GH₵ ' + (p / 100).toStringAsFixed(2);
    return Scaffold(
      appBar: AppBar(title: Text(businessName), actions: [
        IconButton(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ReportsScreen(businessName: businessName, customers: customers, debts: debts, payments: payments))), icon: const Icon(Icons.bar_chart), tooltip: 'Reports'),
        IconButton(onPressed: load, icon: const Icon(Icons.refresh)),
        IconButton(onPressed: () => Supabase.instance.client.auth.signOut(), icon: const Icon(Icons.logout)),
      ]),
      floatingActionButton: FloatingActionButton.extended(onPressed: addCustomer, icon: const Icon(Icons.person_add), label: const Text('Add customer')),
      body: RefreshIndicator(onRefresh: load, child: ListView(padding: const EdgeInsets.all(16), children: [
        const Text('Business overview', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
        Card(child: Padding(padding: const EdgeInsets.all(20), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Total outstanding'),
          Text(money(total), style: const TextStyle(fontSize: 30, fontWeight: FontWeight.bold, color: Color(0xFF15966B))),
          Text('${customers.length} customers • ${openDebts.length} unpaid debts'),
          const Divider(height: 24),
          Row(children: [
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('Credit recorded', style: TextStyle(color: Colors.black54)), Text(money(totalCredit), style: const TextStyle(fontWeight: FontWeight.bold))])),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('Collected this month', style: TextStyle(color: Colors.black54)), Text(money(monthPaid), style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF15966B)))])),
          ]),
        ]))),
        if (overdueDebts.isNotEmpty) Card(color: const Color(0xFFFFF1E8), child: ListTile(
          leading: const Icon(Icons.warning_amber_rounded, color: Colors.deepOrange),
          title: Text('${overdueDebts.length} overdue ${overdueDebts.length == 1 ? 'debt' : 'debts'}'),
          subtitle: Text('Past their due date • ${money(overdueDebts.fold<int>(0, (sum, d) => sum + (d['balance_pesewas'] as num).toInt()))} outstanding'),
        )),
        FilledButton.icon(onPressed: addDebt, icon: const Icon(Icons.add), label: const Text('Record a debt')),
        const SizedBox(height: 16),
        const Text('Customers', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
        TextField(
          decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Search customers', border: OutlineInputBorder(), isDense: true),
          onChanged: (value) => setState(() => customerSearch = value.trim().toLowerCase()),
        ),
        const SizedBox(height: 8),
        if (customers.isEmpty) const Text('No customers yet. Tap Add customer to add one.'),
        if (customers.isNotEmpty && customers.where((c) => (c['full_name'] as String).toLowerCase().contains(customerSearch) || ((c['phone'] as String?) ?? '').toLowerCase().contains(customerSearch)).isEmpty) const Text('No customers match your search.'),
        ...customers.where((c) => (c['full_name'] as String).toLowerCase().contains(customerSearch) || ((c['phone'] as String?) ?? '').toLowerCase().contains(customerSearch)).map((c) => Card(child: ListTile(
          leading: const CircleAvatar(child: Icon(Icons.person)),
          title: Text(c['full_name'] as String),
          subtitle: Text((c['phone'] as String?) ?? 'No phone number'),
          trailing: IconButton(icon: const Icon(Icons.edit_outlined), tooltip: 'Edit customer', onPressed: () => editCustomer(c)),
          onTap: () => Navigator.push(context, MaterialPageRoute(
            builder: (_) => CustomerDetailScreen(
              businessId: businessId!,
              customer: c,
            ),
          )),
        ))),
        const SizedBox(height: 16),
        const Text('Unpaid debts', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
        if (debts.isEmpty) const Text('No unpaid debts yet.'),
        ...openDebts.map((d) {
          final match = customers.where((c) => c['id'] == d['customer_id']);
          final who = match.isEmpty ? 'Customer' : match.first['full_name'] as String;
          return Card(child: ListTile(
            title: Text(who),
            subtitle: Text('${d['description'] as String}${d['due_date'] == null ? '' : '\nDue: ${d['due_date']}'}'),
            isThreeLine: d['due_date'] != null,
            trailing: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(money((d['balance_pesewas'] as num).toInt()), style: const TextStyle(fontWeight: FontWeight.bold)),
              TextButton(onPressed: () => recordPayment(d), child: const Text('Payment')),
            ]),
          ));
        }),
        const SizedBox(height: 80),
      ])),
    );
  }
}
