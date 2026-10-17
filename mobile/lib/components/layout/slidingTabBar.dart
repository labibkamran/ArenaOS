// Bottom navigation: matte bar with a brand-tint pill that springs to the active tab and can be dragged to snap between tabs
import 'package:flutter/material.dart';

import '../../theme/appTheme.dart';

class TabItem {
  const TabItem({required this.label, required this.icon, required this.selectedIcon});

  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

class SlidingTabBar extends StatefulWidget {
  const SlidingTabBar({super.key, required this.items, required this.index, required this.onSelected});

  final List<TabItem> items;
  final int index;
  final ValueChanged<int> onSelected;

  @override
  State<SlidingTabBar> createState() => _SlidingTabBarState();
}

class _SlidingTabBarState extends State<SlidingTabBar> {
  double? _dragX;
  double _dragStart = 0;

  @override
  Widget build(BuildContext context) {
    final brand = Theme.of(context).colorScheme.primary;
    final reduceMotion = MediaQuery.of(context).disableAnimations;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.card,
        border: Border(top: BorderSide(color: AppColors.divider)),
      ),
      child: Padding(
        padding: EdgeInsets.only(top: AppSpacing.sm, bottom: AppSpacing.sm + bottomInset),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final tabWidth = constraints.maxWidth / widget.items.length;
            final restingX = widget.index * tabWidth;
            final pillX = (_dragX ?? restingX).clamp(0.0, tabWidth * (widget.items.length - 1));
            return GestureDetector(
              behavior: HitTestBehavior.translucent,
              onHorizontalDragStart: (_) => setState(() {
                _dragStart = restingX;
                _dragX = restingX;
              }),
              onHorizontalDragUpdate: (details) => setState(() => _dragX = (_dragX ?? _dragStart) + details.delta.dx),
              onHorizontalDragEnd: (_) {
                final target = ((_dragX ?? restingX) / tabWidth).round().clamp(0, widget.items.length - 1);
                setState(() => _dragX = null);
                if (target != widget.index) widget.onSelected(target);
              },
              child: SizedBox(
                height: 60,
                child: Stack(
                  children: [
                    AnimatedPositioned(
                      duration: _dragX != null || reduceMotion ? Duration.zero : const Duration(milliseconds: 320),
                      curve: Curves.easeOutBack,
                      left: pillX + AppSpacing.sm,
                      top: 0,
                      bottom: 0,
                      width: tabWidth - AppSpacing.md,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: brand.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(AppSpacing.md),
                        ),
                      ),
                    ),
                    Row(
                      children: [
                        for (var i = 0; i < widget.items.length; i++)
                          Expanded(child: _TabButton(item: widget.items[i], selected: i == widget.index, onTap: () => widget.onSelected(i))),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _TabButton extends StatelessWidget {
  const _TabButton({required this.item, required this.selected, required this.onTap});

  final TabItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? Theme.of(context).colorScheme.primary : AppColors.muted;
    return Semantics(
      button: true,
      selected: selected,
      label: item.label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(selected ? item.selectedIcon : item.icon, size: 24, color: color),
            const SizedBox(height: 2),
            Text(
              item.label,
              maxLines: 1,
              overflow: TextOverflow.fade,
              softWrap: false,
              style: TextStyle(fontSize: 12, fontWeight: selected ? FontWeight.w700 : FontWeight.w500, color: color),
            ),
          ],
        ),
      ),
    );
  }
}
