import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:fl_chart/fl_chart.dart';
import '../db.dart';
import '../models.dart';

const List<Color> _pieColors = [
  Color(0xFFE53935), Color(0xFF1E88E5), Color(0xFF43A047),
  Color(0xFFFB8C00), Color(0xFF8E24AA), Color(0xFF00ACC1),
  Color(0xFFD81B60), Color(0xFF3949AB), Color(0xFFFDD835), Color(0xFF7CB342)
];

class ExpensePage extends StatefulWidget {
  const ExpensePage({super.key});
  @override State<ExpensePage> createState() => _ExpensePageState();
}

class _ExpensePageState extends State<ExpensePage> {
  List<Map<String, dynamic>> _allTransactions = [];
  List<Map<String, dynamic>> _filteredTransactions = [];
  Map<String, List<Map<String, dynamic>>> _groupedTransactions = {};
  Map<String, double> _categoryTotals = {};
  Map<String, double> _budgets = {};
  bool _loading = true;
  
  DateTime _selectedMonth = DateTime.now();
  double _totalIncome = 0;
  double _totalExpense = 0;

  final List<String> _allExpenseCats = ['Food', 'Transport', 'Shopping', 'Bills', 'Entertainment', 'Health', 'Other'];

  @override void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    if (mounted) setState(() => _loading = true);
    try {
      _allTransactions = await DB.getTransactions();
      _budgets = await DB.getBudgets(DateFormat('yyyy-MM').format(_selectedMonth));
      _filterData();
    } catch (e) {} finally { if (mounted) setState(() => _loading = false); }
  }

  void _filterData() {
    double inc = 0, exp = 0;
    Map<String, double> cats = {};
    List<Map<String, dynamic>> filtered = [];
    Map<String, List<Map<String, dynamic>>> grouped = {};

    for (var t in _allTransactions) {
      final date = DateTime.parse(t['date'] as String);
      if (date.year == _selectedMonth.year && date.month == _selectedMonth.month) {
        filtered.add(t);
        grouped.putIfAbsent(t['date'], () => []).add(t);
        final amt = (t['amount'] as num).toDouble();
        if (t['type'] == 'income') { inc += amt; } 
        else { exp += amt; cats[t['category']] = (cats[t['category']] ?? 0) + amt; }
      }
    }
    setState(() {
      _filteredTransactions = filtered;
      _groupedTransactions = grouped;
      _totalIncome = inc;
      _totalExpense = exp;
      _categoryTotals = cats;
    });
  }

  void _changeMonth(int offset) {
    setState(() => _selectedMonth = DateTime(_selectedMonth.year, _selectedMonth.month + offset, 1));
    _load();
  }

  Future<void> _delete(int id) async { await DB.deleteTransaction(id); _load(); }
  Future<void> _openSheet({Map<String, dynamic>? existing}) async {
    final saved = await showModalBottomSheet<bool>(context: context, isScrollControlled: true, builder: (_) => AddTransactionSheet(existing: existing));
    if (saved == true) _load();
  }

  Future<void> _setBudget() async {
    String selectedCat = _allExpenseCats[0];
    final ctrl = TextEditingController();

    final ok = await showDialog<bool>(context: context, builder: (_) => StatefulBuilder(
      builder: (context, setDialogState) => AlertDialog(
        title: const Text('Set Monthly Budget'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          DropdownButtonFormField<String>(
            value: selectedCat,
            decoration: const InputDecoration(labelText: 'Category'),
            items: _allExpenseCats.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
            onChanged: (v) => setDialogState(() => selectedCat = v!),
          ),
          const SizedBox(height: 16),
          TextField(controller: ctrl, keyboardType: TextInputType.number, decoration: const InputDecoration(prefixText: '₹ ', labelText: 'Budget Limit')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Save')),
        ],
      ),
    ));

    if (ok == true && ctrl.text.isNotEmpty) {
      await DB.setBudget(selectedCat, double.tryParse(ctrl.text) ?? 0, DateFormat('yyyy-MM').format(_selectedMonth));
      _load();
    }
  }

  String _formatDateHeader(String ds) {
    if (ds == fmtDate(DateTime.now())) return 'Today';
    if (ds == fmtDate(DateTime.now().subtract(const Duration(days: 1)))) return 'Yesterday';
    return DateFormat('d MMM yyyy').format(DateTime.parse(ds));
  }

  @override Widget build(BuildContext context) {
    final c = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Expenses'), actions: [
        IconButton(icon: const Icon(Icons.chevron_left), onPressed: () => _changeMonth(-1)),
        Center(child: Text(DateFormat('MMM yyyy').format(_selectedMonth), style: const TextStyle(fontWeight: FontWeight.bold))),
        IconButton(icon: const Icon(Icons.chevron_right), onPressed: () => _changeMonth(1)),
      ]),
      body: _loading ? const Center(child: CircularProgressIndicator()) : ListView(
        padding: const EdgeInsets.only(bottom: 80),
        children: [
          // Balance Card
          Padding(padding: const EdgeInsets.all(16), child: Container(
            padding: const EdgeInsets.all(20), decoration: BoxDecoration(gradient: LinearGradient(colors: [c.colorScheme.primary, c.colorScheme.secondary]), borderRadius: BorderRadius.circular(20)),
            child: Column(children: [
              const Text('BALANCE', style: TextStyle(color: Colors.white70, fontSize: 12)),
              Text('₹${(_totalIncome - _totalExpense).toStringAsFixed(2)}', style: const TextStyle(color: Colors.white, fontSize: 36, fontWeight: FontWeight.bold)),
              const SizedBox(height: 16),
              Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                _summaryCol(Icons.arrow_downward, 'Income', _totalIncome, Colors.greenAccent),
                Container(width: 1, height: 30, color: Colors.white24),
                _summaryCol(Icons.arrow_upward, 'Expense', _totalExpense, Colors.redAccent),
              ])
            ]),
          )),

          // Budgets Section
          Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            const Text('Budgets', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            TextButton.icon(onPressed: _setBudget, icon: const Icon(Icons.add, size: 16), label: const Text('Set Budget')),
          ])),
          if (_budgets.isEmpty)
            const Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: Text('No budgets set for this month.', style: TextStyle(color: Colors.grey, fontSize: 12)))
          else
            ..._budgets.entries.map((e) {
              final spent = _categoryTotals[e.key] ?? 0;
              final progress = (spent / e.value).clamp(0.0, 1.0);
              final isOver = spent > e.value;
              return Card(
                margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                child: ListTile(
                  title: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                    Text(e.key, style: const TextStyle(fontWeight: FontWeight.bold)),
                    Text('₹${spent.toStringAsFixed(0)} / ₹${e.value.toStringAsFixed(0)}', style: TextStyle(color: isOver ? Colors.red : Colors.grey, fontSize: 12)),
                  ]),
                  subtitle: Column(children: [
                    const SizedBox(height: 6),
                    LinearProgressIndicator(value: progress, minHeight: 6, borderRadius: BorderRadius.circular(3), backgroundColor: Colors.grey.withOpacity(0.2), valueColor: AlwaysStoppedAnimation(isOver ? Colors.red : Colors.green)),
                  ]),
                ),
              );
            }),

          const Divider(),
          // Pie Chart (Rest remains the same)
          if (_categoryTotals.isNotEmpty) ...[
            SizedBox(height: 180, child: Row(children: [
              Expanded(flex: 2, child: PieChart(PieChartData(sectionsSpace: 2, centerSpaceRadius: 30, sections: _categoryTotals.entries.toList().asMap().entries.map((entry) => PieChartSectionData(color: _pieColors[entry.key % _pieColors.length], value: entry.value.value, title: '${(entry.value.value / _totalExpense * 100).toStringAsFixed(0)}%', radius: 45, titleStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.white))).toList()))),
              Expanded(flex: 1, child: ListView(children: _categoryTotals.keys.toList().asMap().entries.map((entry) => Row(children: [Container(width: 10, height: 10, color: _pieColors[entry.key % _pieColors.length]), const SizedBox(width: 4), Text(entry.value, style: const TextStyle(fontSize: 10))])).toList())),
            ])),
            const Divider(),
          ],

          // Transactions
          if (_filteredTransactions.isEmpty) const Padding(padding: EdgeInsets.all(32), child: Center(child: Text('No transactions.', style: TextStyle(color: Colors.grey))))
          else ..._groupedTransactions.entries.map((entry) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(padding: const EdgeInsets.fromLTRB(16, 16, 16, 8), child: Text(_formatDateHeader(entry.key), style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.grey))),
            ...entry.value.map((t) {
              final isIncome = t['type'] == 'income';
              return Card(
                margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                child: ListTile(
                  leading: CircleAvatar(backgroundColor: (isIncome ? Colors.green : Colors.red).withOpacity(0.1), child: Icon(isIncome ? Icons.arrow_downward : Icons.arrow_upward, color: isIncome ? Colors.green : Colors.red)),
                  title: Text(t['category'], style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: t['note'] != null ? Text(t['note'], style: const TextStyle(fontSize: 11)) : null,
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    Text('${isIncome ? "+" : "-"} ₹${(t['amount'] as num).toStringAsFixed(0)}', style: TextStyle(color: isIncome ? Colors.green : Colors.red, fontWeight: FontWeight.bold)),
                    PopupMenuButton<String>(onSelected: (v) { if (v == 'edit') _openSheet(existing: t); if (v == 'delete') _delete(t['id']); }, itemBuilder: (_) => [const PopupMenuItem(value: 'edit', child: Text('Edit')), const PopupMenuItem(value: 'delete', child: Text('Delete', style: TextStyle(color: Colors.red)))]),
                  ]),
                  onTap: () => _openSheet(existing: t),
                ),
              );
            }),
          ])),
        ],
      ),
      floatingActionButton: FloatingActionButton(heroTag: 'expense_fab', onPressed: () => _openSheet(), child: const Icon(Icons.add)),
    );
  }

  Widget _summaryCol(IconData icon, String title, double amount, Color color) => Column(children: [Row(children: [Icon(icon, color: color, size: 16), const SizedBox(width: 4), Text(title, style: const TextStyle(color: Colors.white70, fontSize: 12))]), Text('₹${amount.toStringAsFixed(0)}', style: TextStyle(color: color, fontSize: 18, fontWeight: FontWeight.bold))]);
}

