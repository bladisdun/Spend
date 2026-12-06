import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../data/app_state.dart';
import '../data/models.dart';
import 'theme.dart';
import 'widgets.dart';

class SummaryScreen extends StatelessWidget {
  const SummaryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final text = Theme.of(context).textTheme;
    final entries = s.spent.entries.where((e) => e.value > 0).toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final total = s.expense;

    final segments = [
      for (final e in entries)
        RingSegment(e.value / total, s.category(e.key)?.colorValue ?? Tk.inkSoft),
    ];

    final summary = entries.isEmpty
        ? 'Sin gastos este mes'
        : 'Gastado ${formatMoney(total)}. ${entries.take(3).map((e) => '${s.category(e.key)?.name ?? 'Otros'} ${(e.value * 100 / total).round()} por ciento').join(', ')}';

    return Scaffold(
      appBar: AppBar(
        title: const MonthPill(),
        centerTitle: false,
        titleSpacing: Tk.s2,
      ),
      body: SheetPage(
        header: Padding(
          padding: const EdgeInsets.only(bottom: Tk.s5),
          child: Semantics(
            label: summary,
            child: Center(
              child: SpendRing(
                segments: segments,
                center: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text('Gastado en ${monthName(s.month)}', style: text.bodySmall),
                  const SizedBox(height: Tk.s1),
                  Text(formatMoney(total), style: text.headlineMedium),
                ]),
              ),
            ),
          ),
        ),
        children: [
          const SheetTitle('Gastos por categoría'),
          if (entries.isEmpty)
            const SizedBox(
                height: 220,
                child: EmptyState(
                    icon: Icons.pie_chart_outline,
                    text: 'Sin gastos este mes.\nCuando registres uno, lo verás aquí.'))
          else
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Tk.s4),
              child: Wrap(spacing: Tk.s3, runSpacing: Tk.s3, children: [
                for (final e in entries)
                  SizedBox(
                    width: (MediaQuery.sizeOf(context).width - Tk.s4 * 2 - Tk.s3) / 2,
                    child: _CategoryTile(
                      amount: e.value,
                      percent: (e.value * 100 / total).round(),
                      cat: s.category(e.key),
                    ),
                  ),
              ]),
            ),
          const SizedBox(height: Tk.s6),
          const SheetTitle('Últimos 6 meses'),
          const _HistoryChart(),
        ],
      ),
    );
  }
}

class _CategoryTile extends StatelessWidget {
  final int amount;
  final int percent;
  final Category? cat;
  const _CategoryTile({required this.amount, required this.percent, required this.cat});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Semantics(
      container: true,
      label: '${cat?.name ?? 'Otros'}: ${formatMoney(amount)}, $percent por ciento',
      child: ExcludeSemantics(
        child: Container(
          padding: const EdgeInsets.all(Tk.s4),
          decoration: Tk.tile(color: Tk.chip),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Flexible(
                  child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(formatMoney(amount), style: text.titleMedium))),
              const SizedBox(width: Tk.s2),
              Text('$percent%', style: text.titleSmall),
            ]),
            const SizedBox(height: Tk.s1),
            Text(cat?.name ?? 'Otros', style: text.bodySmall),
            const SizedBox(height: Tk.s4),
            CategoryDot(cat, size: 36, solid: true),
          ]),
        ),
      ),
    );
  }
}

class _HistoryChart extends StatelessWidget {
  const _HistoryChart();

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final text = Theme.of(context).textTheme;
    final maxY = s.history
        .fold<int>(0, (m, h) => [m, h.income, h.expense].reduce((a, b) => a > b ? a : b));

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: Tk.s4),
      padding: const EdgeInsets.fromLTRB(Tk.s4, Tk.s4, Tk.s4, Tk.s3),
      decoration: Tk.tile(),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          _Legend(Tk.income, 'Ingresos'),
          const SizedBox(width: Tk.s4),
          _Legend(Tk.expense, 'Gastos'),
        ]),
        const SizedBox(height: Tk.s4),
        SizedBox(
          height: 180,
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
                          final current = i == s.history.length - 1;
                          return Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(DateFormat('MMM', 'es_CO').format(s.history[i].month),
                                style: text.labelMedium?.copyWith(
                                    color: current ? Tk.ink : Tk.inkSoft,
                                    fontWeight: current ? FontWeight.w800 : FontWeight.w500)),
                          );
                        },
                      ),
                    ),
                  ),
                  barTouchData: BarTouchData(
                    touchTooltipData: BarTouchTooltipData(
                      getTooltipColor: (_) => Tk.ink,
                      getTooltipItem: (group, _, rod, _) => BarTooltipItem(
                          formatMoney(rod.toY.round()),
                          const TextStyle(
                              fontFamily: 'PlusJakartaSans',
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w700)),
                    ),
                  ),
                  barGroups: [
                    for (var i = 0; i < s.history.length; i++)
                      BarChartGroupData(x: i, barsSpace: 4, barRods: [
                        BarChartRodData(
                            toY: s.history[i].income.toDouble(),
                            color: Tk.income,
                            width: 11,
                            borderRadius: const BorderRadius.vertical(top: Radius.circular(6))),
                        BarChartRodData(
                            toY: s.history[i].expense.toDouble(),
                            color: Tk.expense,
                            width: 11,
                            borderRadius: const BorderRadius.vertical(top: Radius.circular(6))),
                      ]),
                  ],
                )),
        ),
      ]),
    );
  }
}

class _Legend extends StatelessWidget {
  final Color color;
  final String label;
  const _Legend(this.color, this.label);

  @override
  Widget build(BuildContext context) => Row(children: [
        Container(width: 10, height: 10, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 6),
        Text(label, style: Theme.of(context).textTheme.labelMedium),
      ]);
}
