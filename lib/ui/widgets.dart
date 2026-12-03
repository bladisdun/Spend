import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../data/app_state.dart';
import '../data/models.dart';
import 'theme.dart';

String monthLabel(DateTime m) {
  final s = DateFormat('MMMM yyyy', 'es_CO').format(m);
  return s[0].toUpperCase() + s.substring(1);
}

String monthName(DateTime m) => DateFormat('MMMM', 'es_CO').format(m);

/// "Hoy", "Ayer" o "mié 12 nov".
String dayLabel(DateTime d, {DateTime? now}) {
  final n = now ?? DateTime.now();
  final a = DateTime(d.year, d.month, d.day);
  final t = DateTime(n.year, n.month, n.day);
  final diff = t.difference(a).inDays;
  if (diff == 0) return 'Hoy';
  if (diff == 1) return 'Ayer';
  return DateFormat('EEE d MMM', 'es_CO').format(d);
}

// ---------------------------------------------------------------- Botones

class RoundIconButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  const RoundIconButton({super.key, required this.icon, required this.tooltip, required this.onPressed});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(right: Tk.s4),
        child: Material(
          color: Tk.surface,
          shape: const CircleBorder(side: BorderSide(color: Tk.line)),
          child: IconButton(
            tooltip: tooltip,
            icon: Icon(icon, size: 22),
            constraints: const BoxConstraints(minWidth: Tk.minTouch, minHeight: Tk.minTouch),
            onPressed: onPressed,
          ),
        ),
      );
}

/// Selector de mes en píldora blanca.
class MonthPill extends StatelessWidget {
  const MonthPill({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    return Padding(
      padding: const EdgeInsets.only(left: Tk.s2),
      child: DecoratedBox(
        decoration: ShapeDecoration(
            color: Tk.surface, shape: StadiumBorder(side: const BorderSide(color: Tk.line))),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          IconButton(
              tooltip: 'Mes anterior',
              icon: const Icon(Icons.chevron_left),
              constraints: const BoxConstraints(minWidth: Tk.minTouch, minHeight: Tk.minTouch),
              onPressed: () => s.shiftMonth(-1)),
          Text(monthLabel(s.month), style: Theme.of(context).textTheme.titleSmall),
          IconButton(
              tooltip: 'Mes siguiente',
              icon: const Icon(Icons.chevron_right),
              constraints: const BoxConstraints(minWidth: Tk.minTouch, minHeight: Tk.minTouch),
              onPressed: () => s.shiftMonth(1)),
        ]),
      ),
    );
  }
}

class PillButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback onPressed;
  const PillButton({super.key, required this.label, required this.icon, required this.onPressed});

  @override
  Widget build(BuildContext context) => FilledButton.icon(
        onPressed: onPressed,
        icon: Icon(icon, size: 20),
        iconAlignment: IconAlignment.end,
        label: Text(label),
      );
}

// ---------------------------------------------------------------- Estructura

/// Cabecera sobre fondo gris + hoja blanca con asa, como en la referencia.
class SheetPage extends StatelessWidget {
  final Widget header;
  final List<Widget> children;
  const SheetPage({super.key, required this.header, required this.children});

  @override
  Widget build(BuildContext context) => CustomScrollView(slivers: [
        SliverToBoxAdapter(child: header),
        SliverFillRemaining(
          hasScrollBody: false,
          child: Container(
            decoration: const BoxDecoration(
              color: Tk.surface,
              borderRadius: BorderRadius.vertical(top: Radius.circular(Tk.rSheet)),
            ),
            padding: const EdgeInsets.only(bottom: Tk.s8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Center(
                child: Container(
                  margin: const EdgeInsets.symmetric(vertical: Tk.s3),
                  width: 44,
                  height: 5,
                  decoration: BoxDecoration(
                      color: Tk.line, borderRadius: BorderRadius.circular(3)),
                ),
              ),
              ...children,
            ]),
          ),
        ),
      ]);
}

