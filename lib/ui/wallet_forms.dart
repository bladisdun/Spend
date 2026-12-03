import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../data/app_state.dart';
import '../data/models.dart';
import '../data/yield.dart';
import 'add_screen.dart' show ThousandsFormatter;
import 'theme.dart';

const _palette = [
  0xFF0B78C4, 0xFF7C3AED, 0xFF16A34A, 0xFFF0641E, 0xFFDC2626,
  0xFF111114, 0xFFD81B60, 0xFF00897B,
];

int? _parseMoney(String s) => int.tryParse(s.replaceAll(RegExp(r'[^0-9]'), ''));

/// "10,5" o "10.5" -> 0.105. Null si no es un número válido.
double? parseRatePercent(String s) {
  final v = double.tryParse(s.trim().replaceAll(',', '.'));
  if (v == null || v < 0 || v > 200) return null;
  return v / 100;
}

Future<void> showWalletDialog(BuildContext context, {Wallet? initial}) =>
    showDialog(context: context, builder: (_) => _WalletDialog(initial: initial));

Future<void> showPocketDialog(BuildContext context,
        {required Wallet wallet, Pocket? initial}) =>
    showDialog(context: context, builder: (_) => _PocketDialog(wallet: wallet, initial: initial));

// ------------------------------------------------------------------ Cartera

class _WalletDialog extends StatefulWidget {
  final Wallet? initial;
  const _WalletDialog({this.initial});

  @override
  State<_WalletDialog> createState() => _WalletDialogState();
}

class _WalletDialogState extends State<_WalletDialog> {
  late final TextEditingController _name;
  final _initial = TextEditingController();
  late final TextEditingController _limit;
  late final TextEditingController _cut;
  late final TextEditingController _pay;
  late WalletKind _kind;
  late String _icon;
  late int _color;
  String? _error;

  bool get _editing => widget.initial != null;

  @override
  void initState() {
    super.initState();
    final w = widget.initial;
    _name = TextEditingController(text: w?.name ?? '');
    _limit = TextEditingController(
        text: w?.creditLimit == null ? '' : NumberFormat.decimalPattern('es_CO').format(w!.creditLimit));
    _cut = TextEditingController(text: w?.cutDay?.toString() ?? '');
    _pay = TextEditingController(text: w?.payDay?.toString() ?? '');
    _kind = w?.kind ?? WalletKind.account;
    _icon = w?.icon ?? 'bank';
    _color = w?.color ?? _palette.first;
  }

  @override
  void dispose() {
    for (final c in [_name, _initial, _limit, _cut, _pay]) {
      c.dispose();
    }
    super.dispose();
  }

  int? _day(TextEditingController c) {
    final v = int.tryParse(c.text.trim());
    return (v != null && v >= 1 && v <= 31) ? v : null;
  }

