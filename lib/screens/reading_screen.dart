import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:provider/provider.dart';

import '../models/meter.dart';
import '../providers/app_state.dart';

class ReadingScreen extends StatefulWidget {
  const ReadingScreen({super.key});

  @override
  State<ReadingScreen> createState() => _ReadingScreenState();
}

class _ReadingScreenState extends State<ReadingScreen> {
  MeterConfig? _selectedMeter;
  ReadingRecord? _lastResult;
  List<ScanResult> _scanResults = [];
  bool _scanning = false;

  @override
  void initState() {
    super.initState();
    final app = context.read<AppState>();
    if (app.meters.isNotEmpty) _selectedMeter = app.meters.first;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final app = context.read<AppState>();
    if (_selectedMeter != null && !app.meters.any((m) => m.id == _selectedMeter!.id)) {
      _selectedMeter = app.meters.isNotEmpty ? app.meters.first : null;
    }
  }

  Future<void> _startScan() async {
    if (FlutterBluePlus.adapterStateNow != BluetoothAdapterState.on) {
      _showMessage('请先打开手机蓝牙');
      return;
    }
    setState(() {
      _scanning = true;
      _scanResults = [];
    });
    final app = context.read<AppState>();
    app.ble.scan().listen(
      (results) {
        if (mounted) setState(() => _scanResults = results);
      },
      onDone: () {
        if (mounted) setState(() => _scanning = false);
      },
    );
  }

  Future<void> _connect(BluetoothDevice device) async {
    final app = context.read<AppState>();
    await app.connectTo(device);
    await app.ble.stopScan();
    if (mounted) setState(() => _scanning = false);
  }

  Future<void> _read() async {
    final app = context.read<AppState>();
    final meter = _selectedMeter;
    if (meter == null) {
      _showMessage('请先到「电表」页添加一个电表');
      return;
    }
    if (!app.isConnected) {
      _showMessage('请先扫描并连接数熵 ED-N2');
      return;
    }
    setState(() => _lastResult = null);
    try {
      final record = await app.readMeter(meter);
      setState(() => _lastResult = record);
      if (!record.success) _showMessage(record.error ?? '解析失败');
    } catch (e) {
      _showMessage('抄表失败: $e');
    }
  }