class SheetTitle extends StatelessWidget {
  final String text;
  final Widget? trailing;
  const SheetTitle(this.text, {super.key, this.trailing});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(Tk.s5, Tk.s2, Tk.s5, Tk.s3),
        child: Row(children: [
          Expanded(child: Text(text, style: Theme.of(context).textTheme.titleLarge)),
          ?trailing,
        ]),
      );
}

class EmptyState extends StatelessWidget {
  final IconData icon;
  final String text;
  const EmptyState({super.key, required this.icon, required this.text});

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(Tk.s8),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 64,
              height: 64,
              decoration: const BoxDecoration(color: Tk.chip, shape: BoxShape.circle),
              child: Icon(icon, size: 30, color: Tk.inkSoft),
            ),
            const SizedBox(height: Tk.s3),
            Text(text,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Tk.inkSoft)),
          ]),
        ),
      );
}

class CategoryDot extends StatelessWidget {
  final Category? cat;
  final double size;
  final bool solid;
  const CategoryDot(this.cat, {super.key, this.size = 44, this.solid = false});

  @override
  Widget build(BuildContext context) {
    final c = cat?.colorValue ?? Tk.inkSoft;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
          shape: BoxShape.circle, color: solid ? c : c.withValues(alpha: 0.14)),
      child: Icon(cat?.iconData ?? Icons.category,
          size: size * 0.5, color: solid ? Colors.white : c),
    );
  }
}

/// Barra fina de límite (como "Transfer Limit" de la referencia).
class LimitBar extends StatelessWidget {
  final double ratio;
  final Color color;
  const LimitBar({super.key, required this.ratio, this.color = Tk.ink});

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(4),
        child: LinearProgressIndicator(
          value: ratio.clamp(0.0, 1.0),
          minHeight: 6,
          color: color,
          backgroundColor: Tk.line,
        ),
      );
}

// ---------------------------------------------------------------- Bolsillo

/// Pieza central de Inicio: saldo dentro de un "bolsillo" con Ingresos y Gastos asomando.
class PocketCard extends StatelessWidget {
  final int balance;
  final int income;
  final int expense;
  final bool hidden;
  final VoidCallback onToggleHidden;
  const PocketCard({
    super.key,
    required this.balance,
    required this.income,
    required this.expense,
    required this.hidden,
    required this.onToggleHidden,
  });

