import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/meter.dart';
import '../providers/app_state.dart';
import '../theme.dart';
import 'meter_config_screen.dart';

class ReadingScreen extends StatefulWidget {
  final ValueChanged<int> onGoTab;
  const ReadingScreen({super.key, required this.onGoTab});

  @override
  State<ReadingScreen> createState() => _ReadingScreenState();
}

class _ReadingScreenState extends State<ReadingScreen> {
  MeterConfig? _selected;
  String? _searchAddress;
  bool _searchDone = false;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final cs = Theme.of(context).colorScheme;
    if (_selected != null && !app.meters.any((m) => m.id == _selected!.id)) {
      _selected = null;
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 90),
      children: [
        // —— 链路状态（紧凑）——
        Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(children: [
              StatusDot(active: app.isConnected),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(app.isConnected ? '链路就绪' : '未连接',
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: cs.onSurface)),
                  const SizedBox(height: 2),
                  Text(
                    app.statusMessage.isEmpty
                        ? (app.isConnected
                            ? '${app.ble.adapterName} · ${app.config.serialSummary}'
                            : '请先到「连接」页连接适配器')
                        : app.statusMessage,
                    style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ]),
              ),
              if (!app.isConnected)
                TextButton(
                  onPressed: () => widget.onGoTab(0),
                  child: const Text('去连接'),
                ),
            ]),
          ),
        ),
        const SizedBox(height: 12),

        // —— 一键搜表（主操作，无需表号）——
        _buildQuickSearch(app, cs),
        const SizedBox(height: 18),

        // —— 手动抄读（已知表号，折叠）——
        SectionTitle(Icons.tune, '手动抄读（已知表号）',
            trailing: TextButton.icon(
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const MeterConfigScreen(),
              )),
              icon: const Icon(Icons.manage_accounts_outlined, size: 15),
              label: const Text('管理电表', style: TextStyle(fontSize: 12)),
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            )),
        Card(child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(children: [
            if (app.meters.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: Column(children: [
                  Icon(Icons.add_box_outlined, size: 32, color: cs.onSurfaceVariant),
                  const SizedBox(height: 8),
                  const Text('尚无电表，可点「管理电表」添加',
                      style: TextStyle(fontSize: 12.5)),
                ]),
              )
            else
              Column(children: app.meters.map((m) {
                final selected = _selected?.id == m.id;
                return RadioListTile<MeterConfig>(
                  value: m,
                  groupValue: _selected,
                  onChanged: (v) => setState(() => _selected = v),
                  title: Text(m.name,
                      style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
                  subtitle: Text('${m.protocol.label} · ${m.baudRate}bps · 表号 ${m.address}',
                      style: const TextStyle(fontSize: 10.5)),
                  secondary: Icon(selected ? Icons.check_circle : Icons.radio_button_unchecked,
                      color: selected ? cs.primary : cs.onSurfaceVariant),
                );
              }).toList()),
            const SizedBox(height: 6),
            FilledButton.tonal(
              onPressed: (_selected != null && app.isConnected && !app.isReading)
                  ? () async {
                      try {
                        await app.readMeter(_selected!);
                      } catch (e) {
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
                        }
                      }
                    }
                  : null,
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(40)),
              child: Text(app.isReading ? '正在抄读…' : '读取所选电表'),
            ),
          ]),
        )),
        const SizedBox(height: 18),

        SectionTitle(Icons.history, '最近记录',
            trailing: Text('${app.records.length} 条',
                style: const TextStyle(fontSize: 12, color: Colors.grey))),
        if (app.records.isEmpty)
          const Card(child: Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Center(child: Text('暂无抄表记录', style: TextStyle(fontSize: 12.5))),
          ))
        else
          Card(child: Column(children: app.records.take(10).map((r) => ListTile(
            leading: Icon(r.success ? Icons.check_circle : Icons.error,
                color: r.success ? AppTheme.success : AppTheme.danger),
            title: Text(r.meterName,
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
            subtitle: Text(
              r.success
                  ? r.items.map((i) => '${i.name} ${i.value}${i.unit}').join(' · ')
                  : (r.error ?? ''),
              style: const TextStyle(fontSize: 11), maxLines: 2,
            ),
            trailing: Text(
              '${r.timestamp.hour.toString().padLeft(2, '0')}:${r.timestamp.minute.toString().padLeft(2, '0')}',
              style: const TextStyle(fontSize: 11),
            ),
          )).toList())),
      ],
    );
  }

  /// 一键搜表主卡
  Widget _buildQuickSearch(AppState app, ColorScheme cs) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: AppTheme.brandGradient,
        boxShadow: [
          BoxShadow(
            color: AppTheme.primary.withOpacity(0.28),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            right: -30, top: -40,
            child: Container(width: 140, height: 140,
                decoration: BoxDecoration(shape: BoxShape.circle,
                    color: Colors.white.withOpacity(0.09))),
          ),
          Positioned(
            left: -20, bottom: -40,
            child: Container(width: 100, height: 100,
                decoration: BoxDecoration(shape: BoxShape.circle,
                    color: Colors.white.withOpacity(0.06))),
          ),
          Padding(
            padding: const EdgeInsets.all(18),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Container(
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.18),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.radar, color: Colors.white, size: 24),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('一键搜表抄读',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Colors.white)),
                    SizedBox(height: 3),
                    Text('无需添加电表 · 无需知道表号 · 自动发现',
                        style: TextStyle(fontSize: 11.5, color: Colors.white70)),
                  ]),
                ),
              ]),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                height: 46,
                child: ElevatedButton.icon(
                  onPressed: (!app.isConnected || app.isReading)
                      ? null
                      : () => _doSearch(app),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: AppTheme.primary,
                    disabledBackgroundColor: Colors.white.withOpacity(0.35),
                    disabledForegroundColor: Colors.white.withOpacity(0.7),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    elevation: 0,
                  ),
                  icon: app.isReading
                      ? const SizedBox(width: 17, height: 17,
                          child: CircularProgressIndicator(strokeWidth: 2.2, color: AppTheme.primary))
                      : const Icon(Icons.bolt, size: 20),
                  label: Text(
                    !app.isConnected
                        ? '请先连接适配器'
                        : (app.isReading
                            ? (app.statusMessage.startsWith('正在广播') ? '正在搜索电表…' : '发现电表，正在抄读…')
                            : '开始搜表并抄读'),
                    style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
              if (_searchDone && _searchAddress != null) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.16),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.white.withOpacity(0.25)),
                  ),
                  child: Row(children: [
                    const Icon(Icons.electric_meter, color: Colors.white, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text('发现表号 $_searchAddress · 已保存到电表列表',
                          style: const TextStyle(fontSize: 12, color: Colors.white)),
                    ),
                  ]),
                ),
              ],
              const SizedBox(height: 10),
              Text('适用范围：DL/T698.45 国网新表，需接单只电表；搜表使用当前串口参数。',
                  style: TextStyle(fontSize: 10.5, color: Colors.white.withOpacity(0.78))),
            ]),
          ),
        ],
      ),
    );
  }

  Future<void> _doSearch(AppState app) async {
    setState(() {
      _searchDone = false;
      _searchAddress = null;
    });
    try {
      final result = await app.searchAndRead();
      if (!mounted) return;
      setState(() {
        _searchAddress = result.address;
        _searchDone = true;
      });
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(result.record.success
            ? '抄表成功 · 表号 ${result.address}'
            : (result.record.error ?? '搜到表号 ${result.address}，但抄读未成功')),
        backgroundColor: result.record.success ? AppTheme.success : AppTheme.danger,
      ));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$e'), backgroundColor: AppTheme.danger),
      );
    }
  }
}
