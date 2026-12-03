import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../data/app_state.dart';

String monthLabel(DateTime m) {
  final s = DateFormat('MMMM yyyy', 'es_CO').format(m);
  return s[0].toUpperCase() + s.substring(1);
}

/// Selector de mes con flechas, para usar como título de AppBar.
class MonthBar extends StatelessWidget {
  const MonthBar({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    return Row(mainAxisSize: MainAxisSize.min, children: [
      IconButton(
          tooltip: 'Mes anterior',
          icon: const Icon(Icons.chevron_left),
          onPressed: () => s.shiftMonth(-1)),
      Text(monthLabel(s.month), style: Theme.of(context).textTheme.titleMedium),
      IconButton(
          tooltip: 'Mes siguiente',
          icon: const Icon(Icons.chevron_right),
          onPressed: () => s.shiftMonth(1)),
    ]);
  }
}

class EmptyState extends StatelessWidget {
  final IconData icon;
  final String text;
  const EmptyState({super.key, required this.icon, required this.text});

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 56, color: Theme.of(context).colorScheme.outline),
            const SizedBox(height: 12),
            Text(text,
                textAlign: TextAlign.center,
                style: TextStyle(color: Theme.of(context).colorScheme.outline)),
          ]),
        ),
      );
}
