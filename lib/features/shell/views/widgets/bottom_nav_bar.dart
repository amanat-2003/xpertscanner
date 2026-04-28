import 'package:flutter/material.dart';

import '../../../../core/constants/app_strings.dart';
import '../../providers/shell_tab_provider.dart';

class AppBottomNavBar extends StatelessWidget {
  const AppBottomNavBar({
    super.key,
    required this.activeTab,
    required this.onTabSelected,
  });

  final ShellTab activeTab;
  final ValueChanged<ShellTab> onTabSelected;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return BottomAppBar(
      shape: const CircularNotchedRectangle(),
      notchMargin: 8,
      color: colors.surface,
      elevation: 12,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _NavItem(
            icon: Icons.photo_library_outlined,
            activeIcon: Icons.photo_library,
            label: AppStrings.library,
            selected: activeTab == ShellTab.library,
            onTap: () => onTabSelected(ShellTab.library),
          ),
          // Notch hole reserved for FAB.
          const SizedBox(width: 56),
          _NavItem(
            icon: Icons.folder_outlined,
            activeIcon: Icons.folder,
            label: AppStrings.finder,
            selected: activeTab == ShellTab.finder,
            onTap: () => onTabSelected(ShellTab.finder),
          ),
        ],
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final color = selected ? colors.primary : colors.onSurfaceVariant;
    return Expanded(
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(selected ? activeIcon : icon, color: color),
              const SizedBox(height: 2),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  color: color,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
