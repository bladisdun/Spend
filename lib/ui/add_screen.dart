import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../data/app_state.dart';
import '../data/models.dart';
import 'pocket_picker.dart';
import 'theme.dart';
import 'widgets.dart';

/// Formatea mientras se escribe: 25000 -> 25.000
class ThousandsFormatter extends TextInputFormatter {
  final _n = NumberFormat.decimalPattern('es_CO');

  @override
  TextEditingValue formatEditUpdate(TextEditingValue old, TextEditingValue value) {
    final digits = value.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return const TextEditingValue();
    final text = _n.format(int.parse(digits));
    return TextEditingValue(text: text, selection: TextSelection.collapsed(offset: text.length));
  }
}

const _typeLabels = {
  TxType.expense: 'Gasto',
  TxType.income: 'Ingreso',
  TxType.transfer: 'Transferir',
};

class AddScreen extends StatefulWidget {
  final Txn? editing;
  final TxType initialType;
  const AddScreen({super.key, this.editing, this.initialType = TxType.expense});

  @override
  State<AddScreen> createState() => _AddScreenState();
}

class _AddScreenState extends State<AddScreen> {
  late TxType _type;
  late final TextEditingController _amount;
  late final TextEditingController _note;
  late DateTime _date;
  int? _categoryId;
  int? _pocketId;
  int? _toPocketId;
  String? _error;

