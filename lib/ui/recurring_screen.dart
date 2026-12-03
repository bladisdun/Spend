import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../data/app_state.dart';
import '../data/models.dart';
import '../data/recurring.dart';
import 'add_screen.dart' show ThousandsFormatter;
import 'recurring_form.dart';
import 'theme.dart';
import 'widgets.dart';

void openRecurringForm(BuildContext context, {Recurring? editing}) => Navigator.push(
    context, MaterialPageRoute(builder: (_) => RecurringFormScreen(editing: editing)));

void openRecurringScreen(BuildContext context) => Navigator.push(
    context, MaterialPageRoute(builder: (_) => const RecurringScreen()));

/// Diálogo para registrar el pago de un cobro (monto y fecha ajustables).
Future<void> showRegisterPayment(BuildContext context, Recurring r) async {
  final s = context.read<AppState>();
  final amount = TextEditingController(text: NumberFormat.decimalPattern('es_CO').format(r.amount));
  var date = DateTime(r.nextDue.year, r.nextDue.month, r.nextDue.day, 12);
  String? error;

  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(builder: (ctx, setState) {
      return AlertDialog(
        title: Text('Registrar pago de ${r.name}'),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          TextField(
            controller: amount,
            autofocus: true,
            keyboardType: TextInputType.number,
            inputFormatters: [ThousandsFormatter()],
            decoration: const InputDecoration(labelText: 'Monto cobrado', prefixText: '\$ '),
          ),
          const SizedBox(height: Tk.s3),
          OutlinedButton.icon(
            onPressed: () async {
              final d = await showDatePicker(
                context: ctx,
                initialDate: date,
                firstDate: DateTime(date.year - 1),
                lastDate: DateTime.now().add(const Duration(days: 31)),
              );
              if (d != null) setState(() => date = DateTime(d.year, d.month, d.day, 12));
            },
            icon: const Icon(Icons.event_outlined, size: 20),
            label: Text(DateFormat("d 'de' MMMM yyyy", 'es_CO').format(date)),
            style: OutlinedButton.styleFrom(
              foregroundColor: Tk.ink,
              side: const BorderSide(color: Tk.line),
              minimumSize: const Size.fromHeight(Tk.minTouch),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Tk.rTile)),
            ),
          ),
          if (error != null)
            Padding(
              padding: const EdgeInsets.only(top: Tk.s3),
              child: Text(error!, style: TextStyle(color: Tk.danger, fontFamily: 'PlusJakartaSans')),
            ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(96, 44)),
            onPressed: () {
              final v = int.tryParse(amount.text.replaceAll(RegExp(r'[^0-9]'), ''));
              if (v == null || v <= 0) {
                setState(() => error = 'Escribe un monto mayor que cero');
                return;
              }
              Navigator.pop(ctx, true);
            },
            child: const Text('Registrar'),
          ),
        ],
      );
    }),
  );
  // El controlador no se libera aquí: el diálogo aún lo usa durante su animación de salida.
  if (ok != true) return;
  final value = int.parse(amount.text.replaceAll(RegExp(r'[^0-9]'), ''));
  await s.confirmRecurring(r, amount: value, date: date);
  if (context.mounted) {
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text('Pago de ${r.name} registrado')));
  }
}

/// Salta el cobro actual sin registrar gasto (con confirmación).
Future<void> confirmSkip(BuildContext context, Recurring r) async {
  final s = context.read<AppState>();
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text('¿Omitir el cobro de ${r.name}?'),
      content: Text(
          'Del ${DateFormat("d 'de' MMMM", 'es_CO').format(r.nextDue)}. No se registra ningún gasto y pasa al siguiente cobro.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
        FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(96, 44)),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Omitir')),
      ],
    ),
  );
  if (ok == true) await s.skipRecurring(r);
}

class RecurringScreen extends StatelessWidget {
  const RecurringScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final text = Theme.of(context).textTheme;
    final due = s.dueRecurrings;
    final dueIds = due.map((r) => r.id).toSet();
    final upcoming = s.activeRecurrings.where((r) => !dueIds.contains(r.id)).toList()
      ..sort((a, b) => a.nextDue.compareTo(b.nextDue));
    final inactive = s.recurrings.where((r) => !r.active).toList();

