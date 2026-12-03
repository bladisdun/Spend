import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/app_state.dart';
import 'theme.dart';
import 'widgets.dart';

/// Hoja inferior para elegir un bolsillo, agrupados por cartera. Devuelve su id.
Future<int?> showPocketPicker(BuildContext context,
    {int? selected, int? exclude, String title = 'Elegir cuenta'}) {
  return showModalBottomSheet<int>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Tk.surface,
    showDragHandle: true,
    shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(Tk.rSheet))),
    builder: (ctx) => _PocketPicker(title: title, selected: selected, exclude: exclude),
  );
}

class _PocketPicker extends StatelessWidget {
  final String title;
  final int? selected;
  final int? exclude;
  const _PocketPicker({required this.title, this.selected, this.exclude});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final text = Theme.of(context).textTheme;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.7),
        child: ListView(shrinkWrap: true, padding: const EdgeInsets.only(bottom: Tk.s4), children: [
          SheetTitle(title),
          for (final w in s.wallets) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(Tk.s5, Tk.s2, Tk.s5, Tk.s1),
              child: Row(children: [
                Icon(w.iconData, size: 16, color: w.colorValue),
                const SizedBox(width: Tk.s2),
                Text(w.name, style: text.bodySmall),
              ]),
            ),
            for (final p in s.pocketsOf(w.id!).where((p) => p.id != exclude))
              ListTile(
                minVerticalPadding: Tk.s3,
                selected: p.id == selected,
                selectedTileColor: Tk.chip,
                contentPadding: const EdgeInsets.symmetric(horizontal: Tk.s5),
                title: Text(p.isDefault ? w.name : p.name, style: text.titleSmall),
                subtitle: p.isDefault
                    ? Text(w.isCredit ? 'Tarjeta de crédito' : 'Disponible', style: text.bodySmall)
                    : Text(w.name, style: text.bodySmall),
                trailing: Text(formatMoney(s.balanceOfPocket(p.id!)), style: text.titleSmall),
                onTap: () => Navigator.pop(context, p.id),
              ),
          ],
        ]),
      ),
    );
  }
}
