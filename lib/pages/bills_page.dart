import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../db.dart';
import '../models.dart';

class BillsPage extends StatefulWidget {
  const BillsPage({super.key});
  @override State<BillsPage> createState() => _BillsPageState();
}

class _BillsPageState extends State<BillsPage> {
  @override Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Bills & Groceries'),
          bottom: const TabBar(
            tabs: [
              Tab(icon: Icon(Icons.receipt_long), text: 'Bills'),
              Tab(icon: Icon(Icons.shopping_cart), text: 'Groceries'),
              Tab(icon: Icon(Icons.inventory_2), text: 'Pantry'),
            ],
          ),
        ),
        body: const TabBarView(children: [BillsTab(), GroceryTab(), PantryTab()]),
      ),
    );
  }
}

// ==========================================
// BILLS TAB
// ==========================================
class BillsTab extends StatefulWidget {
  const BillsTab({super.key});
  @override State<BillsTab> createState() => _BillsTabState();
}

class _BillsTabState extends State<BillsTab> {
  List<Map<String, dynamic>> _bills = [];
  bool _loading = true;

  @override void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    if (mounted) setState(() => _loading = true);
    try { _bills = await DB.getBills(); } catch (e) {} finally { if (mounted) setState(() => _loading = false); }
  }

  Future<void> _addBill() async {
    final nameCtrl = TextEditingController();
    final amtCtrl = TextEditingController();
    DateTime dueDate = DateTime.now().add(const Duration(days: 7));

    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Add Monthly Bill'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: nameCtrl, autofocus: true, decoration: const InputDecoration(labelText: 'Bill Name')),
            const SizedBox(height: 8),
            TextField(controller: amtCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Amount (₹)')),
            const SizedBox(height: 16),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Text('Due: ${DateFormat('d MMM').format(dueDate)}'),
              TextButton(onPressed: () async {
                final p = await showDatePicker(context: context, initialDate: dueDate, firstDate: DateTime.now(), lastDate: DateTime.now().add(const Duration(days: 365)));
                if (p != null) setDialogState(() => dueDate = p);
              }, child: const Text('Pick Date')),
            ])
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Add')),
          ],
        ),
      ),
    );

    if (ok == true && nameCtrl.text.isNotEmpty) {
      await DB.addBill(nameCtrl.text.trim(), double.tryParse(amtCtrl.text) ?? 0, fmtDate(dueDate));
      _load();
    }
  }

  @override Widget build(BuildContext context) {
    return Scaffold(
      body: _loading ? const Center(child: CircularProgressIndicator())
        : _bills.isEmpty ? const Center(child: Text('No bills added. Tap + to add one.'))
        : ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: _bills.length,
            itemBuilder: (_, i) {
              final b = _bills[i];
              final isPaid = b['is_paid'] == 1;
              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                color: isPaid ? Colors.green.withOpacity(0.1) : null,
                child: ListTile(
                  leading: CircleAvatar(backgroundColor: isPaid ? Colors.green : Colors.orange.withOpacity(0.2), child: Icon(isPaid ? Icons.check : Icons.receipt, color: isPaid ? Colors.white : Colors.orange)),
                  title: Text(b['name'], style: TextStyle(fontWeight: FontWeight.bold, decoration: isPaid ? TextDecoration.lineThrough : null)),
                  subtitle: Text('₹${b['amount']} · Due ${b['due_date']}'),
                  trailing: isPaid 
                    ? IconButton(icon: const Icon(Icons.delete, color: Colors.red, size: 20), onPressed: () async { await DB.deleteBill(b['id']); _load(); })
                    : FilledButton(style: FilledButton.styleFrom(backgroundColor: Colors.orange, padding: const EdgeInsets.symmetric(horizontal: 12)), onPressed: () async {
                        await DB.markBillPaid(b['id'], b['name'], (b['amount'] as num).toDouble());
                        _load();
                        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Bill paid & added to Expenses!')));
                      }, child: const Text('Pay')),
                ),
              );
            },
          ),
      floatingActionButton: FloatingActionButton(heroTag: 'bills_fab', onPressed: _addBill, child: const Icon(Icons.add)),
    );
  }
}

// ==========================================
// GROCERY TAB
// ==========================================
class GroceryTab extends StatefulWidget {
  const GroceryTab({super.key});
  @override State<GroceryTab> createState() => _GroceryTabState();
}

class _GroceryTabState extends State<GroceryTab> {
  List<Map<String, dynamic>> _items = [];
  Map<String, double?> _lastPrices = {};
  double _monthSpend = 0;
  bool _loading = true;

