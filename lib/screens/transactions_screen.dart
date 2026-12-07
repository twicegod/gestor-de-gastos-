import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../main.dart';
import '../models/expense.dart';
import '../providers/expense_provider.dart';
import 'add_expense_screen.dart';

enum _Period { daily, weekly, monthly, all }

enum _SortOrder { dateDesc, dateAsc, amountDesc, amountAsc }

class TransactionsScreen extends StatefulWidget {
  const TransactionsScreen({super.key});

  @override
  State<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends State<TransactionsScreen> {
  _Period _period = _Period.monthly;
  _SortOrder _sort = _SortOrder.dateDesc;
  DateTime _refDate = DateTime.now();
  String? _filterCatId;
  bool _searching = false;
  String _searchQuery = '';
  final _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _clearSearch() {
    setState(() {
      _searching = false;
      _searchQuery = '';
      _searchCtrl.clear();
    });
  }

  List<Expense> _filter(List<Expense> all) {
    return all.where((e) {
      final matchCat = _filterCatId == null || e.categoryId == _filterCatId;
      bool matchPeriod;
      switch (_period) {
        case _Period.daily:
          matchPeriod = e.date.year == _refDate.year &&
              e.date.month == _refDate.month &&
              e.date.day == _refDate.day;
        case _Period.weekly:
          final start = _refDate.subtract(Duration(days: _refDate.weekday - 1));
          final startDay = DateTime(start.year, start.month, start.day);
          final endDay = startDay.add(const Duration(days: 7));
          matchPeriod = !e.date.isBefore(startDay) && e.date.isBefore(endDay);
        case _Period.monthly:
          matchPeriod = e.date.year == _refDate.year && e.date.month == _refDate.month;
        case _Period.all:
          matchPeriod = true;
      }
      return matchCat && matchPeriod;
    }).toList()
      ..sort((a, b) {
        switch (_sort) {
          case _SortOrder.dateDesc:
            return b.date.compareTo(a.date);
          case _SortOrder.dateAsc:
            return a.date.compareTo(b.date);
          case _SortOrder.amountDesc:
            return b.amount.compareTo(a.amount);
          case _SortOrder.amountAsc:
            return a.amount.compareTo(b.amount);
        }
      });
  }

  void _prevPeriod() {
    setState(() {
      switch (_period) {
        case _Period.daily:
          _refDate = _refDate.subtract(const Duration(days: 1));
        case _Period.weekly:
          _refDate = _refDate.subtract(const Duration(days: 7));
        case _Period.monthly:
          _refDate = DateTime(_refDate.year, _refDate.month - 1);
        case _Period.all:
          break;
      }
    });
  }

  void _nextPeriod() {
    final now = DateTime.now();
    setState(() {
      switch (_period) {
        case _Period.daily:
          final next = _refDate.add(const Duration(days: 1));
          if (!next.isAfter(now)) _refDate = next;
        case _Period.weekly:
          final next = _refDate.add(const Duration(days: 7));
          if (!next.isAfter(now)) _refDate = next;
        case _Period.monthly:
          final next = DateTime(_refDate.year, _refDate.month + 1);
          if (!next.isAfter(now)) _refDate = next;
        case _Period.all:
          break;
      }
    });
  }

  String get _periodLabel {
    switch (_period) {
      case _Period.daily:
        final now = DateTime.now();
        if (_refDate.year == now.year && _refDate.month == now.month && _refDate.day == now.day) return 'Hoy';
        if (_refDate.year == now.year && _refDate.month == now.month && _refDate.day == now.day - 1) return 'Ayer';
        return DateFormat('d MMM yyyy', 'es').format(_refDate);
      case _Period.weekly:
        final start = _refDate.subtract(Duration(days: _refDate.weekday - 1));
        final end = start.add(const Duration(days: 6));
        return '${DateFormat('d MMM', 'es').format(start)} - ${DateFormat('d MMM', 'es').format(end)}';
      case _Period.monthly:
        return DateFormat('MMMM yyyy', 'es').format(_refDate);
      case _Period.all:
        return 'Todos los registros';
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ExpenseProvider>();
    final all = provider.allExpenses;
    final periodFiltered = _filter(all);
    final filtered = _searchQuery.isEmpty
        ? periodFiltered
        : periodFiltered.where((e) {
            final q = _searchQuery.toLowerCase();
            final catName = provider.categoryById(e.categoryId)?.name.toLowerCase() ?? '';
            return e.title.toLowerCase().contains(q) || catName.contains(q);
          }).toList();
    final fmt = NumberFormat.currency(locale: 'es', symbol: '\$', decimalDigits: 0);
    final totalGastos = filtered.where((e) => !e.isIncome).fold(0.0, (s, e) => s + e.amount);
    final totalIngresos = filtered.where((e) => e.isIncome).fold(0.0, (s, e) => s + e.amount);

    return Scaffold(
      appBar: AppBar(
        leading: _searching
            ? IconButton(
                icon: const Icon(Icons.arrow_back),
                onPressed: _clearSearch,
              )
            : null,
        title: _searching
            ? TextField(
                controller: _searchCtrl,
                autofocus: true,
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(
                  hintText: 'Buscar por descripción o categoría...',
                  hintStyle: TextStyle(color: Colors.white60),
                  border: InputBorder.none,
                ),
                onChanged: (v) => setState(() => _searchQuery = v),
              )
            : const Text('Transacciones'),
        actions: [
          if (!_searching)
            IconButton(
              icon: const Icon(Icons.search),
              onPressed: () => setState(() => _searching = true),
            ),
          if (!_searching)
            PopupMenuButton<String>(
              icon: const Icon(Icons.filter_list),
              onSelected: (v) => setState(() {
                switch (v) {
                  case 'dateDesc': _sort = _SortOrder.dateDesc;
                  case 'dateAsc': _sort = _SortOrder.dateAsc;
                  case 'amountDesc': _sort = _SortOrder.amountDesc;
                  case 'amountAsc': _sort = _SortOrder.amountAsc;
                  case 'clearCat': _filterCatId = null;
                }
              }),
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'clearCat', child: Text('Todas las categorías')),
                PopupMenuDivider(),
                PopupMenuItem(value: 'dateDesc', child: Text('Fecha descendente')),
                PopupMenuItem(value: 'dateAsc', child: Text('Fecha ascendente')),
                PopupMenuItem(value: 'amountDesc', child: Text('Mayor monto')),
                PopupMenuItem(value: 'amountAsc', child: Text('Menor monto')),
              ],
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => Navigator.push(
            context, MaterialPageRoute(builder: (_) => const AddExpenseScreen())),
        child: const Icon(Icons.add),
      ),
      body: Column(
        children: [
          // Pestañas de período
          Container(
            color: kPrimary,
            child: Row(
              children: _Period.values.map((p) {
                final label = switch (p) {
                  _Period.daily => 'Diario',
                  _Period.weekly => 'Semanal',
                  _Period.monthly => 'Mensual',
                  _Period.all => 'Todo',
                };
                final selected = _period == p;
                return Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => _period = p),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        border: selected
                            ? const Border(bottom: BorderSide(color: Colors.white, width: 3))
                            : null,
                      ),
                      child: Text(
                        label,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),

          // Navegador de fecha
          if (_period != _Period.all)
            Container(
              color: const Color(0xFF1976D2),
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(
                    icon: const Icon(Icons.chevron_left, color: Colors.white),
                    onPressed: _prevPeriod,
                    padding: EdgeInsets.zero,
                  ),
                  Expanded(
                    child: Text(
                      _periodLabel,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w500),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.chevron_right, color: Colors.white),
                    onPressed: _nextPeriod,
                    padding: EdgeInsets.zero,
                  ),
                ],
              ),
            ),

          // Filtro de categoría
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: FilterChip(
                    label: const Text('Todas', style: TextStyle(fontSize: 12)),
                    selected: _filterCatId == null,
                    onSelected: (_) => setState(() => _filterCatId = null),
                    visualDensity: VisualDensity.compact,
                  ),
                ),
                ...provider.categories.map((cat) => Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: FilterChip(
                        label: Text('${cat.icon} ${cat.name}',
                            style: const TextStyle(fontSize: 12)),
                        selected: _filterCatId == cat.id,
                        onSelected: (_) =>
                            setState(() => _filterCatId = cat.id),
                        visualDensity: VisualDensity.compact,
                      ),
                    )),
              ],
            ),
          ),