    // Costo mensual por categoría.
    final byCat = <int, double>{};
    for (final r in s.activeRecurrings) {
      byCat[r.categoryId] = (byCat[r.categoryId] ?? 0) + monthlyCost(r);
    }
    final cats = byCat.entries.toList()..sort((a, b) => b.value.compareTo(a.value));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Suscripciones y recurrentes'),
        actions: [
          RoundIconButton(
            icon: Icons.add,
            tooltip: 'Nueva suscripción',
            onPressed: () => openRecurringForm(context),
          ),
        ],
      ),
      body: SheetPage(
        header: Padding(
          padding: const EdgeInsets.fromLTRB(Tk.s5, Tk.s4, Tk.s5, Tk.s6),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Te cuestan al mes', style: text.bodyMedium?.copyWith(color: Tk.inkSoft)),
            const SizedBox(height: Tk.s1),
            FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(formatMoney(s.monthlyCommitted), style: text.headlineLarge)),
            const SizedBox(height: Tk.s2),
            Text(
              s.activeRecurrings.isEmpty
                  ? 'Aún no tienes ninguna activa'
                  : '${formatMoney(s.yearlyCommitted)} al año · ${s.activeRecurrings.length} activas',
              style: text.bodyMedium?.copyWith(color: Tk.inkSoft),
            ),
          ]),
        ),
        children: [
          if (s.recurrings.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: Tk.s4),
              child: Column(children: [
                const EmptyState(
                    icon: Icons.autorenew,
                    text:
                        'Agrega tus suscripciones y pagos fijos para que cuenten en tus gastos del mes y no se te olviden.'),
                FilledButton.icon(
                  onPressed: () => openRecurringForm(context),
                  icon: const Icon(Icons.add),
                  label: const Text('Agregar suscripción'),
                ),
              ]),
            ),
          if (due.isNotEmpty) ...[
            const SheetTitle('Por confirmar'),
            for (final r in due) RecurringTile(r, due: true),
          ],
          if (upcoming.isNotEmpty) ...[
            SheetTitle('Próximos cobros',
                trailing: Text('${upcoming.length}', style: text.bodySmall)),
            for (final r in upcoming) RecurringTile(r),
          ],
          if (cats.isNotEmpty) ...[
            const SizedBox(height: Tk.s4),
            const SheetTitle('Por categoría, al mes'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Tk.s4),
              child: Wrap(spacing: Tk.s2, runSpacing: Tk.s2, children: [
                for (final e in cats)
                  Container(
                    padding: const EdgeInsets.fromLTRB(Tk.s2, Tk.s2, Tk.s4, Tk.s2),
                    decoration: Tk.tile(color: Tk.chip),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      CategoryDot(s.category(e.key), size: 32),
                      const SizedBox(width: Tk.s2),
                      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(s.category(e.key)?.name ?? 'Otros', style: text.bodySmall),
                        Text(formatMoney(e.value.round()), style: text.titleSmall),
                      ]),
                    ]),
                  ),
              ]),
            ),
          ],
          if (inactive.isNotEmpty) ...[
            const SizedBox(height: Tk.s4),
            const SheetTitle('Pausadas o terminadas'),
            for (final r in inactive) RecurringTile(r),
          ],
        ],
      ),
    );
  }
}

class RecurringTile extends StatelessWidget {
  final Recurring r;
  final bool due;
  const RecurringTile(this.r, {super.key, this.due = false});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final text = Theme.of(context).textTheme;
    final cat = s.category(r.categoryId);
    final today = DateTime.now();
    final overdue = due && r.nextDue.isBefore(DateTime(today.year, today.month, today.day));
    final when = r.active ? dueLabel(r.nextDue, today) : (r.endDate != null ? 'Terminada' : 'Pausada');
    final dueColor = overdue ? Tk.danger : (due ? Tk.expenseText : Tk.inkSoft);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Tk.s4, vertical: Tk.s1),
      child: Opacity(
        opacity: r.active ? 1 : 0.6,
        child: Container(
          decoration: Tk.tile(),
          child: Column(children: [
            InkWell(
              borderRadius: BorderRadius.circular(Tk.rTile),
              onTap: () => openRecurringForm(context, editing: r),
              child: Container(
                constraints: const BoxConstraints(minHeight: 68),
                padding: const EdgeInsets.all(Tk.s3),
                child: Row(children: [
                  CategoryDot(cat),
                  const SizedBox(width: Tk.s3),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(r.name, style: text.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                      Text('${r.frequency.label} · ${s.pocketLabel(r.pocketId)}',
                          style: text.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                      Text(
                        r.active
                            ? '$when · ${DateFormat('d MMM', 'es_CO').format(r.nextDue)}'
                            : when,
                        style: text.bodySmall?.copyWith(
                            color: dueColor, fontWeight: due ? FontWeight.w700 : FontWeight.w500),
                      ),
                    ]),
                  ),
                  const SizedBox(width: Tk.s2),
                  Text(formatMoney(r.amount), style: text.titleSmall),
                ]),
              ),
            ),
            if (due)
              Padding(
                padding: const EdgeInsets.fromLTRB(Tk.s3, 0, Tk.s3, Tk.s3),
                child: Row(children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => confirmSkip(context, r),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Tk.ink,
                        side: const BorderSide(color: Tk.line),
                        minimumSize: const Size.fromHeight(Tk.minTouch),
                        shape: const StadiumBorder(),
                      ),
                      child: const Text('Omitir'),
                    ),
                  ),
                  const SizedBox(width: Tk.s2),
                  Expanded(
                    flex: 2,
                    child: FilledButton(
                      onPressed: () => showRegisterPayment(context, r),
                      style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(Tk.minTouch)),
                      child: const Text('Registrar pago'),
                    ),
                  ),
                ]),
              ),
          ]),
        ),
      ),
    );
  }
}
