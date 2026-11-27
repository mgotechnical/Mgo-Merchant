import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

/// Tabs with a floating green navigation bar.
class ShellScaffold extends StatelessWidget {
  const ShellScaffold({super.key, required this.shell});

  final StatefulNavigationShell shell;

  static const _tabs = [
    ('Home', Icons.home_outlined, Icons.home_rounded),
    ('Listings', Icons.diamond_outlined, Icons.diamond),
    ('Reports', Icons.bar_chart_outlined, Icons.bar_chart_rounded),
    ('Customers', Icons.people_outline_rounded, Icons.people_rounded),
    ('Profile', Icons.storefront_outlined, Icons.storefront_rounded),
  ];

  @override
  Widget build(BuildContext context) => Scaffold(
    body: shell,
    bottomNavigationBar: ColoredBox(
      color: AppColors.background,
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: 10),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: AppColors.headerGradient,
              borderRadius: BorderRadius.circular(28),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x40011F18),
                  blurRadius: 20,
                  offset: Offset(0, 8),
                ),
              ],
            ),
            child: Material(
              type: MaterialType.transparency,
              // Large text must not push the labels out of the bar.
              child: MediaQuery.withClampedTextScaling(
                maxScaleFactor: 1.2,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Row(
                    children: [
                      for (final (index, (label, icon, selected))
                          in _tabs.indexed)
                        Expanded(
                          child: _NavItem(
                            label: label,
                            icon: shell.currentIndex == index ? selected : icon,
                            selected: shell.currentIndex == index,
                            onTap: () => shell.goBranch(
                              index,
                              initialLocation: index == shell.currentIndex,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    label: label,
    excludeSemantics: true,
    onTap: onTap,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(24),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              width: selected ? 52 : 36,
              height: 30,
              decoration: BoxDecoration(
                gradient: selected ? AppColors.goldGradient : null,
                borderRadius: BorderRadius.circular(AppRadius.pill),
              ),
              child: Icon(
                icon,
                size: 21,
                color: selected ? AppColors.royal : AppColors.onDarkMuted,
              ),
            ),
            const SizedBox(height: 3),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? AppColors.goldLight : AppColors.onDarkMuted,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
