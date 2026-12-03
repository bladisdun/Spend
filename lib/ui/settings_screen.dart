import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../data/app_state.dart';
import '../data/models.dart';

const _palette = [
  0xFFEF6C00, 0xFF1E88E5, 0xFF6D4C41, 0xFFE53935, 0xFF8E24AA,
  0xFF3949AB, 0xFFD81B60, 0xFF43A047, 0xFF00897B, 0xFF757575,
];

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  void _msg(BuildContext context, String text) => ScaffoldMessenger.of(context)
    ..clearSnackBars()
    ..showSnackBar(SnackBar(content: Text(text)));

  Future<void> _export(BuildContext context) async {
    final s = context.read<AppState>();
    final json = await s.repo.exportJson();
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/gastos_respaldo.json');
    await file.writeAsString(json);
    await SharePlus.instance.share(ShareParams(files: [XFile(file.path)], text: 'Respaldo de Gastos'));
  }

  Future<void> _import(BuildContext context) async {
    final s = context.read<AppState>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Importar respaldo'),
        content: const Text('Esto reemplazará TODOS tus datos actuales por los del archivo. ¿Continuar?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Reemplazar')),
        ],
      ),
    );
    if (ok != true) return;
    final res = await FilePicker.pickFiles(type: FileType.any);
    if (res.isEmpty) return;
    try {
      final bytes = await res.first.readAsBytes();
      await s.importBackup(utf8.decode(bytes));
      if (context.mounted) _msg(context, 'Respaldo importado');
    } on FormatException catch (e) {
      if (context.mounted) _msg(context, e.message.isEmpty ? 'Archivo inválido' : e.message);
    }
  }

  Future<void> _editCategory(BuildContext context, Category? c) async {
    final s = context.read<AppState>();
    final result = await showDialog<Category>(
      context: context,
      builder: (_) => _CategoryDialog(initial: c),
    );
    if (result != null) await s.saveCategory(result);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    return Scaffold(
      appBar: AppBar(title: const Text('Ajustes')),
      body: ListView(children: [
        const _Header('Respaldo'),
        ListTile(
          leading: const Icon(Icons.upload_file),
          title: const Text('Exportar datos'),
          subtitle: const Text('Guarda una copia en un archivo JSON'),
          onTap: () => _export(context),
        ),
        ListTile(
          leading: const Icon(Icons.download),
          title: const Text('Importar datos'),
          subtitle: const Text('Reemplaza los datos actuales'),
          onTap: () => _import(context),
        ),
        const Divider(),
        const _Header('Categorías'),
        for (final c in s.categories)
          ListTile(
            leading: CircleAvatar(
              backgroundColor: c.colorValue.withValues(alpha: 0.18),
              child: Icon(c.iconData, color: c.colorValue),
            ),
            title: Text(c.name),
            subtitle: Text(c.type == TxType.expense ? 'Gasto' : 'Ingreso'),
            onTap: () => _editCategory(context, c),
            trailing: IconButton(
              tooltip: 'Eliminar',
              icon: const Icon(Icons.delete_outline),
              onPressed: () async {
                final ok = await s.deleteCategory(c.id!);
                if (!ok && context.mounted) {
                  _msg(context, 'No se puede borrar: tiene movimientos registrados');
                }
              },
            ),
          ),
        ListTile(
          leading: const Icon(Icons.add),
          title: const Text('Nueva categoría'),
          onTap: () => _editCategory(context, null),
        ),
        const SizedBox(height: 32),
      ]),
    );
  }
}

class _Header extends StatelessWidget {
  final String text;
  const _Header(this.text);
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
        child: Text(text, style: Theme.of(context).textTheme.titleSmall?.copyWith(
            color: Theme.of(context).colorScheme.primary)),
      );
}

class _CategoryDialog extends StatefulWidget {
  final Category? initial;
  const _CategoryDialog({this.initial});
  @override
  State<_CategoryDialog> createState() => _CategoryDialogState();
}

class _CategoryDialogState extends State<_CategoryDialog> {
  late final TextEditingController _name;
  late String _icon;
  late int _color;
  late TxType _type;

  @override
  void initState() {
    super.initState();
    final c = widget.initial;
    _name = TextEditingController(text: c?.name ?? '');
    _icon = c?.icon ?? 'other';
    _color = c?.color ?? _palette.first;
    _type = c?.type ?? TxType.expense;
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.initial == null ? 'Nueva categoría' : 'Editar categoría'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            TextField(controller: _name, autofocus: true, decoration: const InputDecoration(labelText: 'Nombre')),
            const SizedBox(height: 12),
            if (widget.initial == null)
              SegmentedButton<TxType>(
                segments: const [
                  ButtonSegment(value: TxType.expense, label: Text('Gasto')),
                  ButtonSegment(value: TxType.income, label: Text('Ingreso')),
                ],
                selected: {_type},
                onSelectionChanged: (v) => setState(() => _type = v.first),
              ),
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final e in kIcons.entries)
                ChoiceChip(
                  label: Icon(e.value, size: 20),
                  selected: _icon == e.key,
                  onSelected: (_) => setState(() => _icon = e.key),
                ),
            ]),
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final c in _palette)
                GestureDetector(
                  onTap: () => setState(() => _color = c),
                  child: CircleAvatar(
                    radius: 14,
                    backgroundColor: Color(c),
                    child: _color == c ? const Icon(Icons.check, size: 16, color: Colors.white) : null,
                  ),
                ),
            ]),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
          FilledButton(
            onPressed: () {
              final name = _name.text.trim();
              if (name.isEmpty) return;
              Navigator.pop(
                  context,
                  Category(
                      id: widget.initial?.id,
                      name: name,
                      icon: _icon,
                      color: _color,
                      type: _type));
            },
            child: const Text('Guardar'),
          ),
        ],
      );
}
