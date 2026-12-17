import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/workflow.dart';
import '../protocols/dlt698_codec.dart';
import '../providers/app_state.dart';
import '../theme.dart';

class DebugScreen extends StatefulWidget {
  const DebugScreen({super.key});

  @override
  State<DebugScreen> createState() => _DebugScreenState();
}

class _DebugScreenState extends State<DebugScreen> {
  final _draftCtrl = TextEditingController();
  final _periodCtrl = TextEditingController(text: '1000');
  bool _asciiMode = false;
  bool _appendCrlf = false;
  bool _timedOn = false;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  List<int>? get _payload {
    if (_asciiMode) {
      var t = _draftCtrl.text;
      if (_appendCrlf) t += '\r\n';
      if (t.isEmpty) return null;
      return t.codeUnits;
    }
    final cleaned = _draftCtrl.text.replaceAll(RegExp(r'[\s,\-:]'), '');
    if (cleaned.isEmpty || cleaned.length % 2 != 0 || !RegExp(r'^[0-9A-Fa-f]+$').hasMatch(cleaned)) {
      return null;
    }
    return Dlt698Codec.hexToBytes(cleaned);
  }

  String? get _inputIssue {
    final t = _draftCtrl.text.trim();
    if (t.isEmpty) return null;
    if (_payload != null) return null;
    if (_asciiMode) return '文本无法编码';
    final digits = t.replaceAll(RegExp(r'[^0-9A-Fa-f]'), '').length;
    if (RegExp(r'[^0-9A-Fa-f\s,\-:]').hasMatch(t)) return 'HEX 中出现非十六进制字符';
    return 'HEX 位数是奇数（$digits 位），每字节要两位';
  }

