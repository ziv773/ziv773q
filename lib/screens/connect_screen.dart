import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:provider/provider.dart';

import '../models/workflow.dart';
import '../providers/app_state.dart';
import '../theme.dart';

class ConnectScreen extends StatefulWidget {
  final ValueChanged<int> onGoTab;
  const ConnectScreen({super.key, required this.onGoTab});

  @override
  State<ConnectScreen> createState() => _ConnectScreenState();
}

class _ConnectScreenState extends State<ConnectScreen> {
  final List<ScanResult> _devices = [];
  bool _scanning = false;
  final _atCtrl = TextEditingController(text: 'AT+BAUD?');
  String _atResult = '';

  @override
  void initState() {
    super.initState();
    final app = context.read<AppState>();
    app.ble.scan().listen((results) {
      if (!mounted) return;
      setState(() {
        _devices
          ..clear()
          ..addAll(results);
      });
    });
  }

  Future<void> _startScan() async {
    setState(() => _scanning = true);
    await context.read<AppState>().ble.scan().first;
    if (mounted) setState(() => _scanning = false);
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final cs = Theme.of(context).colorScheme;
    final connected = app.isConnected;

    return Scaffold(
      appBar: AppBar(
        title: const Text('设备连接'),
        actions: [
          IconButton(
            tooltip: '断开',
            onPressed: connected ? () => app.disconnect() : null,
            icon: const Icon(Icons.link_off),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 90),
        children: [
          // 连接状态 Hero 卡
          HeroStatusCard(
            connected: connected,
            title: connected
                ? (app.connectedDeviceName.isEmpty ? '已连接适配器' : app.connectedDeviceName)
                : '设备未连接',
            subtitle: app.statusMessage.isEmpty
                ? (connected
                    ? '${app.ble.adapterName} · ${app.config.serialSummary}'
                    : '扫描并选择一个 BLE 转 RS485 适配器')
                : app.statusMessage,
            metrics: connected
                ? [
                    HeroMetric(label: '串口参数', value: app.config.serialSummary),
                    HeroMetric(label: '适配器', value: app.ble.adapterName),
                  ]
                : const [],
          ),
          const SizedBox(height: 8),
          // 扫描
          SectionTitle(Icons.radar, '附近设备',
              trailing: FilledButton.tonal(
                onPressed: _scanning ? null : _startScan,
                style: FilledButton.styleFrom(minimumSize: const Size(96, 34)),
                child: Text(_scanning ? '扫描中…' : '扫描'),
              )),
          if (_devices.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(child: Text('还没有发现设备，点「扫描」开始', style: TextStyle(fontSize: 12.5))),
            )
          else
            Card(
              child: Column(
                children: _devices.map((r) {
                  final name = r.device.platformName.isEmpty ? '未命名设备' : r.device.platformName;
                  final isThis = app.ble.connectedDevice == r.device;
                  return ListTile(
                    leading: Icon(isThis ? Icons.bluetooth_connected : Icons.bluetooth,
                        color: isThis ? AppTheme.success : cs.primary),
                    title: Text(name, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                    subtitle: Text('${r.device.remoteId} · ${r.rssi} dBm', style: const TextStyle(fontSize: 11)),
                    trailing: isThis
                        ? const Icon(Icons.check_circle, color: AppTheme.success)
                        : TextButton(onPressed: () => app.connectTo(r.device), child: const Text('连接')),
                  );
                }).toList(),
              ),
            ),
          const SizedBox(height: 8),
          // 串口参数
          SectionTitle(Icons.tune, '串口参数（数熵 4 字节头）'),
          Card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
              child: Column(children: [
                // 国网预设：两种规约位格式都是 8E1，仅默认波特率不同
                Row(children: [
                  Icon(Icons.auto_awesome, size: 14, color: cs.primary),
                  const SizedBox(width: 5),
                  Text('国网预设', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: cs.onSurfaceVariant)),
                ]),
                const SizedBox(height: 8),
                Row(children: [
                  Expanded(child: OutlinedButton.icon(
                    onPressed: () => _applyStandard(app, AppConfig.baud645, 'DL/T645 · 2400bps 8E1'),
                    icon: const Icon(Icons.bolt, size: 15),
                    label: const Text('645 表 2400', style: TextStyle(fontSize: 11.5)),
                  )),
                  const SizedBox(width: 10),
                  Expanded(child: OutlinedButton.icon(
                    onPressed: () => _applyStandard(app, AppConfig.baud698, 'DL/T698 · 9600bps 8E1'),
                    icon: const Icon(Icons.flash_on, size: 15),
                    label: const Text('698 表 9600', style: TextStyle(fontSize: 11.5)),
                  )),
                ]),
              ]),
            ),
          ),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  _dropdown<int>('波特率', app.config.baudrate, AppConfig.baudrateOptions,
                      (v) { app.config.baudrate = v; app.saveConfig(); }),
                  _dropdown<int>('数据位', app.config.dataBits, AppConfig.dataBitsOptions,
                      (v) { app.config.dataBits = v; app.saveConfig(); },
                      labelOf: (v) => v == 8 ? '8 位（国网标准）' : '$v 位'),
                  _dropdown<String>('校验位', app.config.parity, AppConfig.parityOptions,
                      (v) { app.config.parity = v; app.saveConfig(); },
                      labelOf: AppConfig.parityLabel),
                  _dropdown<int>('停止位', app.config.stopBits, AppConfig.stopBitsOptions,
                      (v) { app.config.stopBits = v; app.saveConfig(); }),
                  const SizedBox(height: 6),
                  Row(children: [
                    Icon(Icons.info_outline, size: 13, color: cs.onSurfaceVariant),
                    const SizedBox(width: 5),
                    Expanded(child: Text(
                      '位格式均为 8E1（8 数据位 / 偶校验 / 1 停止位）。默认波特率随规约不同：'
                      'DL/T645-2007 为 2400bps，DL/T698.45 为 9600bps；以电表实际设置为准。',
                      style: TextStyle(fontSize: 10.5, color: cs.onSurfaceVariant, height: 1.4),
                    )),
                  ]),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          // 加密机 / TCP
          SectionTitle(Icons.cloud_outlined, '加密机 / TCP（改表用）'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  _textField('TCP 地址', app.config.tcpHost, (v) { app.config.tcpHost = v; },
                      onDone: app.saveConfig),
                  _textField('TCP 端口', '${app.config.tcpPort}', (v) { app.config.tcpPort = int.tryParse(v) ?? 9009; },
                      keyboard: TextInputType.number, onDone: app.saveConfig),
                  _textField('加密机主机', app.config.encryptHost, (v) { app.config.encryptHost = v; },
                      onDone: app.saveConfig),
                  _textField('加密机端口', '${app.config.encryptPort}', (v) { app.config.encryptPort = int.tryParse(v) ?? 9009; },
                      keyboard: TextInputType.number, onDone: app.saveConfig),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          // AT 指令
          SectionTitle(Icons.terminal, 'AT 指令调试'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  TextField(
                    controller: _atCtrl,
                    decoration: const InputDecoration(
                      labelText: 'AT 指令',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(children: [
                    Expanded(child: FilledButton.tonal(
                      onPressed: connected ? () async {
                        try {
                          final r = await app.sendAt(_atCtrl.text,
                              configChannel: app.ble.hasConfigChannel);
                          setState(() => _atResult = r.isEmpty ? '（无应答）' : r);
                        } catch (e) {
                          setState(() => _atResult = '错误：$e');
                        }
                      } : null,
                      child: const Text('发送 AT'),
                    )),
                    const SizedBox(width: 10),
                    Expanded(child: OutlinedButton(
                      onPressed: connected ? () async {
                        try {
                          final r = await app.ble.authorizeConfig(app.config.adapterAuthPassword);
                          setState(() => _atResult = 'AUTH: $r');
                        } catch (e) {
                          setState(() => _atResult = '错误：$e');
                        }
                      } : null,
                      child: const Text('AUTH 认证'),
                    )),
                  ]),
                  if (_atResult.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: cs.surfaceContainerHighest.withOpacity(0.5),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(_atResult, style: TextStyle(
                        fontFamily: 'monospace', fontSize: 12, color: cs.onSurface)),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 应用国网规约标准串口参数：位格式固定 8E1，仅波特率随规约不同
  void _applyStandard(AppState app, int baud, String message) {
    app.config.baudrate = baud;
    app.config.dataBits = 8;
    app.config.parity = 'E';
    app.config.stopBits = 1;
    app.saveConfig();
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Widget _dropdown<T>(String label, T value, List<T> options, ValueChanged<T> onChanged,
      {String Function(T)? labelOf}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          SizedBox(width: 76, child: Text(label, style: const TextStyle(fontSize: 13))),
          Expanded(
            child: DropdownButtonFormField<T>(
              value: value,
              isExpanded: true,
              decoration: const InputDecoration(border: OutlineInputBorder(), isDense: true),
              items: options.map((o) => DropdownMenuItem<T>(
                value: o,
                child: Text(labelOf != null ? labelOf(o) : '$o', style: const TextStyle(fontSize: 13)),
              )).toList(),
              onChanged: (v) => v != null ? onChanged(v) : null,
            ),
          ),
        ],
      ),
    );
  }

  Widget _textField(String label, String value, ValueChanged<String> onChanged,
      {TextInputType? keyboard, VoidCallback? onDone}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: TextField(
        controller: TextEditingController(text: value),
        keyboardType: keyboard,
        onChanged: onChanged,
        onSubmitted: (_) => onDone?.call(),
        decoration: InputDecoration(labelText: label, border: const OutlineInputBorder(), isDense: true),
      ),
    );
  }
}