  Future<void> _save() async {
    final s = context.read<AppState>();
    final nav = Navigator.of(context);
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Ponle un nombre a la cartera');
      return;
    }
    final isCredit = _kind == WalletKind.credit;
    int? limit;
    if (isCredit) {
      limit = _parseMoney(_limit.text);
      if (limit == null || limit <= 0) {
        setState(() => _error = 'Escribe el cupo de la tarjeta');
        return;
      }
      if (_cut.text.trim().isNotEmpty && _day(_cut) == null ||
          _pay.text.trim().isNotEmpty && _day(_pay) == null) {
        setState(() => _error = 'Los días van del 1 al 31');
        return;
      }
    }
    await s.saveWallet(
      Wallet(
        id: widget.initial?.id,
        name: name,
        kind: _kind,
        icon: isCredit ? 'card' : _icon,
        color: _color,
        creditLimit: limit,
        cutDay: isCredit ? _day(_cut) : null,
        payDay: isCredit ? _day(_pay) : null,
      ),
      initial: _editing ? 0 : (_parseMoney(_initial.text) ?? 0),
    );
    nav.pop();
  }

  Future<void> _delete() async {
    final s = context.read<AppState>();
    final nav = Navigator.of(context);
    final ok = await s.deleteWallet(widget.initial!.id!);
    if (ok) {
      nav.pop();
    } else {
      setState(() => _error = 'No se puede borrar: tiene movimientos registrados');
    }
  }

  @override
  Widget build(BuildContext context) {
    final isCredit = _kind == WalletKind.credit;
    final text = Theme.of(context).textTheme;
    return AlertDialog(
      title: Text(_editing ? 'Editar cartera' : 'Nueva cartera'),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          TextField(
            controller: _name,
            autofocus: !_editing,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: 'Nombre', hintText: 'Ej. Nu, Bancolombia, Efectivo'),
          ),
          if (!_editing) ...[
            const SizedBox(height: Tk.s4),
            Text('Tipo', style: text.titleSmall),
            const SizedBox(height: Tk.s2),
            Wrap(spacing: Tk.s2, runSpacing: Tk.s2, children: [
              for (final k in WalletKind.values)
                ChoiceChip(
                  label: Text(k.label),
                  selected: _kind == k,
                  onSelected: (_) => setState(() {
                    _kind = k;
                    if (k == WalletKind.credit) _icon = 'card';
                    if (k == WalletKind.cash) _icon = 'cash';
                  }),
                ),
            ]),
            const SizedBox(height: Tk.s4),
            TextField(
              controller: _initial,
              keyboardType: TextInputType.number,
              inputFormatters: [ThousandsFormatter()],
              decoration: InputDecoration(
                  labelText: isCredit ? 'Deuda actual' : 'Saldo actual', prefixText: '\$ '),
            ),
          ],
          if (isCredit) ...[
            const SizedBox(height: Tk.s3),
            TextField(
              controller: _limit,
              keyboardType: TextInputType.number,
              inputFormatters: [ThousandsFormatter()],
              decoration: const InputDecoration(labelText: 'Cupo', prefixText: '\$ '),
            ),
            const SizedBox(height: Tk.s3),
            Row(children: [
              Expanded(
                child: TextField(
                  controller: _cut,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: const InputDecoration(labelText: 'Día de corte'),
                ),
              ),
              const SizedBox(width: Tk.s3),
              Expanded(
                child: TextField(
                  controller: _pay,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: const InputDecoration(labelText: 'Día de pago'),
                ),
              ),
            ]),
          ] else ...[
            const SizedBox(height: Tk.s4),
            Wrap(spacing: Tk.s2, runSpacing: Tk.s2, children: [
              for (final k in kWalletIcons)
                ChoiceChip(
                  label: Icon(kIcons[k], size: 20),
                  selected: _icon == k,
                  onSelected: (_) => setState(() => _icon = k),
                ),
            ]),
          ],
          const SizedBox(height: Tk.s4),
          Wrap(spacing: Tk.s2, runSpacing: Tk.s2, children: [
            for (final c in _palette)
              Semantics(
                button: true,
                label: 'Color',
                selected: _color == c,
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () => setState(() => _color = c),
                  child: Padding(
                    padding: const EdgeInsets.all(Tk.s1),
                    child: CircleAvatar(
                      radius: 14,
                      backgroundColor: Color(c),
                      child: _color == c
                          ? const Icon(Icons.check, size: 16, color: Colors.white)
                          : null,
                    ),
                  ),
                ),
              ),
          ]),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: Tk.s3),
              child: Text(_error!, style: text.bodyMedium?.copyWith(color: Tk.danger)),
            ),
        ]),
      ),
      actions: [
        if (_editing)
          TextButton(
              onPressed: _delete,
              style: TextButton.styleFrom(foregroundColor: Tk.danger),
              child: const Text('Eliminar')),
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(96, 44)),
            onPressed: _save,
            child: const Text('Guardar')),
      ],
    );
  }
}

// ------------------------------------------------------------------ Bolsillo

class _PocketDialog extends StatefulWidget {
  final Wallet wallet;
  final Pocket? initial;
  const _PocketDialog({required this.wallet, this.initial});

  @override
  State<_PocketDialog> createState() => _PocketDialogState();
}

class _PocketDialogState extends State<_PocketDialog> {
  late final TextEditingController _name;
  final _initial = TextEditingController();
  final _rate = TextEditingController();
  DateTime? _maturity;
  String? _error;

  bool get _editing => widget.initial != null;

  @override
  void initState() {
    super.initState();
    final p = widget.initial;
    final s = context.read<AppState>();
    _name = TextEditingController(text: p?.name ?? '');
    _maturity = p?.maturity;
    if (p != null) {
      final r = s.currentRate(p.id!);
      if (r != null) _rate.text = NumberFormat('0.##', 'es_CO').format(r * 100);
    }
  }