  String _fmt(int v) => hidden ? '••••••' : formatMoney(v);

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    Widget tab(String label, int value, Color color, double top) => Positioned(
          top: top,
          left: Tk.s8,
          right: Tk.s8,
          height: 84,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: Tk.s5),
            alignment: Alignment.topCenter,
            decoration: BoxDecoration(
              color: color,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
            ),
            child: Padding(
              padding: const EdgeInsets.only(top: Tk.s2),
              child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Text(label, style: t.titleSmall?.copyWith(color: Tk.ink)),
                Text(_fmt(value), style: t.titleSmall?.copyWith(color: Tk.ink)),
              ]),
            ),
          ),
        );

    return Semantics(
      container: true,
      label: hidden
          ? 'Balance del mes oculto'
          : 'Balance del mes ${formatMoney(balance)}. Ingresos ${formatMoney(income)}. Gastos ${formatMoney(expense)}',
      child: SizedBox(
        height: 288,
        child: Stack(children: [
          tab('Ingresos', income, Tk.income, 0),
          tab('Gastos', expense, Tk.expense, 34),
          Positioned(
            top: 74,
            left: 0,
            right: 0,
            bottom: 0,
            child: CustomPaint(
              painter: _PocketPainter(),
              child: Padding(
                padding: const EdgeInsets.all(Tk.s6),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Text('Balance del mes',
                      style: t.bodyMedium?.copyWith(color: Colors.white.withValues(alpha: 0.92))),
                  const SizedBox(height: Tk.s1),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(_fmt(balance),
                        style: t.headlineLarge?.copyWith(color: Colors.white)),
                  ),
                  const SizedBox(height: Tk.s4),
                  OutlinedButton.icon(
                    onPressed: onToggleHidden,
                    icon: Icon(hidden ? Icons.visibility : Icons.visibility_off, size: 18),
                    label: Text(hidden ? 'Mostrar saldo' : 'Ocultar saldo'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: BorderSide(color: Colors.white.withValues(alpha: 0.7)),
                      shape: const StadiumBorder(),
                      minimumSize: const Size(0, Tk.minTouch),
                      textStyle: const TextStyle(
                          fontFamily: 'PlusJakartaSans', fontWeight: FontWeight.w600),
                    ),
                  ),
                ]),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

class _PocketPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final r = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(32));
    canvas.drawRRect(r, Paint()..color = Tk.pocket);
    // Costura punteada interior.
    final inner = r.deflate(10);
    final path = Path()..addRRect(inner);
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.32)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    for (final m in path.computeMetrics()) {
      var d = 0.0;
      while (d < m.length) {
        canvas.drawPath(m.extractPath(d, math.min(d + 5, m.length)), paint);
        d += 9;
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

// ---------------------------------------------------------------- Anillo

class RingSegment {
  final double fraction; // 0..1
  final Color color;
  const RingSegment(this.fraction, this.color);
}

class SpendRing extends StatelessWidget {
  final List<RingSegment> segments;
  final Widget center;
  final double size;
  const SpendRing({super.key, required this.segments, required this.center, this.size = 300});

  static const stroke = 28.0;

  @override
  Widget build(BuildContext context) {
    final radius = size / 2 - 46;
    final chips = <Widget>[];
    var a = -math.pi / 2;
    for (final s in segments) {
      final sweep = s.fraction * 2 * math.pi;
      if (s.fraction >= 0.05) {
        final mid = a + sweep / 2;
        final pos = Offset(size / 2 + math.cos(mid) * (radius + stroke / 2 + 6),
            size / 2 + math.sin(mid) * (radius + stroke / 2 + 6));
        chips.add(Positioned(
          left: pos.dx - 22,
          top: pos.dy - 13,
          width: 44,
          height: 26,
          child: Container(
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.92),
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: Tk.line),
            ),
            child: Text('${(s.fraction * 100).round()}%',
                style: const TextStyle(
                    fontFamily: 'PlusJakartaSans', fontSize: 12, fontWeight: FontWeight.w700, color: Tk.ink)),
          ),
        ));
      }
      a += sweep;
    }
    return ExcludeSemantics(
      child: SizedBox(
        width: size,
        height: size,
        child: Stack(alignment: Alignment.center, children: [
          CustomPaint(size: Size(size, size), painter: _RingPainter(segments, radius)),
          center,
          ...chips,
        ]),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  final List<RingSegment> segments;
  final double radius;
  _RingPainter(this.segments, this.radius);

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final rect = Rect.fromCircle(center: c, radius: radius);
    final capAngle = (SpendRing.stroke / 2) / radius;
    const gap = 0.05;

    // Pista vacía.
    canvas.drawCircle(
        c, radius, Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = SpendRing.stroke
          ..color = Tk.line.withValues(alpha: segments.isEmpty ? 1 : 0));

    var start = -math.pi / 2;
    for (final s in segments) {
      final total = s.fraction * 2 * math.pi;
      var from = start + capAngle + gap / 2;
      var sweep = total - 2 * capAngle - gap;
      if (sweep < 0.001) {
        from = start + total / 2;
        sweep = 0.001;
      }
      final glow = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = SpendRing.stroke
        ..color = s.color.withValues(alpha: 0.38)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 16);
      final solid = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = SpendRing.stroke
        ..color = s.color;
      canvas.drawArc(rect, from, sweep, false, glow);
      canvas.drawArc(rect, from, sweep, false, solid);
      start += total;
    }
  }

  @override
  bool shouldRepaint(covariant _RingPainter old) =>
      old.segments != segments || old.radius != radius;
}
