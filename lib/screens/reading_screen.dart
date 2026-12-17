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
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  StatusDot(active: app.isConnected),
                  const SizedBox(width: 10),
                  Text(app.isConnected ? '链路就绪' : '未连接',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: cs.onSurface)),
                ]),
                const SizedBox(height: 8),
                Text(app.statusMessage.isEmpty
                    ? (app.isConnected ? '${app.ble.adapterName} · ${app.config.serialSummary}' : '请先到「连接」页连接适配器')
                    : app.statusMessage,
                    style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant)),
                if (!app.isConnected)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: FilledButton.tonal(
                      onPressed: () => widget.onGoTab(0),
                      style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(38)),
                      child: const Text('去连接'),
                    ),
                  ),
              ]),
            ),
          ),
          const SizedBox(height: 8),
          SectionTitle(Icons.electric_meter, '选择电表',
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                Text('${app.meters.length} 个', style: const TextStyle(fontSize: 12)),
                const SizedBox(width: 4),
                IconButton(
                  tooltip: '管理电表',
                  icon: const Icon(Icons.manage_accounts_outlined, size: 20),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => const MeterConfigScreen(),
                  )),
                ),
              ])),
          if (app.meters.isEmpty)
            Card(child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 32),
              child: Center(child: Column(children: [
                Icon(Icons.add_box_outlined, size: 40, color: cs.onSurfaceVariant),
                const SizedBox(height: 10),
                const Text('还没有电表，点右上角管理添加', style: TextStyle(fontSize: 12.5)),
              ])),
            ))
          else
            Card(child: Column(children: app.meters.map((m) {
              final selected = _selected?.id == m.id;
              return RadioListTile<MeterConfig>(
                value: m,
                groupValue: _selected,
                onChanged: (v) => setState(() => _selected = v),
                title: Text(m.name, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                subtitle: Text('${m.protocol.label} · ${m.baudRate}bps · 表号 ${m.address}',
                    style: const TextStyle(fontSize: 11)),
                secondary: Icon(selected ? Icons.electric_meter : Icons.electric_meter_outlined,
                    color: selected ? cs.primary : cs.onSurfaceVariant),
              );
            }).toList())),
          const SizedBox(height: 12),
          FilledButton(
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
            child: Text(app.isReading ? '正在抄读…' : '读取当前电表'),
          ),
          if (app.isReading) const LinearProgressIndicator(),
          const SizedBox(height: 8),
          SectionTitle(Icons.history, '最近记录'),
          if (app.records.isEmpty)
            const Card(child: Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(child: Text('暂无抄表记录', style: TextStyle(fontSize: 12.5))),
            ))
          else
            Card(child: Column(children: app.records.take(10).map((r) => ListTile(
              leading: Icon(r.success ? Icons.check_circle : Icons.error,
                  color: r.success ? AppTheme.success : AppTheme.danger),
              title: Text(r.meterName, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
              subtitle: Text(
                r.success
                    ? r.items.map((i) => '${i.name} ${i.value}${i.unit}').join(' · ')
                    : (r.error ?? ''),
                style: const TextStyle(fontSize: 11), maxLines: 2,
              ),
              trailing: Text('${r.timestamp.hour.toString().padLeft(2, '0')}:${r.timestamp.minute.toString().padLeft(2, '0')}',
                  style: const TextStyle(fontSize: 11)),
            )).toList())),
        ],
    );
  }
}