  @override
  void dispose() {
    for (final c in [_name, _initial, _rate]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickMaturity() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _maturity ?? now.add(const Duration(days: 90)),
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 20),
    );
    if (d != null) setState(() => _maturity = d);
  }

  Future<void> _save() async {
    final s = context.read<AppState>();
    final nav = Navigator.of(context);
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Ponle un nombre al bolsillo');
      return;
    }
    double? rate;
    if (_rate.text.trim().isNotEmpty) {
      rate = parseRatePercent(_rate.text);
      if (rate == null) {
        setState(() => _error = 'La tasa debe ser un número, por ejemplo 10,5');
        return;
      }
    }
    final p = widget.initial;
    await s.savePocket(
      Pocket(
        id: p?.id,
        walletId: widget.wallet.id!,
        name: name,
        isDefault: p?.isDefault ?? false,
        initial: p?.initial ?? (_parseMoney(_initial.text) ?? 0),
        maturity: _maturity,
        accruedUntil: p?.accruedUntil,
      ),
      newRate: rate,
    );
    nav.pop();
  }

  Future<void> _delete() async {
    final s = context.read<AppState>();
    final nav = Navigator.of(context);
    final ok = await s.deletePocket(widget.initial!.id!);
    if (ok) {
      nav.pop();
    } else {
      setState(() => _error = 'No se puede borrar: tiene movimientos registrados');
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final text = Theme.of(context).textTheme;
    final history = widget.initial == null
        ? const <RateEntry>[]
        : (s.rates[widget.initial!.id] ?? const <RateEntry>[]).reversed.take(4).toList();
    final canDelete = _editing && !widget.initial!.isDefault;

    return AlertDialog(
      title: Text(_editing ? 'Editar bolsillo' : 'Nuevo bolsillo en ${widget.wallet.name}'),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          TextField(
            controller: _name,
            autofocus: !_editing,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: 'Nombre', hintText: 'Ej. Viaje, CDT, Emergencias'),
          ),
          if (!_editing) ...[
            const SizedBox(height: Tk.s3),
            TextField(
              controller: _initial,
              keyboardType: TextInputType.number,
              inputFormatters: [ThousandsFormatter()],
              decoration: const InputDecoration(labelText: 'Saldo actual', prefixText: '\$ '),
            ),
          ],
          const SizedBox(height: Tk.s3),
          TextField(
            controller: _rate,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: 'Tasa efectiva anual (opcional)',
              suffixText: '% E.A.',
              helperText: _editing && _rate.text.isNotEmpty
                  ? 'Si la cambias, rige desde hoy. Escribe 0 para dejar de rendir.'
                  : 'Si rinde, se calcula solo cada día.',
              helperMaxLines: 2,
            ),
          ),
          if (history.length > 1) ...[
            const SizedBox(height: Tk.s3),
            Text('Historial de tasas', style: text.bodySmall),
            for (final r in history)
              Text('${formatRate(r.rate)} desde ${DateFormat('d MMM yyyy', 'es_CO').format(r.from)}',
                  style: text.bodyMedium),
          ],
          const SizedBox(height: Tk.s3),
          Material(
            color: Tk.surface,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(Tk.rTile),
                side: const BorderSide(color: Tk.line)),
            child: InkWell(
              borderRadius: BorderRadius.circular(Tk.rTile),
              onTap: _pickMaturity,
              child: Container(
                constraints: const BoxConstraints(minHeight: 56),
                padding: const EdgeInsets.symmetric(horizontal: Tk.s4),
                child: Row(children: [
                  const Icon(Icons.event_outlined, size: 20),
                  const SizedBox(width: Tk.s3),
                  Expanded(
                    child: Text(
                        _maturity == null
                            ? 'Vencimiento (para CDT)'
                            : 'Vence el ${DateFormat('d MMM yyyy', 'es_CO').format(_maturity!)}',
                        style: text.bodyMedium),
                  ),
                  if (_maturity != null)
                    IconButton(
                      tooltip: 'Quitar vencimiento',
                      icon: const Icon(Icons.close, size: 18),
                      onPressed: () => setState(() => _maturity = null),
                    ),
                ]),
              ),
            ),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: Tk.s3),
              child: Text(_error!, style: text.bodyMedium?.copyWith(color: Tk.danger)),
            ),
        ]),
      ),
      actions: [
        if (canDelete)
          TextButton(
              onPressed: _delete,
              style: TextButton.styleFrom(foregroundColor: Tk.danger),
              child: const Text('Eliminar')),
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(96, 44)),
            onPressed: _save,
            child: const Text('Guardar')),
      ],
    );
  }
}

/// Días hasta la próxima vez que cae el [day] del mes (0 = hoy).
int daysUntilDayOfMonth(int day, {DateTime? now}) {
  final today = dateOnly(now ?? DateTime.now());
  DateTime candidate(int y, int m) {
    final last = DateTime(y, m + 1, 0).day;
    return DateTime(y, m, day > last ? last : day);
  }

  var c = candidate(today.year, today.month);
  if (c.isBefore(today)) c = candidate(today.year, today.month + 1);
  return c.difference(today).inDays;
}
