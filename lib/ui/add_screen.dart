import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../data/app_state.dart';
import '../data/models.dart';
import 'theme.dart';
import 'widgets.dart';

/// Formatea mientras se escribe: 25000 -> 25.000
class _ThousandsFormatter extends TextInputFormatter {
  final _n = NumberFormat.decimalPattern('es_CO');

  @override
  TextEditingValue formatEditUpdate(TextEditingValue old, TextEditingValue value) {
    final digits = value.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return const TextEditingValue();
    final text = _n.format(int.parse(digits));
    return TextEditingValue(text: text, selection: TextSelection.collapsed(offset: text.length));
  }
}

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
  String? _error;

  @override
  void initState() {
    super.initState();
    final e = widget.editing;
    _type = e?.type ?? widget.initialType;
    _amount = TextEditingController(
        text: e == null ? '' : NumberFormat.decimalPattern('es_CO').format(e.amount));
    _note = TextEditingController(text: e?.note ?? '');
    _date = e?.date ?? DateTime.now();
    _categoryId = e?.categoryId;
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

  Future<void> _save() async {
    final amount = int.tryParse(_amount.text.replaceAll(RegExp(r'[^0-9]'), ''));
    if (amount == null || amount <= 0) {
      setState(() => _error = 'Escribe un monto mayor que cero');
      return;
    }
    if (_categoryId == null) {
      setState(() => _error = 'Elige una categoría');
      return;
    }
    final s = context.read<AppState>();
    final nav = Navigator.of(context);
    await s.saveTxn(Txn(
      id: widget.editing?.id,
      amount: amount,
      type: _type,
      categoryId: _categoryId!,
      date: _date,
      note: _note.text.trim(),
    ));
    nav.pop();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final cats = s.categoriesOf(_type);
    final text = Theme.of(context).textTheme;
    final isExpense = _type == TxType.expense;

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
                    }),
                    behavior: HitTestBehavior.opaque,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      height: 44,
                      alignment: Alignment.center,
                      decoration: ShapeDecoration(
                          color: _type == t ? Tk.ink : Colors.transparent,
                          shape: const StadiumBorder()),
                      child: Text(t == TxType.expense ? 'Gasto' : 'Ingreso',
                          style: text.titleSmall?.copyWith(
                              color: _type == t ? Colors.white : Tk.inkSoft)),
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
          Text('\$',
              style: text.headlineLarge?.copyWith(color: isExpense ? Tk.expenseText : Tk.incomeText)),
          const SizedBox(width: Tk.s1),
          IntrinsicWidth(
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 60, maxWidth: 260),
              child: TextField(
                controller: _amount,
                autofocus: widget.editing == null,
                keyboardType: TextInputType.number,
                inputFormatters: [_ThousandsFormatter()],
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
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: text.labelMedium),
                      ]),
                    ),
                  ),
                ),
              ),
          ]);
        }),
        const SizedBox(height: Tk.s6),

        // Fecha y nota
        Material(
          color: Tk.surface,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(Tk.rTile),
              side: const BorderSide(color: Tk.line)),
          child: InkWell(
            borderRadius: BorderRadius.circular(Tk.rTile),
            onTap: _pickDate,
            child: Container(
              constraints: const BoxConstraints(minHeight: 56),
              padding: const EdgeInsets.symmetric(horizontal: Tk.s4),
              child: Row(children: [
                const Icon(Icons.calendar_today_outlined, size: 20),
                const SizedBox(width: Tk.s3),
                Expanded(
                    child: Text(DateFormat("EEEE d 'de' MMMM", 'es_CO').format(_date),
                        style: text.bodyLarge)),
                const Icon(Icons.chevron_right, color: Tk.inkSoft),
              ]),
            ),
          ),
        ),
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