  void _send() async {
    final data = _payload;
    if (data == null || data.isEmpty) return;
    try {
      await context.read<AppState>().debugSend(data);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  void _toggleTimer(bool on) {
    setState(() => _timedOn = on);
    _timer?.cancel();
    if (on) {
      final ms = (int.tryParse(_periodCtrl.text) ?? 1000).clamp(50, 60000);
      _timer = Timer.periodic(Duration(milliseconds: ms), (_) => _send());
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final cs = Theme.of(context).colorScheme;
    final data = _payload;
    final byteCount = data?.length ?? 0;
    final frameCheck = (!_asciiMode && data != null && data.length >= 8)
        ? Dlt698Codec.frameCheck(Dlt698Codec.bytesToHex(data))
        : null;
    String sumText = '';
    if (data != null && data.length >= 2) {
      sumText = 'SUM ${Dlt698Codec.toHex4(Dlt698Codec.sum16(data))} · FCS ${Dlt698Codec.toHex4(Dlt698Codec.fcs16(data))}';
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('调试台'),
        actions: [
          IconButton(tooltip: app.monitorOn ? '暂停监听' : '开始监听',
              onPressed: () => app.toggleMonitor(),
              icon: Icon(app.monitorOn ? Icons.pause_circle : Icons.play_circle)),
          PopupMenuButton<String>(onSelected: (v) async {
            if (v == 'copy') {
              final text = app.monitor.map((e) =>
                '[${_fmt(e['time'])}] ${e['dir']} ${e['hex']}').join('\n');
              await Clipboard.setData(ClipboardData(text: text));
              if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('已复制')));
            } else if (v == 'csv') {
              final p = await app.exportMonitorCsv();
              if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('已导出：$p')));
            } else if (v == 'clear') {
              app.clearMonitor();
            }
          }, itemBuilder: (_) => [
            const PopupMenuItem(value: 'copy', child: Text('复制收发记录')),
            const PopupMenuItem(value: 'csv', child: Text('导出 CSV')),
            const PopupMenuItem(value: 'clear', child: Text('清空记录与计数')),
          ]),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 90),
        children: [
          // 状态
          Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                StatusDot(active: app.isConnected),
                const SizedBox(width: 10),
                Text(app.isConnected ? app.connectedDeviceName : '未连接适配器',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: cs.onSurface)),
                const Spacer(),
                Switch(value: app.monitorOn, onChanged: (_) => app.toggleMonitor()),
              ]),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(child: StatTile(label: '已发', value: '${app.txBytes} B', icon: Icons.upload)),
                const SizedBox(width: 10),
                Expanded(child: StatTile(label: '已收', value: '${app.rxBytes} B', icon: Icons.download)),
                const SizedBox(width: 10),
                Expanded(child: StatTile(label: '记录', value: '${app.monitor.length} 条', icon: Icons.list_alt)),
              ]),
            ],
          ))),
          if (!app.isConnected)
            Padding(padding: const EdgeInsets.only(top: 8), child: InfoBanner(BannerKind.warn,
              '没有可用链路，请先到连接页连接适配器。')),
          const SizedBox(height: 8),
          SectionTitle(Icons.send, '发送区',
              trailing: SizedBox(width: 140, child: SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: false, label: Text('HEX')),
                  ButtonSegment(value: true, label: Text('ASCII')),
                ],
                selected: {_asciiMode},
                onSelectionChanged: (s) => setState(() => _asciiMode = s.first),
              ))),
          Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(controller: _draftCtrl, maxLines: 4,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
                decoration: InputDecoration(
                  hintText: _asciiMode ? '输入要发送的文本，如 AT+BAUD?' : '输入十六进制，如 FE FE 68 17 00 …',
                  border: const OutlineInputBorder(), isDense: true,
                ),
              ),
              const SizedBox(height: 8),
              if (_inputIssue != null)
                Text(_inputIssue!, style: const TextStyle(fontSize: 11.5, color: AppTheme.danger))
              else
                Row(children: [
                  Text('$byteCount 字节', style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant)),
                  if (frameCheck != null) ...[
                    const SizedBox(width: 10),
                    Expanded(child: Text(frameCheck, style: TextStyle(fontSize: 11,
                        color: frameCheck.contains('通过') ? AppTheme.success : AppTheme.warning))),
                  ],
                  if (sumText.isNotEmpty)
                    Text(sumText, style: TextStyle(fontSize: 10, fontFamily: 'monospace', color: cs.onSurfaceVariant)),
                ]),
              const SizedBox(height: 6),
              SwitchListTile(title: const Text('发送时追加 \\r\\n', style: TextStyle(fontSize: 12)),
                value: _appendCrlf, onChanged: (v) => setState(() => _appendCrlf = v), dense: true),
              Row(children: [
                Expanded(child: FilledButton.icon(
                  onPressed: (_payload != null && byteCount > 0 && app.isConnected) ? _send : null,
                  icon: const Icon(Icons.send, size: 16), label: const Text('发送'),
                )),
                const SizedBox(width: 10),
                OutlinedButton(onPressed: () => _draftCtrl.clear(), child: const Text('清空')),
              ]),
              const Divider(height: 20),
              Row(children: [
                const Text('定时发送', style: TextStyle(fontSize: 12)),
                Switch(value: _timedOn, onChanged: _toggleTimer),
                SizedBox(width: 64, child: TextField(controller: _periodCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(border: OutlineInputBorder(), isDense: true),
                )),
                const Text(' ms', style: TextStyle(fontSize: 11)),
              ]),
            ],
          ))),
          const SizedBox(height: 8),
          SectionTitle(Icons.bolt, '快捷帧',
              trailing: IconButton(tooltip: '新增', icon: const Icon(Icons.add_circle_outline),
                  onPressed: () => _showAddQuick(context))),
          Card(child: Column(children: app.quickFrames.map((q) => ListTile(
            onTap: app.isConnected ? () async {
              try {
                if (q.isAT) {
                  await app.debugSend(q.body.codeUnits, atChannel: true);
                } else {
                  await app.debugSend(Dlt698Codec.hexToBytes(q.body));
                }
              } catch (e) {
                if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
              }
            } : null,
            title: Row(children: [
              Text(q.name, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
              const SizedBox(width: 6),
              _chip(q.isAT ? 'AT' : 'HEX', q.isAT ? AppTheme.warning : cs.primary),
            ]),
            subtitle: Text(q.body, style: const TextStyle(fontSize: 10, fontFamily: 'monospace'),
                maxLines: 1, overflow: TextOverflow.ellipsis),
            trailing: q.builtin ? null : IconButton(icon: const Icon(Icons.remove_circle_outline, color: AppTheme.danger),
                onPressed: () => app.removeQuickFrame(q)),
          )).toList())),
          const SizedBox(height: 8),
          SectionTitle(Icons.list, '收发记录',
              trailing: Text('${app.monitor.length}', style: const TextStyle(fontSize: 12))),
          if (app.monitor.isEmpty)
            Card(child: Padding(padding: const EdgeInsets.symmetric(vertical: 28), child: Center(
              child: Column(children: [
                Icon(Icons.show_chart, size: 34, color: cs.onSurfaceVariant),
                const SizedBox(height: 8),
                const Text('还没有收发', style: TextStyle(fontSize: 13)),
                const Text('打开监听，发一帧看表回不回字节', style: TextStyle(fontSize: 11)),
              ]),
            )))
          else
            Card(child: Column(children: app.monitor.reversed.take(50).map((e) => _monitorRow(e, cs)).toList())),
        ],
      ),
    );
  }

  Widget _monitorRow(Map<String, dynamic> e, ColorScheme cs) {
    final isSend = e['dir'] == '发';
    final color = isSend ? cs.primary : AppTheme.success;
    return Padding(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          _chip(e['dir'], color),
          if ((e['note'] ?? '').isNotEmpty) ...[
            const SizedBox(width: 6),
            Text(e['note'], style: TextStyle(fontSize: 10, color: cs.onSurfaceVariant)),
          ],
          const Spacer(),
          Text('${e['hex'].toString().replaceAll(' ', '').length ~/ 2} B · ${_fmt(e['time'])}',
              style: TextStyle(fontSize: 10, color: cs.onSurfaceVariant)),
        ]),
        const SizedBox(height: 4),
        Text(e['hex'], style: const TextStyle(fontFamily: 'monospace', fontSize: 11)),
        const SizedBox(height: 2),
        Text(_asciiPreview(e['hex']), style: TextStyle(fontSize: 10, fontFamily: 'monospace', color: cs.onSurfaceVariant)),
      ]),
    );
  }

  Widget _chip(String text, Color color) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
    decoration: BoxDecoration(color: color.withOpacity(0.12), borderRadius: BorderRadius.circular(6)),
    child: Text(text, style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: color)),
  );

  String _fmt(dynamic t) {
    if (t is! DateTime) return '';
    return '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}:${t.second.toString().padLeft(2, '0')}.${t.millisecond}';
  }

  String _asciiPreview(String hex) {
    final bytes = Dlt698Codec.hexToBytes(hex);
    return bytes.map((b) => (b >= 0x20 && b <= 0x7E) ? String.fromCharCode(b) : '.').join();
  }

  void _showAddQuick(BuildContext context) {
    final nameCtrl = TextEditingController();
    final bodyCtrl = TextEditingController();
    bool isAt = false;
    showDialog(context: context, builder: (ctx) => StatefulBuilder(builder: (ctx, setS) => AlertDialog(
      title: const Text('新增快捷帧'),
      content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: '名称')),
        const SizedBox(height: 10),
        SwitchListTile(title: const Text('走 AT 配置通道'), value: isAt,
            onChanged: (v) => setS(() => isAt = v), dense: true),
        TextField(controller: bodyCtrl, maxLines: 3,
            decoration: InputDecoration(labelText: isAt ? 'AT 指令' : 'HEX 帧')),
      ])),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
        FilledButton(onPressed: () {
          if (nameCtrl.text.trim().isEmpty || bodyCtrl.text.trim().isEmpty) return;
          context.read<AppState>().addQuickFrame(QuickFrame(
            name: nameCtrl.text.trim(), body: bodyCtrl.text.trim(),
            channel: isAt ? 'at' : 'data', isHex: !isAt,
          ));
          Navigator.pop(ctx);
        }, child: const Text('保存')),
      ],
    )));
  }
}
