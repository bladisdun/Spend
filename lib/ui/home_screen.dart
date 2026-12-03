import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../data/app_state.dart';
import '../data/models.dart';
import 'add_screen.dart';
import 'settings_screen.dart';
import 'widgets.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const MonthBar(),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: 'Ajustes',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => Navigator.push(
                context, MaterialPageRoute(builder: (_) => const SettingsScreen())),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 96),
        children: [
          Card(
            margin: const EdgeInsets.all(16),
            color: scheme.primaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Balance del mes', style: Theme.of(context).textTheme.labelLarge),
                const SizedBox(height: 4),
                Text(formatMoney(s.balance),
                    style: Theme.of(context)
                        .textTheme
                        .headlineLarge
                        ?.copyWith(fontWeight: FontWeight.bold)),
                const SizedBox(height: 16),
                Row(children: [
                  _Stat(label: 'Ingresos', value: s.income, icon: Icons.arrow_downward, color: Colors.green.shade700),
                  _Stat(label: 'Gastos', value: s.expense, icon: Icons.arrow_upward, color: Colors.red.shade700),
                ]),
              ]),
            ),
          ),
          if (s.txns.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 48),
              child: EmptyState(
                  icon: Icons.receipt_long_outlined,
                  text: 'Aún no hay movimientos este mes.\nToca + para registrar el primero.'),
            )
          else
            for (final t in s.txns) _TxnTile(t),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  final String label;
  final int value;
  final IconData icon;
  final Color color;
  const _Stat({required this.label, required this.value, required this.icon, required this.color});

  @override
  Widget build(BuildContext context) => Expanded(
        child: Row(children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 6),
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: Theme.of(context).textTheme.labelSmall),
            Text(formatMoney(value), style: const TextStyle(fontWeight: FontWeight.w600)),
          ]),
        ]),
      );
}

class _TxnTile extends StatelessWidget {
  final Txn t;
  const _TxnTile(this.t);

  @override
  Widget build(BuildContext context) {
    final s = context.read<AppState>();
    final cat = s.category(t.categoryId);
    final isExpense = t.type == TxType.expense;
    return Dismissible(
      key: ValueKey('tx${t.id}'),
      direction: DismissDirection.endToStart,
      background: Container(
        color: Theme.of(context).colorScheme.errorContainer,
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        child: const Icon(Icons.delete_outline),
      ),
      onDismissed: (_) {
        s.deleteTxn(t.id!);
        ScaffoldMessenger.of(context)
          ..clearSnackBars()
          ..showSnackBar(SnackBar(
            content: const Text('Movimiento eliminado'),
            action: SnackBarAction(
                label: 'Deshacer',
                onPressed: () => s.saveTxn(Txn(
                    amount: t.amount,
                    type: t.type,
                    categoryId: t.categoryId,
                    date: t.date,
                    note: t.note))),
          ));
      },
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: (cat?.colorValue ?? Colors.grey).withValues(alpha: 0.18),
          child: Icon(cat?.iconData ?? Icons.category, color: cat?.colorValue),
        ),
        title: Text(t.note.isNotEmpty ? t.note : (cat?.name ?? 'Sin categoría')),
        subtitle: Text('${cat?.name ?? ''} · ${DateFormat('d MMM', 'es_CO').format(t.date)}'),
        trailing: Text(
          '${isExpense ? '-' : '+'}${formatMoney(t.amount)}',
          style: TextStyle(
              fontWeight: FontWeight.w600,
              color: isExpense ? Colors.red.shade600 : Colors.green.shade700),
        ),
        onTap: () => Navigator.push(
            context, MaterialPageRoute(builder: (_) => AddScreen(editing: t))),
      ),
    );
  }
}
