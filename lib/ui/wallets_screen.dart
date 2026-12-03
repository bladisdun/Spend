import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/app_state.dart';
import '../data/models.dart';
import '../data/yield.dart';
import 'theme.dart';
import 'wallet_forms.dart';
import 'widgets.dart';

class WalletsScreen extends StatelessWidget {
  const WalletsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final text = Theme.of(context).textTheme;
    String fmt(int v) => s.hideBalance ? '••••••' : formatMoney(v);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Carteras'),
        centerTitle: false,
        actions: [
          RoundIconButton(
            icon: Icons.add,
            tooltip: 'Nueva cartera',
            onPressed: () => showWalletDialog(context),
          ),
        ],
      ),
      body: SheetPage(
        header: Padding(
          padding: const EdgeInsets.fromLTRB(Tk.s5, Tk.s4, Tk.s5, Tk.s6),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Patrimonio total', style: text.bodyMedium?.copyWith(color: Tk.inkSoft)),
            const SizedBox(height: Tk.s1),
            FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(fmt(s.totalBalance), style: text.headlineLarge)),
            const SizedBox(height: Tk.s4),
            Row(children: [
              _Stat(label: 'Tengo', value: fmt(s.assets), color: Tk.income),
              const SizedBox(width: Tk.s6),
              _Stat(label: 'Debo', value: fmt(s.debts), color: Tk.expense),
            ]),
          ]),
        ),
        children: [
          const SheetTitle('Mis carteras'),
          for (final w in s.wallets) _WalletCard(w),
          Padding(
            padding: const EdgeInsets.fromLTRB(Tk.s4, Tk.s2, Tk.s4, 0),
            child: OutlinedButton.icon(
              onPressed: () => showWalletDialog(context),
              icon: const Icon(Icons.add),
              label: const Text('Agregar cartera'),
              style: OutlinedButton.styleFrom(
                foregroundColor: Tk.ink,
                side: const BorderSide(color: Tk.line),
                shape: const StadiumBorder(),
                minimumSize: const Size.fromHeight(Tk.minTouch),
                textStyle: const TextStyle(
                    fontFamily: 'PlusJakartaSans', fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  const _Stat({required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Row(children: [
      Container(width: 10, height: 10, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
      const SizedBox(width: Tk.s2),
      Text('$label ', style: text.bodyMedium?.copyWith(color: Tk.inkSoft)),
      Text(value, style: text.titleSmall),
    ]);
  }
}

class _WalletCard extends StatelessWidget {
  final Wallet w;
  const _WalletCard(this.w);

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final text = Theme.of(context).textTheme;
    final pockets = s.pocketsOf(w.id!);
    final total = s.balanceOfWallet(w);
    String fmt(int v) => s.hideBalance ? '••••••' : formatMoney(v);

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: Tk.s4, vertical: Tk.s2),
      padding: const EdgeInsets.fromLTRB(Tk.s4, Tk.s3, Tk.s2, Tk.s2),
      decoration: Tk.tile(),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(color: w.colorValue, shape: BoxShape.circle),
            child: Icon(w.iconData, color: Colors.white, size: 22),
          ),
          const SizedBox(width: Tk.s3),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(w.name, style: text.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
              Text(w.kind.label, style: text.bodySmall),
            ]),
          ),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(w.isCredit ? fmt(s.creditUsed(w)) : fmt(total), style: text.titleMedium),
            if (w.isCredit) Text('de deuda', style: text.bodySmall),
          ]),
          IconButton(
            tooltip: 'Editar ${w.name}',
            icon: const Icon(Icons.more_vert, size: 20),
            constraints: const BoxConstraints(minWidth: Tk.minTouch, minHeight: Tk.minTouch),
            onPressed: () => showWalletDialog(context, initial: w),
          ),
        ]),
        if (w.isCredit) _CreditInfo(w) else ...[
          const SizedBox(height: Tk.s2),
          for (final p in pockets) _PocketRow(w, p),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => showPocketDialog(context, wallet: w),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Nuevo bolsillo'),
            ),
          ),
        ],
      ]),
    );
  }
}

