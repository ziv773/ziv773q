import 'package:flutter/material.dart';

/// 专业工具风格的设计系统：统一配色、间距、卡片与状态组件。
class AppTheme {
  static const Color primary = Color(0xFF1E5FD8);
  static const Color primaryDark = Color(0xFF4E86F0);
  static const Color success = Color(0xFF16A34A);
  static const Color warning = Color(0xFFF59E0B);
  static const Color danger = Color(0xFFDC2626);
  static const Color info = Color(0xFF2563EB);
  static const Color surfaceTint = Color(0xFFF5F7FB);

  static ThemeData light() => ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: primary,
          brightness: Brightness.light,
        ),
        scaffoldBackgroundColor: const Color(0xFFF2F4F9),
        appBarTheme: const AppBarTheme(
          centerTitle: true,
          elevation: 0,
          scrolledUnderElevation: 1,
        ),
        cardTheme: CardThemeData(
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          margin: const EdgeInsets.symmetric(vertical: 6),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(46),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
        navigationBarTheme: NavigationBarThemeData(
          height: 64,
          labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        ),
        fontFamily: 'Roboto',
      );

  static ThemeData dark() => ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: primaryDark,
          brightness: Brightness.dark,
        ),
        scaffoldBackgroundColor: const Color(0xFF0E1116),
        appBarTheme: const AppBarTheme(centerTitle: true, elevation: 0),
        cardTheme: CardThemeData(
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          margin: const EdgeInsets.symmetric(vertical: 6),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(46),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
        navigationBarTheme: NavigationBarThemeData(
          height: 64,
          labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        ),
        fontFamily: 'Roboto',
      );
}

/// 分组卡片标题（带图标）
class SectionTitle extends StatelessWidget {
  final IconData icon;
  final String text;
  final Widget? trailing;
  const SectionTitle(this.icon, this.text, {super.key, this.trailing});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10, top: 2),
      child: Row(
        children: [
          Icon(icon, size: 18, color: cs.primary),
          const SizedBox(width: 8),
          Text(text, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: cs.onSurface)),
          const Spacer(),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

/// 信息小格子（用于状态/摘要）
class StatTile extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;
  const StatTile({super.key, required this.label, required this.value, this.valueColor});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest.withOpacity(0.45),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant)),
          const SizedBox(height: 4),
          Text(value, maxLines: 2, overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700,
                  color: valueColor ?? cs.onSurface)),
        ],
      ),
    );
  }
}

/// 提示条：info / ok / warn / error
enum BannerKind { info, ok, warn, error }

class InfoBanner extends StatelessWidget {
  final BannerKind kind;
  final String text;
  final String? actionLabel;
  final VoidCallback? onAction;
  const InfoBanner(this.kind, this.text, {super.key, this.actionLabel, this.onAction});

  @override
  Widget build(BuildContext context) {
    IconData icon;
    Color color;
    switch (kind) {
      case BannerKind.info:
        icon = Icons.info_rounded; color = AppTheme.info; break;
      case BannerKind.ok:
        icon = Icons.check_circle_rounded; color = AppTheme.success; break;
      case BannerKind.warn:
        icon = Icons.warning_amber_rounded; color = AppTheme.warning; break;
      case BannerKind.error:
        icon = Icons.error_rounded; color = AppTheme.danger; break;
    }
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withOpacity(0.10),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.25)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(text, style: TextStyle(fontSize: 12.5, color: color, height: 1.45)),
                if (actionLabel != null && onAction != null)
                  const SizedBox(height: 6),
                if (actionLabel != null && onAction != null)
                  InkWell(
                    onTap: onAction,
                    child: Text(actionLabel!,
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: color)),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 状态圆点
class StatusDot extends StatelessWidget {
  final bool active;
  final Color? activeColor;
  final double size;
  const StatusDot({super.key, required this.active, this.activeColor, this.size = 9});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: active ? (activeColor ?? AppTheme.success) : cs.outline,
      ),
    );
  }
}
