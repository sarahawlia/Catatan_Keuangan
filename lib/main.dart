import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() => runApp(const MyApp());

// Model: merepresentasikan data transaksi tunggal
class TransactionItem {
  final String id, title;
  final double amount;
  final bool isIncome;
  final DateTime date;
  TransactionItem({required this.id, required this.title, required this.amount, required this.isIncome, required this.date});
  Map<String, dynamic> toJson() => {'id': id, 'title': title, 'amount': amount, 'isIncome': isIncome, 'date': date.toIso8601String()};
  factory TransactionItem.fromJson(Map<String, dynamic> j) => TransactionItem(
        id: j['id'], title: j['title'], amount: (j['amount'] as num).toDouble(), isIncome: j['isIncome'], date: DateTime.parse(j['date']));
}

// Helper: format angka menjadi string mata uang "Rp" dengan pemisah ribuan
String formatCurrency(double v) {
  final n = v.abs().toStringAsFixed(0).replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (m) => '.');
  return '${v < 0 ? '-' : ''}Rp $n';
}

// Widget utama aplikasi (MaterialApp)
class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override
  Widget build(BuildContext c) => MaterialApp(debugShowCheckedModeBanner: false, theme: ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF145A32)), useMaterial3: true), home: const HomePage());
}

// Screen utama: menampilkan saldo, statistik, dan daftar transaksi
// - Memuat dan menyimpan data ke SharedPreferences
// - Menampilkan bottom sheet untuk tambah / edit transaksi
class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final _prefsKey = 'transactions';
  List<TransactionItem> _items = [];

  @override void initState() { super.initState(); _loadTransactions(); }

  // Fungsi: _loadTransactions -> memuat transaksi dari storage
  Future<void> _loadTransactions() async {
    final p = await SharedPreferences.getInstance();
    final s = p.getString(_prefsKey);
    if (s != null) setState(() => _items = (json.decode(s) as List).map((e) => TransactionItem.fromJson(e)).toList());
  }

  // Fungsi: _saveTransactions -> menyimpan transaksi ke storage
  Future<void> _saveTransactions() async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_prefsKey, json.encode(_items.map((e) => e.toJson()).toList()));
  }

  double get _balance => _items.fold(0.0, (p, e) => p + (e.isIncome ? e.amount : -e.amount));
  double get _totalIncome => _items.where((t) => t.isIncome).fold(0.0, (p, e) => p + e.amount);
  double get _totalExpense => _items.where((t) => !t.isIncome).fold(0.0, (p, e) => p + e.amount);

  // Fungsi: _deleteTransaction -> menghapus transaksi berdasarkan id dan menyimpan perubahan
  Future<void> _deleteTransaction(String id) async {
    setState(() => _items.removeWhere((t) => t.id == id));
    await _saveTransactions();
  }

  // Fungsi: _showForm -> menampilkan form bottom sheet dan menambahkan/merubah item setelah submit
  Future<void> _showForm({TransactionItem? existing}) async {
    final result = await showModalBottomSheet<TransactionItem?>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => TransactionForm(initial: existing),
    );
    if (result == null) return;
    setState(() {
      if (existing != null) {
        final idx = _items.indexWhere((e) => e.id == existing.id);
        if (idx >= 0) _items[idx] = result;
      } else {
        _items.insert(0, result);
      }
    });
    await _saveTransactions();
  }

  // UI helper: statBox -> membuat kotak ringkasan pemasukan/pengeluaran
  Widget statBox(String label, double value) => Expanded(
    child: Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: Colors.white.withOpacity(0.12), borderRadius: BorderRadius.circular(12)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: const TextStyle(color: Colors.white70, fontSize: 12)),
        const SizedBox(height: 6),
        Text(formatCurrency(value), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold))
      ]),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFFF9F0),
      body: Column(children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(gradient: LinearGradient(colors: [const Color.fromARGB(255, 84, 132, 99), const Color(0xFFF6E8B1)], begin: Alignment.topLeft, end: Alignment.bottomRight), borderRadius: const BorderRadius.vertical(bottom: Radius.circular(20)), boxShadow: [BoxShadow(color: const Color.fromARGB(255,116,159,156).withOpacity(0.12), blurRadius: 8, offset: const Offset(0,2))]),
          child: SafeArea(bottom: false, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Align(
              alignment: Alignment.topRight,
              child: IconButton(
                icon: const Icon(Icons.delete_outline, color: Color(0xFF2B3A2F)),
                onPressed: () async {
                  final ok = await showDialog<bool>(
                    context: context,
                    builder: (ctx) {
                      return AlertDialog(
                        backgroundColor: const Color.fromARGB(255, 244, 221, 221),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                        title: const Text('Hapus semua?', style: TextStyle(color: Color.fromARGB(255, 118, 54, 54))),
                        content: const Text('Yakin ingin menghapus semua transaksi?', style: TextStyle(color: Color.fromARGB(255, 118, 54, 54))),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(ctx, false),
                            child: const Text('Batal', style: TextStyle(color: Color.fromARGB(255, 118, 54, 54))),
                          ),
                          TextButton(
                            onPressed: () => Navigator.pop(ctx, true),
                            child: const Text('Hapus', style: TextStyle(color: Color.fromARGB(255, 118, 54, 54), fontWeight: FontWeight.bold)),
                          ),
                        ],
                      );
                    },
                  );
                  if (ok ?? false) {
                    setState(() => _items.clear());
                    await _saveTransactions();
                  }
                },
              ),
            ),
            const Text('Saldo Saat Ini', style: TextStyle(color: Color.fromARGB(179,252,251,251))),
            const SizedBox(height: 8),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [ Text(formatCurrency(_balance), style: const TextStyle(color: Color.fromARGB(255,255,251,251), fontSize: 28, fontWeight: FontWeight.bold)), const CircleAvatar(backgroundColor: Colors.white24, child: Icon(Icons.account_balance_wallet, color: Colors.white)) ]),
            const SizedBox(height: 12),
            Row(children: [ statBox('Pemasukan', _totalIncome), const SizedBox(width: 12), statBox('Pengeluaran', _totalExpense) ])
          ])),
        ),
        const SizedBox(height: 12),
        Expanded(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child:
          Container(color: Colors.white, child: _items.isEmpty ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: const [ Icon(Icons.receipt_long, size: 64, color: Color.fromARGB(51,0,0,0)), SizedBox(height: 12), Text('Belum ada transaksi. Tekan + untuk menambah.', style: TextStyle(color: Color.fromARGB(137,74,74,74))) ])) :
            ListView.builder(itemCount: _items.length, itemBuilder: (c, i) {
              final t = _items[i];
              return Dismissible(
                key: ValueKey(t.id),
                direction: DismissDirection.endToStart,
                onDismissed: (_) => _deleteTransaction(t.id),
                background: Container(margin: const EdgeInsets.symmetric(vertical: 6), padding: const EdgeInsets.symmetric(horizontal: 20), alignment: Alignment.centerRight, decoration: BoxDecoration(color: const Color(0xFFF6E8B1), borderRadius: BorderRadius.circular(12)), child: const Icon(Icons.delete, color: Colors.white)),
                child: TransactionTile(item: t, onTap: () => _showForm(existing: t)),
              );
            })
          )
        ))
      ]),
      floatingActionButton: FloatingActionButton(onPressed: () => _showForm(), child: const Icon(Icons.add)),
    );
  }
}