class _CreditInfo extends StatelessWidget {
  final Wallet w;
  const _CreditInfo(this.w);

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final text = Theme.of(context).textTheme;
    final limit = w.creditLimit ?? 0;
    final used = s.creditUsed(w);
    final ratio = limit == 0 ? 0.0 : used / limit;
    final color = ratio > 1 ? Tk.danger : (ratio >= 0.8 ? Tk.warn : Tk.ink);
    final pocket = s.defaultPocketOf(w.id!);
    final available = limit - used;

    return Padding(
      padding: const EdgeInsets.fromLTRB(0, Tk.s3, Tk.s2, Tk.s2),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Semantics(
            label: 'Cupo usado ${(ratio * 100).round()} por ciento',
            child: LimitBar(ratio: ratio, color: color)),
        const SizedBox(height: Tk.s2),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(available >= 0 ? 'Disponible ${formatMoney(available)}' : 'Pasaste el cupo en ${formatMoney(-available)}',
              style: text.bodySmall?.copyWith(color: available < 0 ? Tk.danger : Tk.inkSoft)),
          Text('Cupo ${formatMoney(limit)}', style: text.bodySmall),
        ]),
        if (w.payDay != null || w.cutDay != null) ...[
          const SizedBox(height: Tk.s1),
          Text(
            [
              if (w.cutDay != null) 'Corte el día ${w.cutDay}',
              if (w.payDay != null) _payText(w.payDay!),
            ].join(' · '),
            style: text.bodySmall,
          ),
        ],
        if (pocket != null)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () => showPocketDialog(context, wallet: w, initial: pocket),
              child: const Text('Editar saldo inicial'),
            ),
          ),
      ]),
    );
  }

  String _payText(int day) {
    final d = daysUntilDayOfMonth(day);
    final when = d == 0 ? 'hoy' : (d == 1 ? 'mañana' : 'en $d días');
    return 'Pago el día $day ($when)';
  }
}

class _PocketRow extends StatelessWidget {
  final Wallet w;
  final Pocket p;
  const _PocketRow(this.w, this.p);

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final text = Theme.of(context).textTheme;
    final rate = s.currentRate(p.id!);
    final earned = (s.yieldTotals[p.id] ?? 0).round();
    String fmt(int v) => s.hideBalance ? '••••••' : formatMoney(v);

    final details = <String>[
      if (rate != null) '${formatRate(rate)} E.A.',
      if (p.maturity != null) _maturityText(p.maturity!),
      if (earned > 0) 'Rindió ${fmt(earned)}',
    ];

    return Semantics(
      button: true,
      label: '${p.isDefault ? 'Disponible' : p.name}, ${fmt(s.balanceOfPocket(p.id!))}. Toca para editar',
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => showPocketDialog(context, wallet: w, initial: p),
        child: Container(
          constraints: const BoxConstraints(minHeight: Tk.minTouch + 8),
          padding: const EdgeInsets.fromLTRB(Tk.s1, Tk.s2, Tk.s3, Tk.s2),
          child: Row(children: [
            Icon(
                p.isDefault
                    ? Icons.account_balance_wallet_outlined
                    : (p.maturity != null ? Icons.lock_clock_outlined : Icons.savings_outlined),
                size: 20,
                color: Tk.inkSoft),
            const SizedBox(width: Tk.s3),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(p.isDefault ? 'Disponible' : p.name, style: text.titleSmall),
                if (details.isNotEmpty)
                  Text(details.join(' · '), style: text.bodySmall),
              ]),
            ),
            Text(fmt(s.balanceOfPocket(p.id!)), style: text.titleSmall),
          ]),
        ),
      ),
    );
  }

  String _maturityText(DateTime m) {
    final d = dateOnly(m).difference(dateOnly(DateTime.now())).inDays;
    if (d < 0) return 'Vencido';
    if (d == 0) return 'Vence hoy';
    return 'Vence en $d ${d == 1 ? 'día' : 'días'}';
  }
}
