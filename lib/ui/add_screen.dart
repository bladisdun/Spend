import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../data/app_state.dart';
import '../data/models.dart';

class AddScreen extends StatefulWidget {
  final Txn? editing;
  const AddScreen({super.key, this.editing});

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
    _type = e?.type ?? TxType.expense;
    _amount = TextEditingController(text: e == null ? '' : e.amount.toString());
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
      setState(() => _error = 'Ingresa un monto mayor que cero');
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
    return Scaffold(
      appBar: AppBar(title: Text(widget.editing == null ? 'Nuevo movimiento' : 'Editar movimiento')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        SegmentedButton<TxType>(
          segments: const [
            ButtonSegment(value: TxType.expense, label: Text('Gasto'), icon: Icon(Icons.arrow_upward)),
            ButtonSegment(value: TxType.income, label: Text('Ingreso'), icon: Icon(Icons.arrow_downward)),
          ],
          selected: {_type},
          onSelectionChanged: (v) => setState(() {
            _type = v.first;
            _categoryId = null;
          }),
        ),
        const SizedBox(height: 20),
        TextField(
          controller: _amount,
          autofocus: widget.editing == null,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          style: Theme.of(context).textTheme.headlineMedium,
          decoration: const InputDecoration(labelText: 'Monto', prefixText: '\$ '),
        ),
        const SizedBox(height: 20),
        Text('Categoría', style: Theme.of(context).textTheme.labelLarge),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final c in cats)
            ChoiceChip(
              avatar: Icon(c.iconData, size: 18, color: c.colorValue),
              label: Text(c.name),
              selected: _categoryId == c.id,
              onSelected: (_) => setState(() => _categoryId = c.id),
            ),
        ]),
        const SizedBox(height: 20),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.calendar_today_outlined),
          title: Text(DateFormat("EEEE d 'de' MMMM, yyyy", 'es_CO').format(_date)),
          onTap: _pickDate,
        ),
        TextField(
          controller: _note,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(labelText: 'Nota (opcional)', prefixIcon: Icon(Icons.notes)),
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ),
        const SizedBox(height: 24),
        FilledButton(onPressed: _save, child: const Padding(
          padding: EdgeInsets.symmetric(vertical: 12), child: Text('Guardar'))),
      ]),
    );
  }
}
