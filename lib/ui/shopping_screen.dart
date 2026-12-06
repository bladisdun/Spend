import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../data/app_state.dart';
import '../data/models.dart';
import 'add_screen.dart' show ThousandsFormatter;
import 'pocket_picker.dart';
import 'theme.dart';
import 'widgets.dart';

final _money = NumberFormat.decimalPattern('es_CO');
int? _parse(String s) => int.tryParse(s.replaceAll(RegExp(r'[^0-9]'), ''));

class ShoppingScreen extends StatelessWidget {
  const ShoppingScreen({super.key});

  Future<void> _clearAll(BuildContext context) async {
    final s = context.read<AppState>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Vaciar la lista?'),
        content: const Text('Se quitan todos los artículos, también los del carrito.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(96, 44)),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Vaciar')),
        ],
      ),
    );
    if (ok == true) {
      for (final i in List.of(s.shopping)) {
        await s.deleteShopping(i.id!);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final text = Theme.of(context).textTheme;
    final toBuy = s.toBuy;
    final cart = s.inCart;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Compras'),
        actions: [
          if (s.shopping.isNotEmpty)
            PopupMenuButton<String>(
              tooltip: 'Más opciones',
              onSelected: (_) => _clearAll(context),
              itemBuilder: (_) => const [PopupMenuItem(value: 'clear', child: Text('Vaciar lista'))],
            ),
        ],
      ),
      body: SheetPage(
        header: Padding(
          padding: const EdgeInsets.fromLTRB(Tk.s5, Tk.s4, Tk.s5, Tk.s6),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Por comprar', style: text.bodyMedium?.copyWith(color: Tk.inkSoft)),
            const SizedBox(height: Tk.s1),
            FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(formatMoney(s.toBuyTotal), style: text.headlineLarge)),
            const SizedBox(height: Tk.s2),
            Text(
              toBuy.isEmpty
                  ? 'Nada pendiente'
                  : '${toBuy.length} ${toBuy.length == 1 ? 'artículo' : 'artículos'} · precio estimado',
              style: text.bodyMedium?.copyWith(color: Tk.inkSoft),
            ),
          ]),
        ),
        children: [
          const _QuickAdd(),
          if (s.shopping.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: Tk.s4),
              child: EmptyState(
                  icon: Icons.shopping_cart_outlined,
                  text: 'Escribe arriba lo que necesitas comprar.\nCuando lo pongas en el carrito, registra el gasto con un toque.'),
            ),
          for (final i in toBuy) _ItemTile(i),
          if (cart.isNotEmpty) ...[
            const SizedBox(height: Tk.s2),
            SheetTitle('En el carrito',
                trailing: Text('${cart.length}', style: text.bodySmall)),
            for (final i in cart) _ItemTile(i),
            Padding(
              padding: const EdgeInsets.fromLTRB(Tk.s4, Tk.s3, Tk.s4, 0),
              child: FilledButton.icon(
                onPressed: () => showCheckout(context),
                icon: const Icon(Icons.receipt_long_outlined),
                label: Text(s.inCartTotal > 0
                    ? 'Registrar compra · ${formatMoney(s.inCartTotal)}'
                    : 'Registrar compra'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _QuickAdd extends StatefulWidget {
  const _QuickAdd();
  @override
  State<_QuickAdd> createState() => _QuickAddState();
}

class _QuickAddState extends State<_QuickAdd> {
  final _ctrl = TextEditingController();
  final _focus = FocusNode();

  @override
  void dispose() {
    _ctrl.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    final name = _ctrl.text.trim();
    if (name.isEmpty) return;
    _ctrl.clear();
    await context.read<AppState>().saveShopping(ShoppingItem(name: name, created: DateTime.now()));
    if (mounted) _focus.requestFocus(); // para agregar varios seguidos
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(Tk.s4, 0, Tk.s4, Tk.s3),
        child: Row(children: [
          Expanded(
            child: TextField(
              controller: _ctrl,
              focusNode: _focus,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _add(),
              decoration: const InputDecoration(labelText: 'Agregar artículo', hintText: 'Ej. Leche'),
            ),
          ),
          const SizedBox(width: Tk.s2),
          IconButton.filled(
            tooltip: 'Agregar a la lista',
            onPressed: _add,
            icon: const Icon(Icons.add),
            style: IconButton.styleFrom(
                minimumSize: const Size(Tk.minTouch, Tk.minTouch),
                backgroundColor: Tk.ink,
                foregroundColor: Colors.white),
          ),
        ]),
      );
}

class _ItemTile extends StatelessWidget {
  final ShoppingItem item;
  const _ItemTile(this.item);

  @override
  Widget build(BuildContext context) {
    final s = context.read<AppState>();
    final text = Theme.of(context).textTheme;
    final detail = [
      if (item.qty > 1) '×${item.qty}',
      if (item.price != null) formatMoney(item.price!),
    ].join(' · ');

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Tk.s4, vertical: Tk.s1),
      child: Dismissible(
        key: ValueKey('shop-${item.id}'),
        direction: DismissDirection.endToStart,
        background: Container(
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.only(right: Tk.s5),
          decoration: BoxDecoration(
              color: Tk.danger, borderRadius: BorderRadius.circular(Tk.rTile)),
          child: const Icon(Icons.delete_outline, color: Colors.white),
        ),
        onDismissed: (_) {
          s.deleteShopping(item.id!);
          ScaffoldMessenger.of(context)
            ..clearSnackBars()
            ..showSnackBar(SnackBar(
              content: Text('${item.name} eliminado'),
              action: SnackBarAction(
                  label: 'Deshacer',
                  onPressed: () => s.saveShopping(ShoppingItem(
                      name: item.name,
                      qty: item.qty,
                      price: item.price,
                      checked: item.checked,
                      created: item.created))),
            ));
        },
        child: Container(
          decoration: Tk.tile(),
          child: InkWell(
            borderRadius: BorderRadius.circular(Tk.rTile),
            onTap: () async {
              final edited = await showDialog<ShoppingItem>(
                  context: context, builder: (_) => _ItemDialog(item));
              if (edited != null) await s.saveShopping(edited);
            },
            child: Container(
              constraints: const BoxConstraints(minHeight: 60),
              padding: const EdgeInsets.fromLTRB(Tk.s1, Tk.s1, Tk.s4, Tk.s1),
              child: Row(children: [
                Semantics(
                  label: item.checked ? 'Quitar del carrito' : 'Poner en el carrito',
                  child: Checkbox(
                    value: item.checked,
                    shape: const CircleBorder(),
                    onChanged: (v) => s.saveShopping(item.copyWith(checked: v ?? false)),
                  ),
                ),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(item.name,
                        style: text.titleSmall?.copyWith(
                            decoration: item.checked ? TextDecoration.lineThrough : null,
                            color: item.checked ? Tk.inkSoft : Tk.ink),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis),
                    if (detail.isNotEmpty) Text(detail, style: text.bodySmall),
                  ]),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// Editar nombre, cantidad y precio estimado de un artículo.
class _ItemDialog extends StatefulWidget {
  final ShoppingItem item;
  const _ItemDialog(this.item);
  @override
  State<_ItemDialog> createState() => _ItemDialogState();
}

class _ItemDialogState extends State<_ItemDialog> {
  late final _name = TextEditingController(text: widget.item.name);
  late final _price = TextEditingController(
      text: widget.item.price == null ? '' : _money.format(widget.item.price));
  late int _qty = widget.item.qty;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _price.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Editar artículo'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(
              controller: _name,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Nombre'),
            ),
            const SizedBox(height: Tk.s3),
            TextField(
              controller: _price,
              keyboardType: TextInputType.number,
              inputFormatters: [ThousandsFormatter()],
              decoration: const InputDecoration(
                  labelText: 'Precio estimado (opcional)', prefixText: '\$ '),
            ),
            const SizedBox(height: Tk.s3),
            Row(children: [
              const Expanded(child: Text('Cantidad')),
              IconButton(
                tooltip: 'Menos',
                onPressed: _qty > 1 ? () => setState(() => _qty--) : null,
                icon: const Icon(Icons.remove_circle_outline),
              ),
              SizedBox(width: 28, child: Center(child: Text('$_qty'))),
              IconButton(
                tooltip: 'Más',
                onPressed: () => setState(() => _qty++),
                icon: const Icon(Icons.add_circle_outline),
              ),
            ]),
            if (_error != null)
              Text(_error!, style: const TextStyle(color: Tk.danger)),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(96, 44)),
            onPressed: () {
              final name = _name.text.trim();
              if (name.isEmpty) return setState(() => _error = 'Escribe un nombre');
              final price = _parse(_price.text);
              Navigator.pop(
                  context,
                  widget.item.copyWith(
                      name: name, qty: _qty, price: price, clearPrice: price == null));
            },
            child: const Text('Guardar'),
          ),
        ],
      );
}

Future<void> showCheckout(BuildContext context) async {
  final done = await showDialog<bool>(context: context, builder: (_) => const _CheckoutDialog());
  if (done == true && context.mounted) {
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(const SnackBar(content: Text('Compra registrada como gasto')));
  }
}

/// Convierte el carrito en un gasto.
class _CheckoutDialog extends StatefulWidget {
  const _CheckoutDialog();
  @override
  State<_CheckoutDialog> createState() => _CheckoutDialogState();
}

class _CheckoutDialogState extends State<_CheckoutDialog> {
  late final AppState _s = context.read<AppState>();
  late final _amount = TextEditingController(
      text: _s.inCartTotal > 0 ? _money.format(_s.inCartTotal) : '');
  int? _category;
  int? _pocket;
  String? _error;

  @override
  void initState() {
    super.initState();
    final cats = _s.categoriesOf(TxType.expense);
    _category = (cats.where((c) => c.name == 'Comida').firstOrNull ?? cats.firstOrNull)?.id;
    _pocket = _s.suggestedPocketId;
  }

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    final v = _parse(_amount.text);
    if (v == null || v <= 0) return setState(() => _error = 'Escribe cuánto pagaste');
    if (_category == null || _pocket == null) return setState(() => _error = 'Elige categoría y cuenta');
    final nav = Navigator.of(context);
    final names = _s.inCart.map((i) => i.name).join(', ');
    await _s.checkout(
      amount: v,
      categoryId: _category!,
      pocketId: _pocket!,
      note: names.length > 80 ? '${names.substring(0, 77)}…' : names,
    );
    nav.pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return AlertDialog(
      title: const Text('Registrar compra'),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          TextField(
            controller: _amount,
            autofocus: true,
            keyboardType: TextInputType.number,
            inputFormatters: [ThousandsFormatter()],
            decoration: const InputDecoration(labelText: 'Total pagado', prefixText: '\$ '),
          ),
          const SizedBox(height: Tk.s4),
          Text('Categoría', style: text.titleSmall),
          const SizedBox(height: Tk.s2),
          Wrap(spacing: Tk.s2, runSpacing: Tk.s2, children: [
            for (final c in _s.categoriesOf(TxType.expense))
              ChoiceChip(
                avatar: Icon(c.iconData, size: 18, color: c.colorValue),
                label: Text(c.name),
                selected: _category == c.id,
                onSelected: (_) => setState(() => _category = c.id),
              ),
          ]),
          const SizedBox(height: Tk.s4),
          OutlinedButton.icon(
            onPressed: () async {
              final id = await showPocketPicker(context, selected: _pocket, title: 'Pagaste con');
              if (id != null) setState(() => _pocket = id);
            },
            icon: const Icon(Icons.account_balance_wallet_outlined, size: 20),
            label: Align(
                alignment: Alignment.centerLeft,
                child: Text(_pocket == null ? 'Elegir cuenta' : _s.pocketLabel(_pocket!))),
            style: OutlinedButton.styleFrom(
              foregroundColor: Tk.ink,
              side: const BorderSide(color: Tk.line),
              minimumSize: const Size.fromHeight(Tk.minTouch),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Tk.rTile)),
            ),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: Tk.s3),
              child: Text(_error!, style: const TextStyle(color: Tk.danger)),
            ),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
        FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(96, 44)),
            onPressed: _confirm,
            child: const Text('Registrar')),
      ],
    );
  }
}
