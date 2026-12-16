import 'package:flutter/material.dart';

import 'connect_screen.dart';
import 'reading_screen.dart';
import 'write_screen.dart';
import 'verify_screen.dart';
import 'debug_screen.dart';
import 'log_screen.dart';

class HomeScreen extends StatefulWidget {
  final bool isDark;
  final VoidCallback onToggleTheme;
  const HomeScreen({super.key, required this.isDark, required this.onToggleTheme});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _currentIndex = 0;

  late final List<Widget> _pages;

  @override
  void initState() {
    super.initState();
    _pages = [
      ConnectScreen(onGoTab: (i) => setState(() => _currentIndex = i)),
      ReadingScreen(onGoTab: (i) => setState(() => _currentIndex = i)),
      WriteScreen(onGoTab: (i) => setState(() => _currentIndex = i)),
      VerifyScreen(onGoTab: (i) => setState(() => _currentIndex = i)),
      const DebugScreen(),
      const LogScreen(),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(index: _currentIndex, children: _pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (i) => setState(() => _currentIndex = i),
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.bluetooth_rounded),
            selectedIcon: const Icon(Icons.bluetooth_connected_rounded),
            label: '连接',
          ),
          NavigationDestination(
            icon: const Icon(Icons.bolt_outlined),
            selectedIcon: const Icon(Icons.bolt),
            label: '抄表',
          ),
          NavigationDestination(
            icon: const Icon(Icons.description_outlined),
            selectedIcon: const Icon(Icons.description),
            label: '改表',
          ),
          NavigationDestination(
            icon: const Icon(Icons.verified_outlined),
            selectedIcon: const Icon(Icons.verified),
            label: '验收',
          ),
          NavigationDestination(
            icon: const Icon(Icons.terminal_outlined),
            selectedIcon: const Icon(Icons.terminal),
            label: '调试台',
          ),
          NavigationDestination(
            icon: const Icon(Icons.article_outlined),
            selectedIcon: const Icon(Icons.article),
            label: '日志',
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.small(
        heroTag: 'theme',
        tooltip: widget.isDark ? '切换浅色' : '切换深色',
        onPressed: widget.onToggleTheme,
        child: Icon(widget.isDark ? Icons.light_mode : Icons.dark_mode),
      ),
    );
  }
}