// Widget form transaksi (TransactionForm): form untuk tambah/edit, mengembalikan TransactionItem
class TransactionForm extends StatefulWidget {
  final TransactionItem? initial;
  const TransactionForm({super.key, this.initial});
  @override State<TransactionForm> createState() => _TransactionFormState();
}

class _TransactionFormState extends State<TransactionForm> {
  late final TextEditingController tCtrl = TextEditingController(text: widget.initial?.title ?? '');
  late final TextEditingController aCtrl = TextEditingController(text: widget.initial?.amount.toString() ?? '');
  late bool isIncome = widget.initial?.isIncome ?? true;
  late DateTime date = widget.initial?.date ?? DateTime.now();

  @override void dispose() { tCtrl.dispose(); aCtrl.dispose(); super.dispose(); }

  // TransactionForm._pickDate -> menampilkan date picker untuk memilih tanggal
  void _pickDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: date,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(colorScheme: ColorScheme.light(primary: const Color(0xFF145A32))),
        child: child!,
      ),
    );
    if (d != null) setState(() => date = d);
  }

  // TransactionForm._save -> validasi input dan mengirim TransactionItem ke pemanggil
  void _save() {
    final t = tCtrl.text.trim();
    final a = double.tryParse(aCtrl.text.replaceAll(',', '.')) ?? 0;
    if (t.isEmpty || a <= 0) { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Isi keterangan dan jumlah > 0'))); return; }
    final item = TransactionItem(
      id: widget.initial?.id ?? DateTime.now().toIso8601String().split('.').first,
      title: t,
      amount: a,
      isIncome: isIncome,
      date: date,
    );
    Navigator.pop(context, item);
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Container(
        padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        decoration: const BoxDecoration(
          gradient: LinearGradient(colors: [Color(0xFFFFFFFF), Color(0xFFFAF5EB)], begin: Alignment.topCenter, end: Alignment.bottomCenter),
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24,24,24,32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(width: 50, height: 5, decoration: BoxDecoration(color: const Color(0xFF145A32).withOpacity(0.18), borderRadius: BorderRadius.circular(3))),
            const SizedBox(height: 20),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Text(widget.initial == null ? 'Tambah Transaksi' : 'Edit Transaksi', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF145A32))),
              InkWell(onTap: () => setState(() => isIncome = !isIncome), child: Container(padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 12), decoration: BoxDecoration(color: (isIncome ? const Color(0xFF145A32) : const Color(0xFFB71C1C)).withOpacity(0.12), borderRadius: BorderRadius.circular(12)), child: Text(isIncome ? 'Pemasukan' : 'Pengeluaran', style: TextStyle(color: isIncome ? const Color(0xFF145A32) : const Color(0xFFB71C1C), fontWeight: FontWeight.w600)))),
            ]),
            const SizedBox(height: 16),
            TextField(controller: tCtrl, decoration: const InputDecoration(labelText: 'Keterangan', prefixIcon: Icon(Icons.folder_outlined), filled: true, fillColor: Colors.white, border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(16)), borderSide: BorderSide.none))),
            const SizedBox(height: 8),
            TextField(controller: aCtrl, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Jumlah', prefixIcon: Icon(Icons.attach_money_rounded), filled: true, fillColor: Colors.white, border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(16)), borderSide: BorderSide.none))),
            const SizedBox(height: 8),
            InkWell(onTap: _pickDate, child: Container(padding: const EdgeInsets.symmetric(vertical:14,horizontal:12), decoration: BoxDecoration(color: Colors.white,borderRadius: BorderRadius.circular(16)), child: Row(children: [ const Icon(Icons.date_range, color: Color.fromARGB(137,0,0,0)), const SizedBox(width:10), Text('${date.toLocal()}'.split(' ')[0], style: const TextStyle(fontWeight: FontWeight.w500)) ]))),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(right: 16),
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFFFF0F0),
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                          side: BorderSide(color: const Color.fromARGB(255, 254, 236, 236).withOpacity(0.16)),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Batal', style: TextStyle(color: Color(0xFF9B2B2B), fontWeight: FontWeight.w600)),
                    ),
                  ),
                ),
                Expanded(
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFF2FBF4),
                      elevation: 6,
                      shadowColor: const Color(0xFFF2FBF4).withOpacity(0.28),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                    onPressed: _save,
                    child: Text('Simpan', style: const TextStyle(color: Color(0xFF145A32), fontWeight: FontWeight.w600)),
                  ),
                ),
              ],
            )
          ]),
        ),
      ),
    );
  }
}

