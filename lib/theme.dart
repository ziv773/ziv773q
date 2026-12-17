import 'package:flutter/material.dart';

/// 专业工具风格的设计系统：统一配色、间距、卡片与状态组件。
///
/// 全部页面的视觉基调都来自这里——只需调整本文件即可整体换肤。
class AppTheme {
  // —— 品牌主色（保留旧常量名，兼容所有页面引用）——
  static const Color primary = Color(0xFF1558D6);
  static const Color primaryDark = Color(0xFF5C93F5);
  static const Color success = Color(0xFF12A150);
  static const Color warning = Color(0xFFF08C00);
  static const Color danger = Color(0xFFE5484D);
  static const Color info = Color(0xFF2F6FED);
  static const Color surfaceTint = Color(0xFFF4F7FC);

  // —— 扩展色板 ——
  static const Color accent = Color(0xFF00A7A7); // 青绿点缀，呼应电力/能源
  static const Color inkLight = Color(0xFF0E1B2E); // 浅色主题标题用深色墨蓝
  static const Color inkDark = Color(0xFFF2F6FF); // 深色主题标题用亮白

  // —— 品牌渐变 ——
  static const LinearGradient brandGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF0B3E9E), Color(0xFF1558D6), Color(0xFF3E82F7)],
  );
  static const LinearGradient successGradient = LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: [Color(0xFF0E8F4A), Color(0xFF28C173)],
  );
  static const LinearGradient dangerGradient = LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: [Color(0xFFC62F36), Color(0xFFF07175)],
  );

  static ThemeData light() => ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: primary,
          brightness: Brightness.light,
          primary: primary,
          secondary: accent,
          surface: Color(0xFFFFFFFF),
          error: danger,
        ),
        scaffoldBackgroundColor: const Color(0xFFF3F6FB),
        appBarTheme: const AppBarTheme(
          centerTitle: true,
          elevation: 0,
          scrolledUnderElevation: 2,
          surfaceTintColor: Colors.transparent,
          backgroundColor: Colors.transparent,
          titleTextStyle: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: inkLight,
            letterSpacing: 0.2,
          ),
          iconTheme: IconThemeData(color: inkLight, size: 22),
        ),
        cardTheme: CardThemeData(
          elevation: 0,
          color: Colors.white,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: Color(0x140E1B2E), width: 1),
          ),
          margin: const EdgeInsets.symmetric(vertical: 6),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(48),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
            padding: const EdgeInsets.symmetric(horizontal: 18),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(46),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            side: const BorderSide(color: Color(0x331558D6), width: 1.2),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: const Color(0xFFF4F7FC),
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Color(0x1A0E1B2E)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Color(0x1A0E1B2E)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: primary, width: 1.8),
          ),
          labelStyle: const TextStyle(color: Color(0xFF64708A), fontSize: 13),
          hintStyle: const TextStyle(color: Color(0xFF9AA5BA), fontSize: 12.5),
        ),
        navigationBarTheme: NavigationBarThemeData(
          height: 68,
          labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          elevation: 2,
          indicatorShape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          indicatorColor: const Color(0x141558D6),
          labelTextStyle: WidgetStateProperty.resolveWith((states) => TextStyle(
                fontSize: 11,
                fontWeight: states.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500,
              )),
        ),
        dividerTheme: const DividerThemeData(color: Color(0x140E1B2E), thickness: 1),
        dialogTheme: DialogThemeData(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          backgroundColor: Colors.white,
          titleTextStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: inkLight),
        ),
        chipTheme: ChipThemeData(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          labelStyle: const TextStyle(fontSize: 12),
        ),
        fontFamily: 'Roboto',
      );

  static ThemeData dark() => ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: primaryDark,
          brightness: Brightness.dark,
          primary: primaryDark,
          secondary: accent,
          surface: Color(0xFF151D2B),
          error: danger,
        ),
        scaffoldBackgroundColor: const Color(0xFF0C131F),
        appBarTheme: const AppBarTheme(
          centerTitle: true,
          elevation: 0,
          scrolledUnderElevation: 2,
          surfaceTintColor: Colors.transparent,
          backgroundColor: Colors.transparent,
          titleTextStyle: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: inkDark,
            letterSpacing: 0.2,
          ),
          iconTheme: const IconThemeData(color: inkDark, size: 22),
        ),
        cardTheme: CardThemeData(
          elevation: 0,
          color: const Color(0xFF151D2B),
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: const BorderSide(color: Color(0x1FFFFFFF), width: 1),
          ),
          margin: const EdgeInsets.symmetric(vertical: 6),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(48),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
            padding: const EdgeInsets.symmetric(horizontal: 18),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(46),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            side: const BorderSide(color: Color(0x335C93F5), width: 1.2),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: const Color(0xFF1B2536),
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Color(0x2AFFFFFF)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Color(0x2AFFFFFF)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: primaryDark, width: 1.8),
          ),
          labelStyle: const TextStyle(color: Color(0xFF9AA8C2), fontSize: 13),
          hintStyle: const TextStyle(color: Color(0xFF6B7994), fontSize: 12.5),
        ),
        navigationBarTheme: NavigationBarThemeData(
          height: 68,
          labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
          backgroundColor: const Color(0xFF121A28),
          surfaceTintColor: Colors.transparent,
          elevation: 2,
          indicatorShape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          indicatorColor: const Color(0x285C93F5),
          labelTextStyle: WidgetStateProperty.resolveWith((states) => TextStyle(
                fontSize: 11,
                fontWeight: states.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500,
              )),
        ),
        dividerTheme: const DividerThemeData(color: Color(0x1FFFFFFF), thickness: 1),
        dialogTheme: DialogThemeData(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          backgroundColor: const Color(0xFF151D2B),
          titleTextStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: inkDark),
        ),
        chipTheme: ChipThemeData(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          labelStyle: const TextStyle(fontSize: 12),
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
      padding: const EdgeInsets.only(bottom: 10, top: 6),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: cs.primary.withOpacity(0.10),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(icon, size: 17, color: cs.primary),
          ),
          const SizedBox(width: 10),
          Text(text,
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: cs.onSurface)),
          const Spacer(),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

