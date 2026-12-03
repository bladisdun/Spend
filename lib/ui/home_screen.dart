import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/app_state.dart';
import '../data/models.dart';
import '../data/recurring.dart';
import '../data/yield.dart' show dateOnly;
import 'add_screen.dart';
import 'recurring_screen.dart';
import 'settings_screen.dart';
import 'shell_nav.dart';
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
              title: 'Patrimonio total',
              total: s.totalBalance,
              tabs: [
                for (var i = 0; i < s.wallets.length && i < 2; i++)
                  PocketTab(s.wallets[i].name, s.balanceOfWallet(s.wallets[i]),
                      i == 0 ? Tk.warn : Tk.expense),
              ],
              hidden: s.hideBalance,
              onToggleHidden: s.toggleHideBalance,
              onSeeAll: () => shellTab.value = ShellTab.wallets,
            ),
            const SizedBox(height: Tk.s4),
            Row(children: [
              _MonthStat(label: 'Ingresos', value: s.income, color: Tk.income, hidden: s.hideBalance),
              const SizedBox(width: Tk.s3),
              _MonthStat(label: 'Gastos', value: s.expense, color: Tk.expense, hidden: s.hideBalance),
            ]),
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
          if (s.pendingTotal > 0 || s.dueRecurrings.isNotEmpty) const _PendingTile(),
          if (s.budgetLimit > 0) const _BudgetTile(),
          if (s.monthYield >= 1) const _YieldTile(),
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
    final isTransfer = t.type == TxType.transfer;
    final text = Theme.of(context).textTheme;
    final multiWallet = s.wallets.length > 1;
    final route = isTransfer
        ? '${s.pocketLabel(t.pocketId)} → ${s.pocketLabel(t.toPocketId ?? t.pocketId)}'
        : null;
    final subtitle = isTransfer
        ? route!
        : [
            if (t.note.isNotEmpty) cat?.name ?? '',
            if (multiWallet) s.pocketLabel(t.pocketId),
          ].where((e) => e.isNotEmpty).join(' · ');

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
                        pocketId: t.pocketId,
                        toPocketId: t.toPocketId,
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
                  if (isTransfer)
                    Container(
                      width: 44,
                      height: 44,
                      decoration: const BoxDecoration(color: Tk.chip, shape: BoxShape.circle),
                      child: const Icon(Icons.swap_horiz, color: Tk.ink),
                    )
                  else
                    CategoryDot(cat),
                  const SizedBox(width: Tk.s3),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(
                          isTransfer
                              ? (t.note.isNotEmpty ? t.note : 'Transferencia')
                              : (t.note.isNotEmpty ? t.note : (cat?.name ?? 'Sin categoría')),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.titleSmall),
                      if (subtitle.isNotEmpty)
                        Text(subtitle,
                            maxLines: 1, overflow: TextOverflow.ellipsis, style: text.bodySmall),
                    ]),
                  ),
                  const SizedBox(width: Tk.s2),
                  Text(
                      '${isTransfer ? '' : (isExpense ? '-' : '+')}${formatMoney(t.amount)}',
                      style: text.titleSmall?.copyWith(
                          color: (isExpense || isTransfer) ? Tk.ink : Tk.incomeText)),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MonthStat extends StatelessWidget {
  final String label;
  final int value;
  final Color color;
  final bool hidden;
  const _MonthStat({required this.label, required this.value, required this.color, required this.hidden});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: Tk.s4, vertical: Tk.s3),
        decoration: Tk.tile(),
        child: Row(children: [
          Container(width: 10, height: 10, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
          const SizedBox(width: Tk.s2),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('$label del mes', style: text.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
              FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(hidden ? '••••••' : formatMoney(value), style: text.titleSmall)),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _YieldTile extends StatelessWidget {
  const _YieldTile();

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final text = Theme.of(context).textTheme;
    return Container(
      margin: const EdgeInsets.fromLTRB(Tk.s4, 0, Tk.s4, Tk.s3),
      padding: const EdgeInsets.all(Tk.s3),
      decoration: Tk.tile(color: Tk.chip),
      child: Row(children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(color: Tk.income.withValues(alpha: 0.25), shape: BoxShape.circle),
          child: const Icon(Icons.trending_up, color: Tk.incomeText),
        ),
        const SizedBox(width: Tk.s3),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Rendimientos del mes', style: text.titleSmall),
            Text('Según la tasa de cada bolsillo', style: text.bodySmall),
          ]),
        ),
        Text(s.hideBalance ? '••••' : '+${formatMoney(s.monthYield.round())}',
            style: text.titleSmall?.copyWith(color: Tk.incomeText)),
      ]),
    );
  }
}

/// "Por pagar este mes": suscripciones y recurrentes que aún no se han confirmado.
class _PendingTile extends StatelessWidget {
  const _PendingTile();

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final text = Theme.of(context).textTheme;
    final occ = s.monthOccurrences;
    final today = DateTime.now();
    final dueNow = s.dueRecurrings;
    final shown = occ.take(3).toList();
    return Container(
      margin: const EdgeInsets.fromLTRB(Tk.s4, 0, Tk.s4, Tk.s3),
      decoration: Tk.tile(color: Tk.chip),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        InkWell(
          borderRadius: BorderRadius.circular(Tk.rTile),
          onTap: () => openRecurringScreen(context),
          child: Padding(
            padding: const EdgeInsets.all(Tk.s4),
            child: Row(children: [
              const Icon(Icons.autorenew),
              const SizedBox(width: Tk.s3),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Por pagar este mes', style: text.titleSmall),
                  Text(
                      dueNow.isEmpty
                          ? '${occ.length} ${occ.length == 1 ? 'cobro pendiente' : 'cobros pendientes'}'
                          : '${dueNow.length} ${dueNow.length == 1 ? 'espera' : 'esperan'} tu confirmación',
                      style: text.bodySmall?.copyWith(
                          color: dueNow.isEmpty ? Tk.inkSoft : Tk.expenseText,
                          fontWeight: dueNow.isEmpty ? FontWeight.w500 : FontWeight.w700)),
                ]),
              ),
              Text(s.hideBalance ? '••••' : formatMoney(s.pendingTotal), style: text.titleSmall),
              const Icon(Icons.chevron_right, color: Tk.inkSoft),
            ]),
          ),
        ),
        for (final o in shown)
          Padding(
            padding: const EdgeInsets.fromLTRB(Tk.s4, 0, Tk.s2, Tk.s2),
            child: Row(children: [
              Expanded(
                child: Text(
                    '${o.recurring.name} · ${dueLabel(o.date, today)}',
                    style: text.bodyMedium, maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
              if (!dateOnly(o.date).isAfter(dateOnly(today)) && o.recurring.id != null && o.date == o.recurring.nextDue)
                TextButton(
                  onPressed: () => showRegisterPayment(context, o.recurring),
                  child: const Text('Registrar'),
                )
              else
                Padding(
                  padding: const EdgeInsets.only(right: Tk.s2),
                  child: Text(s.hideBalance ? '••••' : formatMoney(o.recurring.amount), style: text.bodyMedium),
                ),
            ]),
          ),
        if (occ.length > shown.length)
          Padding(
            padding: const EdgeInsets.fromLTRB(Tk.s4, 0, Tk.s4, Tk.s3),
            child: Text('y ${occ.length - shown.length} más', style: text.bodySmall),
          ),
        const SizedBox(height: Tk.s2),
      ]),
    );
  }
}