// (AddTransactionSheet remains the same as before)
class AddTransactionSheet extends StatefulWidget {
  final Map<String, dynamic>? existing;
  const AddTransactionSheet({super.key, this.existing});
  @override State<AddTransactionSheet> createState() => _AddTransactionSheetState();
}

class _AddTransactionSheetState extends State<AddTransactionSheet> {
  final _amount = TextEditingController(); final _note = TextEditingController();
  String _type = 'expense'; String _category = 'Food'; DateTime _date = DateTime.now();
  final _expenseCats = ['Food', 'Transport', 'Shopping', 'Bills', 'Entertainment', 'Health', 'Other'];
  final _incomeCats = ['Salary', 'Freelance', 'Investment', 'Gift', 'Other'];

  @override void initState() {
    super.initState();
    if (widget.existing != null) { final e = widget.existing!; _amount.text = '${e['amount']}'; _note.text = e['note'] ?? ''; _type = e['type']; _category = e['category']; _date = DateTime.parse(e['date']); }
  }
  @override void dispose() { _amount.dispose(); _note.dispose(); super.dispose(); }
  Future<void> _pickDate() async { final p = await showDatePicker(context: context, initialDate: _date, firstDate: DateTime(2020), lastDate: DateTime(2100)); if (p != null) setState(() => _date = p); }

