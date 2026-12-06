import 'package:flutter/material.dart';

/// Como IndexedStack (conserva el estado de cada pestaña), pero la pestaña nueva
/// entra con un fundido y un leve desplazamiento en vez de aparecer de golpe.
/// Solo la pestaña activa está visible y recibe toques: nunca se superponen dos.
class FadeIndexedStack extends StatefulWidget {
  final int index;
  final List<Widget> children;
  const FadeIndexedStack({super.key, required this.index, required this.children});

  @override
  State<FadeIndexedStack> createState() => _FadeIndexedStackState();
}

class _FadeIndexedStackState extends State<FadeIndexedStack> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 220), value: 1);
  late final Animation<double> _curve = CurvedAnimation(parent: _c, curve: Curves.easeOut);

  @override
  void didUpdateWidget(FadeIndexedStack old) {
    super.didUpdateWidget(old);
    if (old.index != widget.index) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(fit: StackFit.expand, children: [
        for (var i = 0; i < widget.children.length; i++)
          Offstage(
            offstage: i != widget.index,
            child: TickerMode(
              enabled: i == widget.index,
              // Misma estructura para todas las pestañas: si cambiara al activarse,
              // Flutter recrearía la pantalla y perdería su scroll y su estado.
              child: Builder(builder: (_) {
                final Animation<double> anim = i == widget.index ? _curve : kAlwaysCompleteAnimation;
                return FadeTransition(
                  opacity: anim,
                  child: AnimatedBuilder(
                    animation: anim,
                    builder: (_, child) =>
                        Transform.translate(offset: Offset(0, 10 * (1 - anim.value)), child: child),
                    child: widget.children[i],
                  ),
                );
              }),
            ),
          ),
      ]);
}
