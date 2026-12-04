import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/hatchi_models.dart';
import '../theme/app_theme.dart';

class ResponsiveMainShell extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTabChanged;
  final PetModel pet;
  final int coins;
  final Widget child;

  const ResponsiveMainShell({
    super.key,
    required this.currentIndex,
    required this.onTabChanged,
    required this.pet,
    required this.coins,
    required this.child,
  });

  static const List<_NavTabSpec> _tabs = [
    _NavTabSpec(
      label: 'Home',
      icon: Icons.home_rounded,
      activeIcon: Icons.home_rounded,
      pillColor: Color(0xFFE3F2E8),
      accentColor: HatchiColors.primaryGreen,
      darkPillColor: Color(0xFF354D3B),
      darkAccentColor: HatchiColors.darkPrimaryGreen,
    ),
    _NavTabSpec(
      label: 'Room',
      icon: Icons.meeting_room_outlined,
      activeIcon: Icons.meeting_room_rounded,
      pillColor: Color(0xFFE6F1FB),
      accentColor: Color(0xFF2E78B7),
      darkPillColor: Color(0xFF273E52),
      darkAccentColor: Color(0xFF7CC0FF),
    ),
    _NavTabSpec(
      label: 'Store',
      icon: Icons.storefront_outlined,
      activeIcon: Icons.storefront_rounded,
      pillColor: Color(0xFFFFF3D6),
      accentColor: HatchiColors.goldDark,
      darkPillColor: Color(0xFF473C24),
      darkAccentColor: HatchiColors.darkGold,
    ),
    _NavTabSpec(
      label: 'Progress',
      icon: Icons.trending_up_outlined,
      activeIcon: Icons.trending_up_rounded,
      pillColor: Color(0xFFEDE7FA),
      accentColor: Color(0xFF6B4EC3),
      darkPillColor: Color(0xFF382D52),
      darkAccentColor: Color(0xFFC3A6FF),
    ),
    _NavTabSpec(
      label: 'Profile',
      icon: Icons.favorite_border_rounded,
      activeIcon: Icons.favorite_rounded,
      pillColor: Color(0xFFFCE6EE),
      accentColor: Color(0xFFC94A76),
      darkPillColor: Color(0xFF4A2B38),
      darkAccentColor: Color(0xFFFF8EB0),
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final navBg = isDark
        ? HatchiColors.darkSurfaceCard
        : const Color(0xFFFFFEF8);
    final navBorder = isDark
        ? HatchiColors.darkBorder
        : HatchiColors.borderSubtle;

    return Scaffold(
      body: SafeArea(child: child),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(14, 4, 14, 14),
        child: Container(
          height: 76,
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          decoration: BoxDecoration(
            color: navBg,
            borderRadius: BorderRadius.circular(30),
            border: Border.all(color: navBorder, width: 1.5),
            boxShadow: isDark
                ? const [
                    BoxShadow(
                      color: Color(0x4D000000),
                      blurRadius: 18,
                      offset: Offset(0, 8),
                    ),
                  ]
                : const [
                    BoxShadow(
                      color: Color(0x1C3D5A4A),
                      blurRadius: 20,
                      offset: Offset(0, 8),
                    ),
                    BoxShadow(
                      color: Color(0x0D000000),
                      blurRadius: 4,
                      offset: Offset(0, 1),
                    ),
                  ],
          ),
          child: Row(
            children: List.generate(_tabs.length, (index) {
              final spec = _tabs[index];
              final isSelected = currentIndex == index;

              return Expanded(
                child: _CuteNavButton(
                  spec: spec,
                  isSelected: isSelected,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    onTabChanged(index);
                  },
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}

class _NavTabSpec {
  final String label;
  final IconData icon;
  final IconData activeIcon;
  final Color pillColor;
  final Color accentColor;
  final Color darkPillColor;
  final Color darkAccentColor;

  const _NavTabSpec({
    required this.label,
    required this.icon,
    required this.activeIcon,
    required this.pillColor,
    required this.accentColor,
    required this.darkPillColor,
    required this.darkAccentColor,
  });
}

class _CuteNavButton extends StatefulWidget {
  final _NavTabSpec spec;
  final bool isSelected;
  final VoidCallback onTap;

  const _CuteNavButton({
    required this.spec,
    required this.isSelected,
    required this.onTap,
  });

  @override
  State<_CuteNavButton> createState() => _CuteNavButtonState();
}

class _CuteNavButtonState extends State<_CuteNavButton> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    final spec = widget.spec;
    final active = widget.isSelected;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final pill = isDark ? spec.darkPillColor : spec.pillColor;
    final accent = isDark ? spec.darkAccentColor : spec.accentColor;
    final inactiveColor = isDark
        ? HatchiColors.darkTextMuted
        : HatchiColors.textMuted;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _isPressed = true),
      onTapUp: (_) => setState(() => _isPressed = false),
      onTapCancel: () => setState(() => _isPressed = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _isPressed ? 0.93 : (active ? 1.03 : 1.0),
        duration: const Duration(milliseconds: 140),
        curve: Curves.easeOutBack,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          margin: const EdgeInsets.symmetric(horizontal: 2),
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 5),
          decoration: BoxDecoration(
            color: active ? pill : Colors.transparent,
            borderRadius: BorderRadius.circular(22),
            border: active
                ? Border.all(
                    color: accent.withValues(alpha: isDark ? 0.35 : 0.22),
                    width: 1.2,
                  )
                : null,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                active ? spec.activeIcon : spec.icon,
                size: active ? 23 : 21,
                color: active ? accent : inactiveColor,
              ),
              const SizedBox(height: 3),
              Text(
                spec.label,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10.5,
                  height: 1.05,
                  fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                  color: active ? accent : inactiveColor,
                ),
              ),
              const SizedBox(height: 3),
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                width: active ? 12 : 0,
                height: 4,
                decoration: BoxDecoration(
                  color: active ? accent : Colors.transparent,
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
