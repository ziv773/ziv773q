import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/meter.dart';
import '../providers/app_state.dart';

class MeterConfigScreen extends StatelessWidget {
  const MeterConfigScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('电表管理'), centerTitle: true),
      body: Consumer<AppState>(
        builder: (context, app, _) {
          if (app.meters.isEmpty) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.electric_meter_outlined, size: 72, color: Colors.grey.shade300),
                  const SizedBox(height: 16),
                  const Text('还没有电表，点击下方按钮添加'),
                ],
              ),
            );
          }
          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: app.meters.length,
            itemBuilder: (context, index) {
              final meter = app.meters[index];
              return Card(
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: meter.protocol == ProtocolType.dlt645
                        ? Colors.blue.shade100
                        : Colors.orange.shade100,
                    child: Icon(
                      Icons.electric_meter,
                      color: meter.protocol == ProtocolType.dlt645 ? Colors.blue : Colors.orange,
                    ),
                  ),
                  title: Text(meter.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text(
                    '${meter.protocol.label} · ${meter.baudRate}/${meter.parity.short}1 · 地址 ${meter.address}',
                  ),
                  trailing: PopupMenuButton<String>(
                    onSelected: (action) {
                      if (action == 'edit') {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => MeterEditPage(meter: meter),
                          ),
                        );
                      } else if (action == 'delete') {
                        _confirmDelete(context, app, meter);
                      }
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'edit', child: Text('编辑')),
                      PopupMenuItem(value: 'delete', child: Text('删除')),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const MeterEditPage()),
        ),
        child: const Icon(Icons.add),
      ),
    );
  }

  void _confirmDelete(BuildContext context, AppState app, MeterConfig meter) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('删除电表'),
        content: Text('确定删除「${meter.name}」吗？抄表历史会保留。'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
          TextButton(
            onPressed: () {
              app.deleteMeter(meter.id);
              Navigator.pop(ctx);
            },
            child: const Text('删除', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }
}

class MeterEditPage extends StatefulWidget {
  final MeterConfig? meter;

  const MeterEditPage({super.key, this.meter});

  @override
  State<MeterEditPage> createState() => _MeterEditPageState();
}

class _MeterEditPageState extends State<MeterEditPage> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _nameCtrl;
  late TextEditingController _addressCtrl;
  late TextEditingController _registerCtrl;
  late ProtocolType _protocol;
  late int _baudRate;
  late int _registerCount;
  late SerialParity _parity;
  late int _dataBits;
  late int _stopBits;

  @override
  void initState() {
    super.initState();
    final m = widget.meter;
    _nameCtrl = TextEditingController(text: m?.name ?? '');
    _addressCtrl = TextEditingController(text: m?.address ?? '');
    _registerCtrl = TextEditingController(text: m?.register.toString() ?? '0');
    _protocol = m?.protocol ?? ProtocolType.dlt645;
    _baudRate = m?.baudRate ?? ProtocolType.dlt645.defaultBaud;
    _registerCount = m?.registerCount ?? 2;
    // DL/T645 国标要求偶校验；Modbus 多为无校验
    _parity = m?.parity ?? (m?.protocol == ProtocolType.modbus ? SerialParity.none : SerialParity.even);
    _dataBits = m?.dataBits ?? 8;
    _stopBits = m?.stopBits ?? 1;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _addressCtrl.dispose();
    _registerCtrl.dispose();
    super.dispose();
  }

  void _onProtocolChanged(ProtocolType? value) {
    if (value == null) return;
    setState(() {
      _protocol = value;
      _baudRate = value.defaultBaud;
      // 国网 645/698 默认偶校验 8E1，Modbus 多为无校验 8N1
      _parity = value == ProtocolType.modbus
          ? SerialParity.none
          : SerialParity.even;
      _addressCtrl.text = '';
    });
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final app = context.read<AppState>();
    final meter = MeterConfig(
      id: widget.meter?.id ?? '',
      name: _nameCtrl.text.trim(),
      protocol: _protocol,
      baudRate: _baudRate,
      address: _addressCtrl.text.trim(),
      register: int.tryParse(_registerCtrl.text) ?? 0,
      registerCount: _registerCount,
      parity: _parity,
      dataBits: _dataBits,
      stopBits: _stopBits,
    );
    app.saveMeter(meter);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    // 国网电表规约（645/698）都用表号寻址；Modbus 才用从站号+寄存器
    final isMeter = _protocol == ProtocolType.dlt645 || _protocol == ProtocolType.dlt698;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.meter == null ? '添加电表' : '编辑电表'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _nameCtrl,
                decoration: const InputDecoration(
                  labelText: '电表名称',
                  hintText: '例如：家里总表',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.label_outlined),
                ),
                validator: (v) => (v == null || v.trim().isEmpty) ? '请输入名称' : null,
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<ProtocolType>(
                value: _protocol,
                decoration: const InputDecoration(
                  labelText: '通信规约',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.description_outlined),
                ),
                items: ProtocolType.values
                    .map((p) => DropdownMenuItem(value: p, child: Text(p.label)))
                    .toList(),
                onChanged: _onProtocolChanged,
              ),
              Padding(
                padding: const EdgeInsets.only(top: 8, left: 4),
                child: Text(_protocol.description, style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<int>(
                value: _baudRate,
                decoration: const InputDecoration(
                  labelText: '波特率',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.speed),
                ),
                items: kSupportedBaudRates
                    .map((b) => DropdownMenuItem(value: b, child: Text('$b bps')))
                    .toList(),
                onChanged: (v) => setState(() => _baudRate = v!),
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<SerialParity>(
                value: _parity,
                decoration: const InputDecoration(
                  labelText: '校验位',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.verified_user_outlined),
                ),
                items: SerialParity.values
                    .map((p) => DropdownMenuItem(value: p, child: Text(p.label)))
                    .toList(),
                onChanged: (v) => setState(() => _parity = v!),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 8, left: 4),
                child: Text(
                  '国网 DL/T645、DL/T698 电表多为偶校验(8E1)。数熵 ED-N2 通过 4 字节串口头'
                  '直接下发校验位，原生支持偶校验，无需探测固件。',
                  style: TextStyle(fontSize: 12, color: Colors.green.shade700),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<int>(
                      value: _dataBits,
                      decoration: const InputDecoration(
                        labelText: '数据位',
                        border: OutlineInputBorder(),
                      ),
                      items: [7, 8]
                          .map((b) => DropdownMenuItem(
                                value: b,
                                child: Text(b == 8 ? '8 位（国网标准）' : '$b 位'),
                              ))
                          .toList(),
                      onChanged: (v) => setState(() => _dataBits = v!),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: DropdownButtonFormField<int>(
                      value: _stopBits,
                      decoration: const InputDecoration(
                        labelText: '停止位',
                        border: OutlineInputBorder(),
                      ),
                      items: [1, 2]
                          .map((s) => DropdownMenuItem(value: s, child: Text('$s 位')))
                          .toList(),
                      onChanged: (v) => setState(() => _stopBits = v!),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _addressCtrl,
                decoration: InputDecoration(
                  labelText: isMeter ? '电表表号（十六进制）' : '从站地址（1~247）',
                  hintText: isMeter ? '例如：000000000001（698可填8位）' : '例如：1',
                  border: const OutlineInputBorder(),
                  prefixIcon: const Icon(Icons.numbers),
                ),
                validator: (v) {
                  if (v == null || v.trim().isEmpty) return '请输入地址';
                  if (_protocol == ProtocolType.dlt645 && v.trim().length != 12) {
                    return '645 表号必须为 12 位';
                  }
                  return null;
                },
              ),
              if (!isMeter) ...[
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _registerCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: '起始寄存器',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: DropdownButtonFormField<int>(
                        value: _registerCount,
                        decoration: const InputDecoration(
                          labelText: '寄存器数量',
                          border: OutlineInputBorder(),
                        ),
                        items: [1, 2, 4]
                            .map((c) => DropdownMenuItem(value: c, child: Text('$c')))
                            .toList(),
                        onChanged: (v) => setState(() => _registerCount = v!),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 32),
              ElevatedButton(
                onPressed: _save,
                child: const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Text('保存'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
