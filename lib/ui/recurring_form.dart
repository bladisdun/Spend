import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../data/app_state.dart';
import '../data/models.dart';
import '../data/yield.dart' show dateOnly;
import 'add_screen.dart' show ThousandsFormatter;
import 'pocket_picker.dart';
import 'theme.dart';

const _remindOptions = <int?, String>{
  null: 'Sin aviso',
  0: 'El mismo día',
  1: '1 día antes',
  2: '2 días antes',
  3: '3 días antes',
  7: '1 semana antes',
};

/// Crear o editar una suscripción o gasto recurrente.
class RecurringFormScreen extends StatefulWidget {
  final Recurring? editing;
  const RecurringFormScreen({super.key, this.editing});

  @override
  State<RecurringFormScreen> createState() => _RecurringFormScreenState();
}

class _RecurringFormScreenState extends State<RecurringFormScreen> {
  final _name = TextEditingController();
  final _amount = TextEditingController();
  int? _categoryId;
  int? _pocketId;
  Frequency _frequency = Frequency.monthly;
  late DateTime _due;
  DateTime? _end;
  int? _remind = 2;
  bool _active = true;
  String? _error;

  bool get _editing => widget.editing != null;

  @override
  void initState() {
    super.initState();
    final s = context.read<AppState>();
    final e = widget.editing;
    _due = dateOnly(e?.nextDue ?? DateTime.now());
    _pocketId = e?.pocketId ?? s.suggestedPocketId;
    if (e != null) {
      _name.text = e.name;
      _amount.text = NumberFormat.decimalPattern('es_CO').format(e.amount);
      _categoryId = e.categoryId;
      _frequency = e.frequency;
      _end = e.endDate;
      _remind = e.remindDays;
      _active = e.active;
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    super.dispose();
  }

  Future<void> _pickDue() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _due,
      firstDate: DateTime(DateTime.now().year - 1),
      lastDate: DateTime(DateTime.now().year + 10),
      helpText: 'Próximo cobro',
    );
    if (d != null) setState(() => _due = d);
  }

  Future<void> _pickEnd() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _end ?? _due.add(const Duration(days: 365)),
      firstDate: _due,
      lastDate: DateTime(DateTime.now().year + 30),
      helpText: 'Último cobro',
    );
    if (d != null) setState(() => _end = d);
  }

  Future<void> _pickPocket() async {
    final id = await showPocketPicker(context, selected: _pocketId, title: 'Se paga con');
    if (id != null) setState(() => _pocketId = id);
  }

  Future<void> _save() async {
    final amount = int.tryParse(_amount.text.replaceAll(RegExp(r'[^0-9]'), ''));
    final name = _name.text.trim();
    if (name.isEmpty) return setState(() => _error = 'Ponle un nombre, por ejemplo Netflix');
    if (amount == null || amount <= 0) return setState(() => _error = 'Escribe el monto del cobro');
    if (_categoryId == null) return setState(() => _error = 'Elige una categoría');
    if (_pocketId == null) return setState(() => _error = 'Elige con qué se paga');
    if (_end != null && _end!.isBefore(_due)) {
      return setState(() => _error = 'El último cobro no puede ser antes del próximo');
    }
    final e = widget.editing;
    final s = context.read<AppState>();
    final nav = Navigator.of(context);
    await s.saveRecurring(Recurring(
      id: e?.id,
      name: name,
      amount: amount,
      categoryId: _categoryId!,
      pocketId: _pocketId!,
      frequency: _frequency,
      // Si no tocó la fecha, se conserva el día original (31 que cayó el 28 en febrero).
      anchorDay: (e != null && dateOnly(e.nextDue) == _due && e.frequency == _frequency)
          ? e.anchorDay
          : _due.day,
      nextDue: _due,
      endDate: _end,
      remindDays: _remind,
      active: _active,
    ));
    nav.pop();
  }

  Future<void> _delete() async {
    final s = context.read<AppState>();
    final nav = Navigator.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('¿Eliminar ${widget.editing!.name}?'),
        content: const Text('Los pagos que ya registraste se conservan.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: TextButton.styleFrom(foregroundColor: Tk.danger),
              child: const Text('Eliminar')),
        ],
      ),
    );
    if (ok != true) return;
    await s.deleteRecurring(widget.editing!.id!);
    nav.pop();
  }

  Widget _tile(
      {required IconData icon,
      required String label,
      required String value,
      required VoidCallback onTap,
      Widget? trailing}) {
    final text = Theme.of(context).textTheme;
    return Material(
      color: Tk.surface,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Tk.rTile), side: const BorderSide(color: Tk.line)),
      child: InkWell(
        borderRadius: BorderRadius.circular(Tk.rTile),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 60),
          padding: const EdgeInsets.symmetric(horizontal: Tk.s4, vertical: Tk.s2),
          child: Row(children: [
            Icon(icon, size: 22),
            const SizedBox(width: Tk.s3),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(label, style: text.bodySmall),
                Text(value, style: text.titleSmall),
              ]),
            ),
            trailing ?? const Icon(Icons.chevron_right, color: Tk.inkSoft),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final text = Theme.of(context).textTheme;
    final fmtDate = DateFormat("EEE d 'de' MMM yyyy", 'es_CO');

    return Scaffold(
      appBar: AppBar(title: Text(_editing ? 'Editar suscripción' : 'Nueva suscripción')),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(Tk.s4, Tk.s2, Tk.s4, Tk.s4),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: Tk.s2),
                child: Semantics(
                    liveRegion: true,
                    child: Text(_error!, style: text.bodyMedium?.copyWith(color: Tk.danger))),
              ),
            SizedBox(
                width: double.infinity,
                child: FilledButton(onPressed: _save, child: const Text('Guardar'))),
          ]),
        ),
      ),
      body: ListView(padding: const EdgeInsets.fromLTRB(Tk.s4, Tk.s2, Tk.s4, Tk.s4), children: [
        TextField(
          controller: _name,
          autofocus: !_editing,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(labelText: 'Nombre', hintText: 'Ej. Netflix, arriendo, gimnasio'),
        ),
        const SizedBox(height: Tk.s3),
        TextField(
          controller: _amount,
          keyboardType: TextInputType.number,
          inputFormatters: [ThousandsFormatter()],
          decoration: const InputDecoration(labelText: 'Monto de cada cobro', prefixText: '\$ '),
        ),
        const SizedBox(height: Tk.s6),
        Text('Categoría', style: text.titleSmall),
        const SizedBox(height: Tk.s3),
        Wrap(spacing: Tk.s2, runSpacing: Tk.s2, children: [
          for (final c in s.categoriesOf(TxType.expense))
            ChoiceChip(
              avatar: Icon(c.iconData, size: 18, color: c.colorValue),
              label: Text(c.name),
              selected: _categoryId == c.id,
              onSelected: (_) => setState(() => _categoryId = c.id),
            ),
        ]),
        const SizedBox(height: Tk.s6),
        _tile(
          icon: Icons.account_balance_wallet_outlined,
          label: 'Se paga con',
          value: _pocketId == null ? 'Elegir' : s.pocketLabel(_pocketId!),
          onTap: _pickPocket,
        ),
        const SizedBox(height: Tk.s6),
        Text('Cada cuánto', style: text.titleSmall),
        const SizedBox(height: Tk.s3),
        Wrap(spacing: Tk.s2, runSpacing: Tk.s2, children: [
          for (final f in Frequency.values)
            ChoiceChip(
              label: Text(f.label),
              selected: _frequency == f,
              onSelected: (_) => setState(() => _frequency = f),
            ),
        ]),
        const SizedBox(height: Tk.s4),
        _tile(
            icon: Icons.event_outlined,
            label: 'Próximo cobro',
            value: fmtDate.format(_due),
            onTap: _pickDue),
        const SizedBox(height: Tk.s2),
        _tile(
          icon: Icons.event_busy_outlined,
          label: 'Último cobro (opcional)',
          value: _end == null ? 'Sin fecha de fin' : fmtDate.format(_end!),
          onTap: _pickEnd,
          trailing: _end == null
              ? null
              : IconButton(
                  tooltip: 'Quitar fecha de fin',
                  icon: const Icon(Icons.close),
                  onPressed: () => setState(() => _end = null)),
        ),
        const SizedBox(height: Tk.s6),
        Text('Avisarme', style: text.titleSmall),
        const SizedBox(height: Tk.s3),
        Wrap(spacing: Tk.s2, runSpacing: Tk.s2, children: [
          for (final e in _remindOptions.entries)
            ChoiceChip(
              label: Text(e.value),
              selected: _remind == e.key,
              onSelected: (_) => setState(() => _remind = e.key),
            ),
        ]),
        if (_editing) ...[
          const SizedBox(height: Tk.s4),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('Activa', style: text.titleSmall),
            subtitle: Text(
                _active ? 'Se tiene en cuenta en tus gastos del mes' : 'Pausada: no cuenta ni avisa',
                style: text.bodySmall),
            value: _active,
            onChanged: (v) => setState(() => _active = v),
          ),
          const SizedBox(height: Tk.s2),
          TextButton.icon(
            onPressed: _delete,
            style: TextButton.styleFrom(foregroundColor: Tk.danger),
            icon: const Icon(Icons.delete_outline),
            label: const Text('Eliminar suscripción'),
          ),
        ],
      ]),
    );
  }
}