// TransactionTile: widget untuk menampilkan satu baris transaksi pada daftar
class TransactionTile extends StatelessWidget {
  final TransactionItem item;
  final VoidCallback onTap;
  const TransactionTile({super.key, required this.item, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical:6),
      decoration: BoxDecoration(color: const Color(0xFFFFF7E0), borderRadius: BorderRadius.circular(12)),
      child: ListTile(
        onTap: onTap,
        leading: Container(width:48, height:48, decoration: BoxDecoration(color: item.isIncome ? const Color(0xFFE9F7EF) : const Color(0xFFFBEFF0), borderRadius: BorderRadius.circular(8)), child: Icon(item.isIncome ? Icons.arrow_downward : Icons.arrow_upward, color: item.isIncome ? const Color(0xFF145A32) : const Color(0xFFB71C1C))),
        title: Text(item.title, style: const TextStyle(fontWeight: FontWeight.w600, color: Color(0xFF1F2923))),
        subtitle: Text('${item.date.toLocal()}'.split(' ')[0], style: const TextStyle(color: Color(0xFF506B4E))),
        trailing: Text('${item.isIncome ? '+ ' : '- '}${formatCurrency(item.amount)}', style: TextStyle(color: item.isIncome ? const Color(0xFF145A32) : const Color(0xFF506B4E), fontWeight: FontWeight.bold)),
      ),
    );
  }
}