  void _showMessage(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('蓝牙抄表 · 数熵 ED-N2'), centerTitle: true),
      body: Consumer<AppState>(
        builder: (context, app, _) {
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _buildConnectionCard(app),
              const SizedBox(height: 12),
              _buildMeterSelector(app),
              const SizedBox(height: 16),
              _buildReadButton(app),
              const SizedBox(height: 8),
              _buildStatusLine(app),
              const SizedBox(height: 16),
              if (_lastResult != null) _buildResultCard(_lastResult!),
              if (_lastResult == null) _buildEmptyHint(),
              const SizedBox(height: 24),
              _buildScanSection(app),
            ],
          );
        },
      ),
    );
  }

  /// 连接状态卡片：参考熵灵的设备连接风格
  Widget _buildConnectionCard(AppState app) {
    final connected = app.isConnected;
    final meter = _selectedMeter;
    return Card(
      color: connected ? Colors.green.shade50 : Colors.grey.shade50,
      elevation: connected ? 2 : 0,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: connected ? Colors.green : Colors.grey.shade400,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(connected ? Icons.bluetooth_connected : Icons.bluetooth_disabled,
                      color: Colors.white, size: 24),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        connected ? (app.connectedDeviceName ?? '数熵 ED-N2-RS485') : '未连接设备',
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        connected ? 'BLE 已连接 · 通道就绪' : '在下方扫描并连接数熵 ED-N2',
                        style: TextStyle(fontSize: 13, color: Colors.grey.shade700),
                      ),
                    ],
                  ),
                ),
                if (connected)
                  OutlinedButton(onPressed: () => app.disconnect(), child: const Text('断开')),
              ],
            ),
            if (connected) ...[
              const SizedBox(height: 14),
              const Divider(height: 1),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _infoChip(Icons.speed, '${meter?.baudRate ?? '--'} bps'),
                  _infoChip(Icons.numbers, '${meter?.dataBits ?? 8} 数据位'),
                  _infoChip(
                    Icons.verified_user,
                    '${meter?.parity.short ?? 'E'} 校验（硬件下发）',
                    highlight: true,
                  ),
                  _infoChip(Icons.horizontal_rule, '${meter?.stopBits ?? 1} 停止位'),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Icon(Icons.check_circle, size: 15, color: Colors.green.shade700),
                  const SizedBox(width: 6),
                  Text('偶校验由 4 字节串口头自动配置，无需 AT 指令',
                      style: TextStyle(fontSize: 12, color: Colors.green.shade700)),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _infoChip(IconData icon, String text, {bool highlight = false}) {
    final bg = highlight ? Colors.green.shade100 : Colors.blue.shade50;
    final fg = highlight ? Colors.green.shade800 : Colors.blue.shade800;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(8)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: fg),
          const SizedBox(width: 5),
          Text(text, style: TextStyle(fontSize: 12, color: fg)),
        ],
      ),
    );
  }

  Widget _buildMeterSelector(AppState app) {
    return DropdownButtonFormField<MeterConfig>(
      value: _selectedMeter,
      decoration: const InputDecoration(
        labelText: '选择电表',
        border: OutlineInputBorder(),
        prefixIcon: Icon(Icons.electric_meter_outlined),
      ),
      items: app.meters
          .map((m) => DropdownMenuItem(
                value: m,
                child: Text('${m.name} · ${m.protocol.label} · ${m.baudRate}/${m.parity.short}1'),
              ))
          .toList(),
      onChanged: (v) => setState(() {
        _selectedMeter = v;
        _lastResult = null;
      }),
      hint: const Text('请先在「电表」页添加电表'),
    );
  }

  Widget _buildReadButton(AppState app) {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton.icon(
        onPressed: (app.isReading || !app.isConnected) ? null : _read,
        icon: app.isReading
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
              )
            : const Icon(Icons.bolt),
        label: Text(app.isReading ? '正在读取...' : '一键抄表'),
        style: ElevatedButton.styleFrom(
          padding: const EdgeInsets.symmetric(vertical: 16),
          textStyle: const TextStyle(fontSize: 16),
        ),
      ),
    );
  }

  Widget _buildStatusLine(AppState app) {
    if (app.statusMessage.isEmpty) return const SizedBox.shrink();
    return Center(
      child: Text(app.statusMessage,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
    );
  }

  Widget _buildResultCard(ReadingRecord record) {
    return Card(
      color: record.success ? Colors.blue.shade50 : Colors.red.shade50,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(record.success ? Icons.check_circle : Icons.error,
                    color: record.success ? Colors.green : Colors.red),
                const SizedBox(width: 8),
                Text('抄表结果', style: Theme.of(context).textTheme.titleMedium!),
                const Spacer(),
                Text(_formatTime(record.timestamp),
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
              ],
            ),
            const Divider(),
            if (!record.success)
              Text(record.error ?? '未知错误', style: const TextStyle(color: Colors.red))
            else
              ...record.items.map(
                (item) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      Expanded(child: Text(item.name)),
                      Text('${item.value.toStringAsFixed(2)} ${item.unit}',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyHint() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40),
      child: Center(
        child: Column(
          children: [
            Icon(Icons.electric_meter_outlined, size: 64, color: Colors.grey.shade300),
            const SizedBox(height: 12),
            Text('连接模块并选择电表后，点击「一键抄表」',
                style: TextStyle(color: Colors.grey.shade600)),
          ],
        ),
      ),
    );
  }

  Widget _buildScanSection(AppState app) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.bluetooth_searching, size: 20),
                const SizedBox(width: 8),
                const Text('蓝牙设备', style: TextStyle(fontWeight: FontWeight.bold)),
                const Spacer(),
                OutlinedButton(
                  onPressed: _scanning ? null : _startScan,
                  child: Text(_scanning ? '扫描中…' : '扫描设备'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            const Text(
              '寻找数熵 ED-N2-RS485（首次配对 PIN：000000）',
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
            if (_scanResults.isNotEmpty) ...[
              const SizedBox(height: 12),
              ..._scanResults.map(
                (r) => ListTile(
                  leading: const Icon(Icons.bluetooth, color: Colors.blue),
                  title: Text(r.device.platformName.isEmpty
                      ? '(未命名设备)'
                      : r.device.platformName),
                  subtitle: Text('${r.device.remoteId} · ${r.rssi} dBm'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _connect(r.device),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _formatTime(DateTime t) {
    return '${t.month}/${t.day} ${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
  }
}