  @override void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    if (mounted) setState(() => _loading = true);
    try {
      _items = await DB.getGroceries();
      _lastPrices = {};
      for (var item in _items.where((i) => i['is_bought'] == 0)) {
        _lastPrices[item['name']] = await DB.getLastPrice(item['name']);
      }
      _monthSpend = await DB.getGrocerySpend(DateFormat('yyyy-MM').format(DateTime.now()));
    } catch (e) {} finally { if (mounted) setState(() => _loading = false); }
  }

  Future<void> _addOrEditItem({Map<String, dynamic>? existing}) async {
    final nameCtrl = TextEditingController(text: existing?['name'] ?? '');
    final qtyCtrl = TextEditingController(text: existing?['qty']?.toString() ?? '1');
    final priceCtrl = TextEditingController(text: existing?['price']?.toString() ?? '');
    String selectedUnit = existing?['unit'] ?? 'pcs';
    final units = ['pcs', 'g', 'kg', 'ml', 'L'];

    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(existing == null ? 'Add Item' : 'Edit Item'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: nameCtrl, autofocus: existing == null, decoration: const InputDecoration(labelText: 'Item Name')),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(flex: 2, child: TextField(controller: qtyCtrl, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Qty'))),
              const SizedBox(width: 8),
              Expanded(flex: 2, child: DropdownButtonFormField<String>(
                value: selectedUnit,
                decoration: const InputDecoration(labelText: 'Unit'),
                items: units.map((u) => DropdownMenuItem(value: u, child: Text(u))).toList(),
                onChanged: (v) => setDialogState(() => selectedUnit = v!),
              )),
              const SizedBox(width: 8),
              Expanded(flex: 3, child: TextField(controller: priceCtrl, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Price (₹)'))),
            ]),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Save')),
          ],
        ),
      ),
    );

    if (ok == true && nameCtrl.text.isNotEmpty) {
      final qty = double.tryParse(qtyCtrl.text) ?? 1.0;
      final price = double.tryParse(priceCtrl.text) ?? 0.0;
      if (existing == null) { await DB.addGrocery(nameCtrl.text.trim(), qty, selectedUnit, price); } 
      else { await DB.updateGrocery(existing['id'], nameCtrl.text.trim(), qty, selectedUnit, price); }
      _load();
    }
  }

  Future<void> _repeatLastMonth() async {
    final count = await DB.repeatLastMonthGroceries();
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(count > 0 ? '✅ Added $count items!' : 'No items found.')));
    _load();
  }

  @override Widget build(BuildContext context) {
    final unbought = _items.where((i) => i['is_bought'] == 0).toList();
    final bought = _items.where((i) => i['is_bought'] == 1).toList();
    final grandTotal = unbought.fold<double>(0, (sum, item) => sum + (((item['qty'] ?? 1) as num) * ((item['price'] ?? 0) as num)));

    return Scaffold(
      body: _loading ? const Center(child: CircularProgressIndicator())
        : Column(
            children: [
              // Analytics Header
              Container(
                padding: const EdgeInsets.all(16),
                color: Colors.green.withOpacity(0.1),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Row(children: [
                      Icon(Icons.analytics, color: Colors.green),
                      SizedBox(width: 8),
                      Text('Spent on groceries this month:', style: TextStyle(fontWeight: FontWeight.bold)),
                    ]),
                    Text('₹${_monthSpend.toStringAsFixed(0)}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.green)),
                  ],
                ),
              ),
              
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Text('Current List', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                      Text('Est. Total: ₹${grandTotal.toStringAsFixed(0)}', style: const TextStyle(color: Colors.blue, fontWeight: FontWeight.bold)),
                    ]),
                    OutlinedButton.icon(onPressed: _repeatLastMonth, icon: const Icon(Icons.history, size: 16), label: const Text('Repeat Last Month')),
                  ],
                ),
              ),

              if (unbought.isNotEmpty)
                Container(
                  margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
                  decoration: BoxDecoration(color: Colors.grey.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
                  child: const Row(children: [
                    Expanded(flex: 4, child: Text('Item', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                    Expanded(flex: 2, child: Text('Qty', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12), textAlign: TextAlign.center)),
                    Expanded(flex: 3, child: Text('Price', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12), textAlign: TextAlign.right)),
                    Expanded(flex: 3, child: Text('Total', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12), textAlign: TextAlign.right)),
                    SizedBox(width: 40),
                  ]),
                ),

              Expanded(
                child: _items.isEmpty
                  ? const Center(child: Text('Grocery list is empty.'))
                  : ListView(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      children: [
                        ...unbought.map((item) => _buildRow(item)),
                        if (bought.isNotEmpty) ...[
                          const Divider(height: 32),
                          const Text('Bought Items', style: TextStyle(color: Colors.grey, fontWeight: FontWeight.bold)),
                          const SizedBox(height: 8),
                          ...bought.map((item) => _buildRow(item)),
                          TextButton(onPressed: () async { await DB.clearBoughtGroceries(); _load(); }, child: const Text('Clear Bought Items', style: TextStyle(color: Colors.red))),
                        ]
                      ],
                    ),
              ),
            ],
          ),
      floatingActionButton: FloatingActionButton(heroTag: 'grocery_fab', onPressed: () => _addOrEditItem(), child: const Icon(Icons.add)),
    );
  }

  Widget _buildRow(Map<String, dynamic> item) {
    final isBought = item['is_bought'] == 1;
    final qty = ((item['qty'] ?? 1) as num).toDouble();
    final price = ((item['price'] ?? 0) as num).toDouble();
    final total = qty * price;
    final lastPrice = _lastPrices[item['name']];
    
    String priceIndicator = '';
    Color? priceColor;
    if (lastPrice != null && !isBought) {
      if (price > lastPrice) { priceIndicator = ' 🔺'; priceColor = Colors.red; }
      else if (price < lastPrice) { priceIndicator = ' 🔻'; priceColor = Colors.green; }
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 4),
      color: isBought ? Colors.grey.withOpacity(0.05) : null,
      child: InkWell(
        onTap: isBought ? null : () => _addOrEditItem(existing: item),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
          child: Row(children: [
            GestureDetector(onTap: () async { await DB.toggleGrocery(item['id'], !isBought); _load(); }, child: Icon(isBought ? Icons.check_circle : Icons.radio_button_unchecked, color: isBought ? Colors.green : Colors.grey)),
            const SizedBox(width: 8),
            Expanded(flex: 4, child: Text(item['name'], style: TextStyle(decoration: isBought ? TextDecoration.lineThrough : null, fontWeight: FontWeight.w600))),
            Expanded(flex: 2, child: Text('${qty % 1 == 0 ? qty.toInt() : qty} ${item['unit'] ?? 'pcs'}', textAlign: TextAlign.center, style: TextStyle(color: isBought ? Colors.grey : null))),
            Expanded(flex: 3, child: Text('₹${price.toStringAsFixed(0)}$priceIndicator', textAlign: TextAlign.right, style: TextStyle(color: priceColor, fontWeight: priceIndicator.isNotEmpty ? FontWeight.bold : null))),
            Expanded(flex: 3, child: Text('₹${total.toStringAsFixed(0)}', textAlign: TextAlign.right, style: TextStyle(fontWeight: FontWeight.bold, decoration: isBought ? TextDecoration.lineThrough : null))),
            SizedBox(width: 40, child: IconButton(icon: const Icon(Icons.close, size: 16, color: Colors.grey), onPressed: () async { await DB.deleteGrocery(item['id']); _load(); })),
          ]),
        ),
      ),
    );
  }
}

