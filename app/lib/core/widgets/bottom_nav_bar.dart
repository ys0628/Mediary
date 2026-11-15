import 'package:flutter/material.dart';
import '../constants/app_assets.dart';

class BottomNavBar extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;

  const BottomNavBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return NavigationBar(
      selectedIndex: currentIndex,
      onDestinationSelected: onTap,
      destinations: const [
        NavigationDestination(
          icon: ImageIcon(AssetImage(AppAssets.icHome)),
          selectedIcon: ImageIcon(AssetImage(AppAssets.icHomeFilled)),
          label: '홈',
        ),
        NavigationDestination(
          icon: ImageIcon(AssetImage(AppAssets.icPill)),
          selectedIcon: ImageIcon(AssetImage(AppAssets.icPillFilled)),
          label: '내 약',
        ),
        NavigationDestination(
          icon: ImageIcon(AssetImage(AppAssets.icCalendar)),
          selectedIcon: ImageIcon(AssetImage(AppAssets.icCalendarFilled)),
          label: '복약캘린더',
        ),
      ],
    );
  }
}