/// 信息小格子（用于状态/摘要），可选图标
class StatTile extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;
  final IconData? icon;
  const StatTile({
    super.key,
    required this.label,
    required this.value,
    this.valueColor,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest.withOpacity(0.4),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: cs.outlineVariant.withOpacity(0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            if (icon != null) ...[
              Icon(icon, size: 13, color: cs.primary),
              const SizedBox(width: 5),
            ],
            Expanded(
              child: Text(label,
                  style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
                  overflow: TextOverflow.ellipsis),
            ),
          ]),
          const SizedBox(height: 5),
          Text(value,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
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
        icon = Icons.info_rounded;
        color = AppTheme.info;
        break;
      case BannerKind.ok:
        icon = Icons.check_circle_rounded;
        color = AppTheme.success;
        break;
      case BannerKind.warn:
        icon = Icons.warning_amber_rounded;
        color = AppTheme.warning;
        break;
      case BannerKind.error:
        icon = Icons.error_rounded;
        color = AppTheme.danger;
        break;
    }
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: color.withOpacity(0.28)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(5),
            decoration: BoxDecoration(
              color: color.withOpacity(0.14),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, size: 17, color: color),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(text, style: TextStyle(fontSize: 12.5, color: color, height: 1.45)),
                if (actionLabel != null && onAction != null) const SizedBox(height: 7),
                if (actionLabel != null && onAction != null)
                  InkWell(
                    onTap: onAction,
                    child: Text(actionLabel!,
                        style: TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w700, color: color)),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 状态圆点（带柔和光晕）
class StatusDot extends StatelessWidget {
  final bool active;
  final Color? activeColor;
  final double size;
  const StatusDot({
    super.key,
    required this.active,
    this.activeColor,
    this.size = 9,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final color = active ? (activeColor ?? AppTheme.success) : cs.outline;
    return Container(
      width: size + (active ? 6 : 0),
      height: size + (active ? 6 : 0),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color.withOpacity(active ? 0.18 : 0.0),
      ),
      child: Center(
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: color,
            boxShadow: active
                ? [BoxShadow(color: color.withOpacity(0.5), blurRadius: 6, spreadRadius: 1)]
                : null,
          ),
        ),
      ),
    );
  }
}

/// 品牌化 Hero 状态卡：渐变背景 + 装饰光斑，用于第一屏强调连接状态。
class HeroStatusCard extends StatelessWidget {
  final bool connected;
  final String title;
  final String subtitle;
  final List<Widget> metrics;
  final Widget? trailing;
  const HeroStatusCard({
    super.key,
    required this.connected,
    required this.title,
    required this.subtitle,
    this.metrics = const [],
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: connected ? AppTheme.brandGradient : AppTheme.dangerGradient,
        boxShadow: [
          BoxShadow(
            color: (connected ? AppTheme.primary : AppTheme.danger).withOpacity(0.28),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Stack(
        children: [
          // 装饰光斑
          Positioned(
            right: -30,
            top: -40,
            child: Container(
              width: 130,
              height: 130,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withOpacity(0.09),
              ),
            ),
          ),
          Positioned(
            right: 40,
            bottom: -50,
            child: Container(
              width: 90,
              height: 90,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withOpacity(0.06),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.18),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      connected ? Icons.bluetooth_connected : Icons.bluetooth_disabled,
                      color: Colors.white,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title,
                            style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                color: Colors.white),
                            overflow: TextOverflow.ellipsis),
                        const SizedBox(height: 3),
                        Text(subtitle,
                            style: TextStyle(
                                fontSize: 12, color: Colors.white.withOpacity(0.85)),
                            overflow: TextOverflow.ellipsis),
                      ],
                    ),
                  ),
                  if (trailing != null) trailing!,
                ]),
                if (metrics.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Row(children: [
                    ..._spaced(metrics),
                  ]),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _spaced(List<Widget> items) {
    final out = <Widget>[];
    for (var i = 0; i < items.length; i++) {
      if (i > 0) out.add(const SizedBox(width: 10));
      out.add(Expanded(child: items[i]));
    }
    return out;
  }
}

/// Hero 卡内的浅色指标块（白底半透明，适配渐变背景）
class HeroMetric extends StatelessWidget {
  final String label;
  final String value;
  const HeroMetric({super.key, required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.16),
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: Colors.white.withOpacity(0.22)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: TextStyle(fontSize: 10.5, color: Colors.white.withOpacity(0.82))),
          const SizedBox(height: 4),
          Text(value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  fontSize: 13.5, fontWeight: FontWeight.w700, color: Colors.white)),
        ],
      ),
    );
  }
}