  Future<void> _save() async {
    final amt = double.tryParse(_amount.text);
    if (amt == null || amt <= 0) return;
    if (widget.existing != null) await DB.updateTransaction(widget.existing!['id'], amt, _type, _category, _note.text.trim().isEmpty ? null : _note.text.trim(), fmtDate(_date));
    else await DB.addTransaction(amt, _type, _category, _note.text.trim().isEmpty ? null : _note.text.trim(), fmtDate(_date));
    if (mounted) Navigator.pop(context, true);
  }

  @override Widget build(BuildContext context) {
    final cats = _type == 'expense' ? _expenseCats : _incomeCats;
    if (!cats.contains(_category)) _category = cats[0];
    return Padding(padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.of(context).viewInsets.bottom + 16), child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(widget.existing == null ? 'Add Transaction' : 'Edit Transaction', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold), textAlign: TextAlign.center),
      const SizedBox(height: 16),
      SegmentedButton<String>(segments: const [ButtonSegment(value: 'expense', label: Text('Expense'), icon: Icon(Icons.arrow_upward)), ButtonSegment(value: 'income', label: Text('Income'), icon: Icon(Icons.arrow_downward))], selected: {_type}, onSelectionChanged: (s) => setState(() => _type = s.first)),
      const SizedBox(height: 16),
      TextField(controller: _amount, keyboardType: const TextInputType.numberWithOptions(decimal: true), style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold), decoration: const InputDecoration(prefixText: '₹ ', labelText: 'Amount', border: OutlineInputBorder())),
      const SizedBox(height: 16),
      DropdownButtonFormField<String>(value: _category, decoration: const InputDecoration(labelText: 'Category', border: OutlineInputBorder()), items: cats.map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(), onChanged: (v) => setState(() => _category = v!)),
      const SizedBox(height: 16),
      TextField(controller: _note, decoration: const InputDecoration(labelText: 'Note (Optional)', border: OutlineInputBorder())),
      const SizedBox(height: 16),
      Row(children: [Expanded(child: Text('Date: ${fmtDate(_date)}')), TextButton.icon(onPressed: _pickDate, icon: const Icon(Icons.event), label: const Text('Change'))]),
      const SizedBox(height: 24),
      FilledButton(style: FilledButton.styleFrom(backgroundColor: _type == 'income' ? Colors.green : Theme.of(context).colorScheme.primary, minimumSize: const Size.fromHeight(50)), onPressed: _save, child: Text(widget.existing == null ? 'Save' : 'Update')),
    ]));
  }
}
