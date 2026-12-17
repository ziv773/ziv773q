import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/app_state.dart';
import '../theme.dart';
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

  static const _pageTitles = [
    '设备连接',
    '电表抄读',
    '资产号写入',
    '验收与台账',
    '调试台',
    '日志与报文',
  ];
  static const _pageIcons = [
    Icons.bluetooth_rounded,
    Icons.bolt_rounded,
    Icons.description_rounded,
    Icons.verified_rounded,
    Icons.terminal_rounded,
    Icons.article_rounded,
  ];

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
      body: Column(
        children: [
          _buildBrandBar(context),
          Expanded(
            child: IndexedStack(index: _currentIndex, children: _pages),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (i) => setState(() => _currentIndex = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.bluetooth_rounded),
            selectedIcon: Icon(Icons.bluetooth_connected_rounded),
            label: '连接',
          ),
          NavigationDestination(
            icon: Icon(Icons.bolt_outlined),
            selectedIcon: Icon(Icons.bolt),
            label: '抄表',
          ),
          NavigationDestination(
            icon: Icon(Icons.description_outlined),
            selectedIcon: Icon(Icons.description),
            label: '改表',
          ),
          NavigationDestination(
            icon: Icon(Icons.verified_outlined),
            selectedIcon: Icon(Icons.verified),
            label: '验收',
          ),
          NavigationDestination(
            icon: Icon(Icons.terminal_outlined),
            selectedIcon: Icon(Icons.terminal),
            label: '调试台',
          ),
          NavigationDestination(
            icon: Icon(Icons.article_outlined),
            selectedIcon: Icon(Icons.article),
            label: '日志',
          ),
        ],
      ),
    );
  }

  Widget _buildBrandBar(BuildContext context) {
    final app = context.watch<AppState>();
    final connected = app.isConnected;
    return Container(
      decoration: const BoxDecoration(gradient: AppTheme.brandGradient),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.18),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.white.withOpacity(0.25)),
                ),
                child: Icon(_pageIcons[_currentIndex], color: Colors.white, size: 20),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_pageTitles[_currentIndex],
                        style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                            letterSpacing: 0.3)),
                    const SizedBox(height: 2),
                    const Text('电测助手 Pro · BLE/RS485 智能电表作业平台',
                        style: TextStyle(fontSize: 10.5, color: Colors.white70)),
                  ],
                ),
              ),
              // 连接状态徽章
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(connected ? 0.20 : 0.12),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Colors.white.withOpacity(0.3)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: connected ? const Color(0xFF5EF2A0) : Colors.white54,
                        boxShadow: connected
                            ? [const BoxShadow(color: Color(0xFF5EF2A0), blurRadius: 6)]
                            : null,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(connected ? '已连接' : '未连接',
                        style: const TextStyle(
                            fontSize: 11, fontWeight: FontWeight.w600, color: Colors.white)),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              IconButton(
                tooltip: widget.isDark ? '切换浅色' : '切换深色',
                onPressed: widget.onToggleTheme,
                icon: Icon(widget.isDark ? Icons.light_mode : Icons.dark_mode,
                    color: Colors.white, size: 20),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