          // Cabecera de tabla
          Container(
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: const Row(
              children: [
                Expanded(flex: 3, child: Text('Fecha', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                Expanded(flex: 3, child: Text('Descripción', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                Expanded(flex: 2, child: Text('Monto', textAlign: TextAlign.right, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
              ],
            ),
          ),
          const Divider(height: 1),

          // Lista
          Expanded(
            child: filtered.isEmpty
                ? const Center(child: Text('Sin gastos en este período'))
                : ListView.separated(
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) => const Divider(height: 1, indent: 12, endIndent: 12),
                    itemBuilder: (context, i) {
                      final e = filtered[i];
                      final cat = provider.categoryById(e.categoryId);
                      return Dismissible(
                        key: Key(e.id),
                        direction: DismissDirection.endToStart,
                        background: Container(
                          color: Colors.red,
                          alignment: Alignment.centerRight,
                          padding: const EdgeInsets.only(right: 16),
                          child: const Icon(Icons.delete, color: Colors.white),
                        ),
                        confirmDismiss: (_) => showDialog<bool>(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            title: const Text('Eliminar gasto'),
                            content: Text('¿Eliminar "${e.title}"?'),
                            actions: [
                              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
                              FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Eliminar')),
                            ],
                          ),
                        ),
                        onDismissed: (_) => provider.deleteExpense(e.id),
                        child: InkWell(
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => AddExpenseScreen(expense: e),
                            ),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            child: Row(
                              children: [
                                Expanded(
                                  flex: 3,
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(DateFormat('d MMM yyyy', 'es').format(e.date),
                                          style: const TextStyle(fontSize: 12)),
                                      Text(e.paymentMethod,
                                          style: TextStyle(fontSize: 11, color: Theme.of(context).hintColor)),
                                    ],
                                  ),
                                ),
                                Expanded(
                                  flex: 3,
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(e.title,
                                          style: const TextStyle(fontSize: 12),
                                          overflow: TextOverflow.ellipsis),
                                      Text(cat?.name ?? '',
                                          style: TextStyle(fontSize: 11, color: Theme.of(context).hintColor)),
                                    ],
                                  ),
                                ),
                                Expanded(
                                  flex: 2,
                                  child: Text(
                                    '${e.isIncome ? '+' : '-'}${fmt.format(e.amount)}',
                                    textAlign: TextAlign.right,
                                    style: TextStyle(
                                        color: e.isIncome ? kIncome : kExpense,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),

          // Footer totales
          Container(
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              border: Border(
                  top: BorderSide(
                      color: Theme.of(context).dividerColor, width: 0.5)),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Registros', style: TextStyle(fontSize: 11, color: Theme.of(context).hintColor)),
                      Text('${filtered.length}', style: const TextStyle(fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      const Text('Gastos', style: TextStyle(fontSize: 11, color: kExpense)),
                      Text(fmt.format(totalGastos),
                          style: const TextStyle(fontWeight: FontWeight.bold, color: kExpense)),
                    ],
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      const Text('Ingresos', style: TextStyle(fontSize: 11, color: kIncome)),
                      Text(fmt.format(totalIngresos),
                          style: const TextStyle(fontWeight: FontWeight.bold, color: kIncome)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
