import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:fluent_ui/fluent_ui.dart' as fluent;

import 'platform_profile.dart';

/// Navigation chrome adapts to the host OS while keeping vault screens shared.
class PlatformNavigationShell extends StatelessWidget {
  const PlatformNavigationShell({
    required this.profile,
    required this.selectedIndex,
    required this.onDestinationSelected,
    required this.pages,
    this.floatingActionButton,
    super.key,
  });

  final PlatformProfile profile;
  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final List<Widget> pages;
  final Widget? floatingActionButton;

  static const _items = <_NavigationItem>[
    _NavigationItem('Vault', Icons.grid_view_rounded),
    _NavigationItem('Generator', Icons.auto_awesome_rounded),
    _NavigationItem('Codes', Icons.shield_moon_outlined),
    _NavigationItem('Monitor', Icons.health_and_safety_outlined),
    _NavigationItem('Settings', Icons.tune_rounded),
  ];

  @override
  Widget build(BuildContext context) {
    final content = IndexedStack(index: selectedIndex, children: pages);
    if (profile.platform == AppPlatform.ios && profile.isMobile) {
      return Scaffold(
        body: SafeArea(child: content),
        floatingActionButton: floatingActionButton,
        bottomNavigationBar: CupertinoTabBar(
          currentIndex: selectedIndex,
          onTap: onDestinationSelected,
          activeColor: const Color(0xFFB7F36B),
          backgroundColor: Theme.of(context).colorScheme.surface,
          items: _items
              .map(
                (item) => BottomNavigationBarItem(
                  icon: Icon(item.icon),
                  label: item.label,
                ),
              )
              .toList(),
        ),
      );
    }
    if (profile.isDesktop || profile.formFactor != AppFormFactor.compact) {
      return _desktop(context, content);
    }
    return Scaffold(
      body: SafeArea(child: content),
      floatingActionButton: floatingActionButton,
      bottomNavigationBar: NavigationBar(
        backgroundColor: Colors.transparent,
        selectedIndex: selectedIndex,
        onDestinationSelected: onDestinationSelected,
        destinations: _items
            .map(
              (item) => NavigationDestination(
                icon: Icon(item.icon),
                label: item.label,
              ),
            )
            .toList(),
      ),
    );
  }

  Widget _desktop(BuildContext context, Widget content) {
    final isMac = profile.platform == AppPlatform.macos;
    final isWindows = profile.platform == AppPlatform.windows;
    if (isWindows) {
      return fluent.FluentTheme(
        data: fluent.FluentThemeData(
          brightness: Brightness.dark,
          accentColor: fluent.AccentColor.swatch({
            'darkest': const Color(0xFF5D7F32),
            'darker': const Color(0xFF789F43),
            'dark': const Color(0xFF91BC52),
            'normal': const Color(0xFFB7F36B),
            'light': const Color(0xFFC8F78C),
            'lighter': const Color(0xFFD9FAB0),
            'lightest': const Color(0xFFEBFDD8),
          }),
        ),
        child: fluent.NavigationView(
          titleBar: const fluent.TitleBar(
            title: Text('2Password'),
          ),
          pane: fluent.NavigationPane(
            selected: selectedIndex,
            onChanged: onDestinationSelected,
            displayMode: fluent.PaneDisplayMode.expanded,
            header: const Padding(
              padding: EdgeInsets.fromLTRB(18, 18, 12, 18),
              child: Row(
                children: [
                  Icon(Icons.key_rounded, color: Color(0xFFB7F36B), size: 22),
                  SizedBox(width: 10),
                  Text(
                    '2Password',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
            items: [
              for (final item in _items)
                fluent.PaneItem(
                  icon: Icon(item.icon),
                  title: Text(item.label),
                  body: const SizedBox.shrink(),
                ),
            ],
          ),
          paneBodyBuilder: (item, body) => ColoredBox(
            color: const Color(0xFF10120F),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1440),
                child: content,
              ),
            ),
          ),
        ),
      );
    }
    final width = profile.width >= 1200 ? 248.0 : 204.0;
    final surface = Theme.of(context).colorScheme.surface;
    final divider = Theme.of(context).dividerColor.withValues(alpha: .35);

    return Scaffold(
      body: SafeArea(
        child: Row(
          children: [
            SizedBox(
              width: width,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: isMac
                      ? surface
                      : Theme.of(context).scaffoldBackgroundColor,
                  border: Border(right: BorderSide(color: divider)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: EdgeInsets.fromLTRB(isMac ? 18 : 22, 22, 18, 26),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.key_rounded,
                            color: Color(0xFFB7F36B),
                            size: 25,
                          ),
                          const SizedBox(width: 11),
                          const Text(
                            '2Password',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (isMac)
                      const Padding(
                        padding: EdgeInsets.fromLTRB(18, 0, 18, 12),
                        child: Text(
                          'VAULT',
                          style: TextStyle(
                            fontSize: 10,
                            letterSpacing: 1.2,
                            color: Colors.white54,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    for (var index = 0; index < _items.length; index++)
                      _sidebarItem(context, index, isWindows, isMac),
                    const Spacer(),
                    Padding(
                      padding: const EdgeInsets.all(18),
                      child: Text(
                        isWindows
                            ? 'Private by design'
                            : isMac
                            ? 'Stored on this Mac'
                            : 'Local vault · Encrypted',
                        style: const TextStyle(
                          fontSize: 11,
                          color: Colors.white38,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: Column(
                children: [
                  Container(
                    height: isMac ? 54 : 58,
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    decoration: BoxDecoration(
                      border: Border(bottom: BorderSide(color: divider)),
                    ),
                    child: Row(
                      children: [
                        Text(
                          _items[selectedIndex].label,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const Spacer(),
                        if (isWindows)
                          const Text(
                            '2Password',
                            style: TextStyle(
                              color: Colors.white38,
                              fontSize: 12,
                            ),
                          ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1440),
                        child: content,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: floatingActionButton,
    );
  }

  Widget _sidebarItem(
    BuildContext context,
    int index,
    bool isWindows,
    bool isMac,
  ) {
    final item = _items[index];
    final selected = selectedIndex == index;
    final accent = const Color(0xFFB7F36B);
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: isMac ? 10 : 12, vertical: 3),
      child: Material(
        color: selected
            ? (isWindows
                  ? accent.withValues(alpha: .13)
                  : Colors.white.withValues(alpha: .07))
            : Colors.transparent,
        borderRadius: BorderRadius.circular(isMac ? 8 : 10),
        child: InkWell(
          borderRadius: BorderRadius.circular(isMac ? 8 : 10),
          onTap: () => onDestinationSelected(index),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: isMac ? 10 : 12,
              vertical: 11,
            ),
            child: Row(
              children: [
                Icon(
                  item.icon,
                  size: 19,
                  color: selected ? accent : Colors.white60,
                ),
                const SizedBox(width: 12),
                Text(
                  item.label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected ? Colors.white : Colors.white70,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NavigationItem {
  const _NavigationItem(this.label, this.icon);
  final String label;
  final IconData icon;
}
