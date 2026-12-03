import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../data/app_state.dart';
import 'widgets.dart';

class SummaryScreen extends StatelessWidget {
  const SummaryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final scheme = Theme.of(context).colorScheme;
    final entries = s.spent.entries.where((e) => e.value > 0).toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final total = s.expense;
    final maxY = s.history
        .fold<int>(0, (m, h) => [m, h.income, h.expense].reduce((a, b) => a > b ? a : b));

    return Scaffold(
      appBar: AppBar(title: const MonthBar(), centerTitle: true),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 32), children: [
        Text('Gastos por categoría', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 12),
        if (entries.isEmpty)
          const SizedBox(
              height: 160,
              child: EmptyState(icon: Icons.pie_chart_outline, text: 'Sin gastos este mes'))
        else ...[
          SizedBox(
            height: 200,
            child: PieChart(PieChartData(
              centerSpaceRadius: 54,
              sectionsSpace: 2,
              sections: [
                for (final e in entries)
                  PieChartSectionData(
                    value: e.value.toDouble(),
                    color: s.category(e.key)?.colorValue ?? Colors.grey,
                    radius: 34,
                    showTitle: false,
                  ),
              ],
            )),
          ),
          const SizedBox(height: 8),
          for (final e in entries)
            ListTile(
              dense: true,
              leading: CircleAvatar(
                radius: 14,
                backgroundColor: s.category(e.key)?.colorValue ?? Colors.grey,
                child: Icon(s.category(e.key)?.iconData ?? Icons.category,
                    size: 16, color: Colors.white),
              ),
              title: Text(s.category(e.key)?.name ?? 'Sin categoría'),
              trailing: Text(
                  '${formatMoney(e.value)}  ·  ${(e.value * 100 / total).round()}%',
                  style: const TextStyle(fontWeight: FontWeight.w600)),
            ),
        ],
        const SizedBox(height: 24),
        Text('Últimos 6 meses', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 4),
        Row(children: [
          _Dot(Colors.green.shade600, 'Ingresos'),
          const SizedBox(width: 16),
          _Dot(Colors.red.shade400, 'Gastos'),
        ]),
        const SizedBox(height: 12),
        SizedBox(
          height: 200,
          child: maxY == 0
              ? const EmptyState(icon: Icons.bar_chart, text: 'Aún no hay historial')
              : BarChart(BarChartData(
                  maxY: maxY * 1.15,
                  gridData: const FlGridData(show: false),
                  borderData: FlBorderData(show: false),
                  titlesData: FlTitlesData(
                    leftTitles: const AxisTitles(),
                    topTitles: const AxisTitles(),
                    rightTitles: const AxisTitles(),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        getTitlesWidget: (v, _) {
                          final i = v.toInt();
                          if (i < 0 || i >= s.history.length) return const SizedBox();
                          return Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(
                                DateFormat('MMM', 'es_CO').format(s.history[i].month),
                                style: TextStyle(fontSize: 11, color: scheme.outline)),
                          );
                        },
                      ),
                    ),
                  ),
                  barTouchData: BarTouchData(
                    touchTooltipData: BarTouchTooltipData(
                      getTooltipItem: (group, _, rod, _) => BarTooltipItem(
                          formatMoney(rod.toY.round()),
                          TextStyle(color: scheme.onInverseSurface, fontSize: 12)),
                    ),
                  ),
                  barGroups: [
                    for (var i = 0; i < s.history.length; i++)
                      BarChartGroupData(x: i, barRods: [
                        BarChartRodData(
                            toY: s.history[i].income.toDouble(),
                            color: Colors.green.shade600,
                            width: 10,
                            borderRadius: BorderRadius.circular(3)),
                        BarChartRodData(
                            toY: s.history[i].expense.toDouble(),
                            color: Colors.red.shade400,
                            width: 10,
                            borderRadius: BorderRadius.circular(3)),
                      ]),
                  ],
                )),
        ),
      ]),
    );
  }
}

class _Dot extends StatelessWidget {
  final Color color;
  final String label;
  const _Dot(this.color, this.label);

  @override
  Widget build(BuildContext context) => Row(children: [
        Container(width: 10, height: 10, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 6),
        Text(label, style: Theme.of(context).textTheme.labelMedium),
      ]);
}