// ==========================================
// PANTRY TAB
// ==========================================
class PantryTab extends StatefulWidget {
  const PantryTab({super.key});
  @override State<PantryTab> createState() => _PantryTabState();
}

class _PantryTabState extends State<PantryTab> {
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;

  @override void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    if (mounted) setState(() => _loading = true);
    try { _items = await DB.getPantry(); } catch (e) {} finally { if (mounted) setState(() => _loading = false); }
  }

  Future<void> _addItem() async {
    final nameCtrl = TextEditingController();
    final qtyCtrl = TextEditingController(text: '1');
    String selectedUnit = 'pcs';
    final units = ['pcs', 'g', 'kg', 'ml', 'L'];

    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Add to Pantry'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: nameCtrl, autofocus: true, decoration: const InputDecoration(labelText: 'Item Name')),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(child: TextField(controller: qtyCtrl, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Qty'))),
              const SizedBox(width: 8),
              Expanded(child: DropdownButtonFormField<String>(
                value: selectedUnit,
                decoration: const InputDecoration(labelText: 'Unit'),
                items: units.map((u) => DropdownMenuItem(value: u, child: Text(u))).toList(),
                onChanged: (v) => setDialogState(() => selectedUnit = v!),
              )),
            ]),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Add')),
          ],
        ),
      ),
    );

    if (ok == true && nameCtrl.text.isNotEmpty) {
      await DB.addPantryItem(nameCtrl.text.trim(), double.tryParse(qtyCtrl.text) ?? 1.0, selectedUnit);
      _load();
    }
  }

  Future<void> _updateQty(Map<String, dynamic> item, double change) async {
    final newQty = ((item['qty'] as num) + change).toDouble();
    if (newQty < 0) return;
    await DB.updatePantryQty(item['id'], newQty);
    _load();
  }

  @override Widget build(BuildContext context) {
    return Scaffold(
      body: _loading ? const Center(child: CircularProgressIndicator())
        : _items.isEmpty ? const Center(child: Text('Pantry is empty. Tap + to add stock.'))
        : ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: _items.length,
            itemBuilder: (_, i) {
              final item = _items[i];
              final qty = (item['qty'] as num).toDouble();
              final isLow = qty <= 1;
              
              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: Icon(Icons.inventory_2, color: isLow ? Colors.orange : Colors.blue),
                  title: Text(item['name'], style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text('$qty ${item['unit']} in stock', style: TextStyle(color: isLow ? Colors.red : Colors.grey)),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(icon: const Icon(Icons.remove_circle_outline, color: Colors.red), onPressed: () => _updateQty(item, -1)),
                      Text('${qty % 1 == 0 ? qty.toInt() : qty}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                      IconButton(icon: const Icon(Icons.add_circle_outline, color: Colors.green), onPressed: () => _updateQty(item, 1)),
                    ],
                  ),
                ),
              );
            },
          ),
      floatingActionButton: FloatingActionButton(heroTag: 'pantry_fab', onPressed: _addItem, child: const Icon(Icons.add)),
    );
  }
}