  @override
  void initState() {
    super.initState();
    final e = widget.editing;
    final s = context.read<AppState>();
    _type = e?.type ?? widget.initialType;
    _amount = TextEditingController(
        text: e == null ? '' : NumberFormat.decimalPattern('es_CO').format(e.amount));
    _note = TextEditingController(text: e?.note ?? '');
    _date = e?.date ?? DateTime.now();
    _categoryId = e?.categoryId;
    _pocketId = e?.pocketId ?? s.suggestedPocketId;
    _toPocketId = e?.toPocketId;
  }

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (d != null) setState(() => _date = d);
  }

  Future<void> _pickPocket({required bool target}) async {
    final id = await showPocketPicker(
      context,
      title: switch ((_type, target)) {
        (TxType.transfer, false) => 'Desde',
        (TxType.transfer, true) => 'Hacia',
        _ => 'Elegir cuenta',
      },
      selected: target ? _toPocketId : _pocketId,
    );
    if (id == null) return;
    setState(() {
      if (target) {
        _toPocketId = id;
      } else {
        _pocketId = id;
      }
      _error = null;
    });
  }

  Future<void> _save() async {
    final amount = int.tryParse(_amount.text.replaceAll(RegExp(r'[^0-9]'), ''));
    final isTransfer = _type == TxType.transfer;
    if (amount == null || amount <= 0) {
      setState(() => _error = 'Escribe un monto mayor que cero');
      return;
    }
    if (_pocketId == null) {
      setState(() => _error = isTransfer ? 'Elige de dónde sale el dinero' : 'Elige una cuenta');
      return;
    }
    if (isTransfer) {
      if (_toPocketId == null) {
        setState(() => _error = 'Elige a dónde va el dinero');
        return;
      }
      if (_toPocketId == _pocketId) {
        setState(() => _error = 'El origen y el destino deben ser distintos');
        return;
      }
    } else if (_categoryId == null) {
      setState(() => _error = 'Elige una categoría');
      return;
    }
    final s = context.read<AppState>();
    final nav = Navigator.of(context);
    await s.saveTxn(Txn(
      id: widget.editing?.id,
      amount: amount,
      type: _type,
      categoryId: isTransfer ? null : _categoryId,
      pocketId: _pocketId!,
      toPocketId: isTransfer ? _toPocketId : null,
      date: _date,
      note: _note.text.trim(),
    ));
    nav.pop();
  }

  Widget _tile(BuildContext context,
      {required IconData icon,
      required String label,
      required String? value,
      required VoidCallback onTap}) {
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
                Text(value ?? 'Elegir',
                    style: text.titleSmall?.copyWith(color: value == null ? Tk.inkSoft : Tk.ink)),
              ]),
            ),
            const Icon(Icons.chevron_right, color: Tk.inkSoft),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final text = Theme.of(context).textTheme;
    final isTransfer = _type == TxType.transfer;
    final cats = isTransfer ? const <Category>[] : s.categoriesOf(_type);
    final amountColor = switch (_type) {
      TxType.expense => Tk.expenseText,
      TxType.income => Tk.incomeText,
      TxType.transfer => Tk.ink,
    };

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.editing == null ? 'Nuevo movimiento' : 'Editar movimiento'),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(Tk.s4, Tk.s2, Tk.s4, Tk.s4),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: Tk.s2),
                child: Semantics(
                  liveRegion: true,
                  child: Text(_error!, style: text.bodyMedium?.copyWith(color: Tk.danger)),
                ),
              ),
            SizedBox(
                width: double.infinity,
                child: FilledButton(onPressed: _save, child: const Text('Guardar'))),
          ]),
        ),
      ),
      body: ListView(padding: const EdgeInsets.fromLTRB(Tk.s4, Tk.s2, Tk.s4, Tk.s4), children: [
        // Tipo
        Container(
          padding: const EdgeInsets.all(4),
          decoration: ShapeDecoration(
              color: Tk.surface, shape: StadiumBorder(side: const BorderSide(color: Tk.line))),
          child: Row(children: [
            for (final t in TxType.values)
              Expanded(
                child: Semantics(
                  button: true,
                  selected: _type == t,
                  child: GestureDetector(
                    onTap: () => setState(() {
                      _type = t;
                      _categoryId = null;
                      _error = null;
                    }),
                    behavior: HitTestBehavior.opaque,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      height: 44,
                      alignment: Alignment.center,
                      decoration: ShapeDecoration(
                          color: _type == t ? Tk.ink : Colors.transparent,
                          shape: const StadiumBorder()),
                      child: Text(_typeLabels[t]!,
                          style: text.titleSmall
                              ?.copyWith(color: _type == t ? Colors.white : Tk.inkSoft)),
                    ),
                  ),
                ),
              ),
          ]),
        ),
        const SizedBox(height: Tk.s6),

        // Monto
        Center(child: Text('Monto', style: text.bodySmall)),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Text('\$', style: text.headlineLarge?.copyWith(color: amountColor)),
          const SizedBox(width: Tk.s1),
          IntrinsicWidth(
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 60, maxWidth: 260),
              child: TextField(
                controller: _amount,
                autofocus: widget.editing == null,
                keyboardType: TextInputType.number,
                inputFormatters: [ThousandsFormatter()],
                style: text.headlineLarge,
                cursorColor: Tk.ink,
                decoration: const InputDecoration(
                  hintText: '0',
                  filled: false,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ),
          ),
        ]),
        const SizedBox(height: Tk.s6),

        // Cuentas
        if (isTransfer) ...[
          _tile(context,
              icon: Icons.north_east,
              label: 'Desde',
              value: _pocketId == null ? null : s.pocketLabel(_pocketId!),
              onTap: () => _pickPocket(target: false)),
          const SizedBox(height: Tk.s2),
          _tile(context,
              icon: Icons.south_west,
              label: 'Hacia',
              value: _toPocketId == null ? null : s.pocketLabel(_toPocketId!),
              onTap: () => _pickPocket(target: true)),
        ] else ...[
          _tile(context,
              icon: Icons.account_balance_wallet_outlined,
              label: _type == TxType.income ? 'Entra a' : 'Paga con',
              value: _pocketId == null ? null : s.pocketLabel(_pocketId!),
              onTap: () => _pickPocket(target: false)),
          const SizedBox(height: Tk.s6),

          // Categoría
          Text('Categoría', style: text.titleSmall),
          const SizedBox(height: Tk.s3),
          LayoutBuilder(builder: (context, c) {
            const gap = Tk.s2;
            final w = (c.maxWidth - gap * 2) / 3;
            return Wrap(spacing: gap, runSpacing: gap, children: [
              for (final cat in cats)
                SizedBox(
                  width: w,
                  child: Semantics(
                    button: true,
                    selected: _categoryId == cat.id,
                    label: cat.name,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(Tk.rTile),
                      onTap: () => setState(() => _categoryId = cat.id),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 160),
                        padding: const EdgeInsets.symmetric(vertical: Tk.s3, horizontal: Tk.s1),
                        decoration: BoxDecoration(
                          color: _categoryId == cat.id
                              ? cat.colorValue.withValues(alpha: 0.10)
                              : Tk.surface,
                          borderRadius: BorderRadius.circular(Tk.rTile),
                          border: Border.all(
                              color: _categoryId == cat.id ? Tk.ink : Tk.line,
                              width: _categoryId == cat.id ? 2 : 1),
                        ),
                        child: Column(children: [
                          CategoryDot(cat, size: 40),
                          const SizedBox(height: Tk.s2),
                          Text(cat.name,
                              maxLines: 1, overflow: TextOverflow.ellipsis, style: text.labelMedium),
                        ]),
                      ),
                    ),
                  ),
                ),
            ]);
          }),
        ],
        const SizedBox(height: Tk.s6),

        // Fecha y nota
        _tile(context,
            icon: Icons.calendar_today_outlined,
            label: 'Fecha',
            value: DateFormat("EEEE d 'de' MMMM", 'es_CO').format(_date),
            onTap: _pickDate),
        const SizedBox(height: Tk.s3),
        TextField(
          controller: _note,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
              hintText: 'Nota (opcional)', prefixIcon: Icon(Icons.notes)),
        ),
      ]),
    );
  }
}
