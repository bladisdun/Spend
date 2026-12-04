import 'package:flutter/material.dart';

import 'theme.dart';

class NavItem {
  final IconData icon;
  final IconData selectedIcon;
  final String label; // para lectores de pantalla y tooltip
  const NavItem(this.icon, this.selectedIcon, this.label);
}

/// Barra inferior flotante en forma de píldora: solo íconos,
/// el activo va relleno sobre un óvalo gris claro.
class FloatingNavBar extends StatelessWidget {
  final List<NavItem> items;
  final int selected;
  final ValueChanged<int> onSelected;
  const FloatingNavBar({
    super.key,
    required this.items,
    required this.selected,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(Tk.s4, Tk.s2, Tk.s4, Tk.s3),
          child: Container(
            height: 68,
            padding: const EdgeInsets.all(Tk.s2),
            decoration: BoxDecoration(
              color: Tk.surface,
              borderRadius: BorderRadius.circular(34),
              boxShadow: const [
                BoxShadow(color: Color(0x1F111114), blurRadius: 24, offset: Offset(0, 8)),
                BoxShadow(color: Color(0x0F111114), blurRadius: 4, offset: Offset(0, 1)),
              ],
            ),
            child: Row(children: [
              for (var i = 0; i < items.length; i++)
                Expanded(
                  child: Semantics(
                    button: true,
                    selected: i == selected,
                    label: items[i].label,
                    excludeSemantics: true,
                    child: Tooltip(
                      message: items[i].label,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(28),
                        onTap: () => onSelected(i),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          curve: Curves.easeOut,
                          decoration: BoxDecoration(
                            color: i == selected ? const Color(0xFFEEEFF3) : Colors.transparent,
                            borderRadius: BorderRadius.circular(28),
                          ),
                          child: Center(
                            child: Icon(
                              i == selected ? items[i].selectedIcon : items[i].icon,
                              size: 28,
                              color: i == selected ? Tk.ink : Tk.inkSoft,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ]),
          ),
        ),
      );
}
