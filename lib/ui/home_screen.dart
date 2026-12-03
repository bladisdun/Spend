import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/app_state.dart';
import '../data/models.dart';
import 'add_screen.dart';
import 'settings_screen.dart';
import 'theme.dart';
import 'widgets.dart';

void openAdd(BuildContext context, {Txn? editing, TxType type = TxType.expense}) =>
    Navigator.push(
        context, MaterialPageRoute(builder: (_) => AddScreen(editing: editing, initialType: type)));

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final groups = <String, List<Txn>>{};
    for (final t in s.txns) {
      groups.putIfAbsent(dayLabel(t.date), () => []).add(t);
    }

    return Scaffold(
      appBar: AppBar(
        title: const MonthPill(),
        centerTitle: false,
        titleSpacing: Tk.s2,
        actions: [
          RoundIconButton(
            icon: Icons.settings_outlined,
            tooltip: 'Ajustes',
            onPressed: () => Navigator.push(
                context, MaterialPageRoute(builder: (_) => const SettingsScreen())),
          ),
        ],
      ),
      body: SheetPage(
        header: Padding(
          padding: const EdgeInsets.fromLTRB(Tk.s4, Tk.s2, Tk.s4, Tk.s5),
          child: Column(children: [
            PocketCard(
              balance: s.balance,
              income: s.income,
              expense: s.expense,
              hidden: s.hideBalance,
              onToggleHidden: s.toggleHideBalance,
            ),
            const SizedBox(height: Tk.s4),
            Row(children: [
              Expanded(
                  child: PillButton(
                      label: 'Gasto',
                      icon: Icons.remove_circle,
                      onPressed: () => openAdd(context, type: TxType.expense))),
              const SizedBox(width: Tk.s3),
              Expanded(
                  child: PillButton(
                      label: 'Ingreso',
                      icon: Icons.add_circle,
                      onPressed: () => openAdd(context, type: TxType.income))),
            ]),
          ]),
        ),
        children: [
          if (s.budgetLimit > 0) const _BudgetTile(),
          SheetTitle('Movimientos',
              trailing: s.txns.isEmpty
                  ? null
                  : Text('${s.txns.length}', style: Theme.of(context).textTheme.bodySmall)),
          if (s.txns.isEmpty)
            const SizedBox(
              height: 220,
              child: EmptyState(
                  icon: Icons.receipt_long_outlined,
                  text: 'Aún no hay movimientos este mes.\nToca Gasto o Ingreso para registrar el primero.'),
            )
          else
            for (final e in groups.entries) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(Tk.s5, Tk.s2, Tk.s5, Tk.s1),
                child: Text(e.key, style: Theme.of(context).textTheme.bodySmall),
              ),
              for (final t in e.value) _TxnTile(t),
            ],
        ],
      ),
    );
  }
}

class _BudgetTile extends StatelessWidget {
  const _BudgetTile();

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final ratio = s.budgetSpent / s.budgetLimit;
    final color = ratio > 1 ? Tk.danger : (ratio >= 0.8 ? Tk.warn : Tk.ink);
    return Container(
      margin: const EdgeInsets.fromLTRB(Tk.s4, 0, Tk.s4, Tk.s3),
      padding: const EdgeInsets.all(Tk.s4),
      decoration: Tk.tile(color: Tk.chip),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text('Presupuesto del mes', style: Theme.of(context).textTheme.titleSmall),
          Text(formatMoney(s.budgetLimit), style: Theme.of(context).textTheme.titleSmall),
        ]),
        const SizedBox(height: Tk.s3),
        Semantics(
            label: 'Usado ${(ratio * 100).round()} por ciento del presupuesto',
            child: LimitBar(ratio: ratio, color: color)),
        const SizedBox(height: Tk.s2),
        Text('Gastado ${formatMoney(s.budgetSpent)}', style: Theme.of(context).textTheme.bodySmall),
      ]),
    );
  }
}

class _TxnTile extends StatelessWidget {
  final Txn t;
  const _TxnTile(this.t);

  @override
  Widget build(BuildContext context) {
    final s = context.read<AppState>();
    final cat = s.category(t.categoryId);
    final isExpense = t.type == TxType.expense;
    final text = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Tk.s4, vertical: Tk.s1),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(Tk.rTile),
        child: Dismissible(
          key: ValueKey('tx${t.id}'),
          direction: DismissDirection.endToStart,
          background: Container(
            color: Tk.danger,
            alignment: Alignment.centerRight,
            padding: const EdgeInsets.only(right: Tk.s6),
            child: const Icon(Icons.delete_outline, color: Colors.white),
          ),
          onDismissed: (_) {
            s.deleteTxn(t.id!);
            ScaffoldMessenger.of(context)
              ..clearSnackBars()
              ..showSnackBar(SnackBar(
                content: const Text('Movimiento eliminado'),
                action: SnackBarAction(
                    label: 'Deshacer',
                    textColor: Tk.income,
                    onPressed: () => s.saveTxn(Txn(
                        amount: t.amount,
                        type: t.type,
                        categoryId: t.categoryId,
                        date: t.date,
                        note: t.note))),
              ));
          },
          child: Material(
            color: Tk.surface,
            child: InkWell(
              onTap: () => openAdd(context, editing: t),
              child: Container(
                constraints: const BoxConstraints(minHeight: 68),
                padding: const EdgeInsets.symmetric(horizontal: Tk.s3, vertical: Tk.s3),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(Tk.rTile),
                  border: Border.all(color: Tk.line),
                ),
                child: Row(children: [
                  CategoryDot(cat),
                  const SizedBox(width: Tk.s3),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(t.note.isNotEmpty ? t.note : (cat?.name ?? 'Sin categoría'),
                          maxLines: 1, overflow: TextOverflow.ellipsis, style: text.titleSmall),
                      if (t.note.isNotEmpty)
                        Text(cat?.name ?? '', style: text.bodySmall),
                    ]),
                  ),
                  const SizedBox(width: Tk.s2),
                  Text('${isExpense ? '-' : '+'}${formatMoney(t.amount)}',
                      style: text.titleSmall?.copyWith(
                          color: isExpense ? Tk.ink : Tk.incomeText)),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
