import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/workflow.dart';
import '../providers/app_state.dart';
import '../theme.dart';

class WriteScreen extends StatefulWidget {
  final ValueChanged<int> onGoTab;
  const WriteScreen({super.key, required this.onGoTab});

  @override
  State<WriteScreen> createState() => _WriteScreenState();
}

class _WriteScreenState extends State<WriteScreen> {
  final _meterCtrl = TextEditingController();
  final _assetCtrl = TextEditingController();
  final _commCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    final t = context.read<AppState>().targets;
    _meterCtrl.text = t.meterNo;
    _assetCtrl.text = t.assetCode;
    _commCtrl.text = t.newCommAddress;
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final cs = Theme.of(context).colorScheme;
    final canRun = app.isConnected && !app.isWorkflowRunning && app.config.validate().isEmpty;
    final validation = app.targets.validationFailure(app.config);

    return ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 90),
        children: [
          // 状态卡
          Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                StatusDot(active: app.isConnected),
                const SizedBox(width: 10),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(app.isConnected ? app.connectedDeviceName : '未连接蓝牙适配器',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: cs.onSurface)),
                  Text(app.isConnected ? '串口就绪 · ${app.config.serialSummary}'
                      : '请先到「连接」页连接适配器',
                      style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
                ])),
                Text('${app.completedSteps}/${app.totalSteps}',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800,
                        color: app.completedSteps == app.totalSteps ? AppTheme.success : cs.onSurfaceVariant)),
              ]),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: app.totalSteps == 0 ? 0 : app.completedSteps / app.totalSteps,
                  minHeight: 6,
                  color: app.lastRunSuccess == false ? AppTheme.danger : cs.primary,
                  backgroundColor: cs.surfaceContainerHighest,
                ),
              ),
              if (app.workflowStatus.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(app.workflowStatus, style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
              ],
            ],
          ))),
          if (!app.isConnected)
            Padding(padding: const EdgeInsets.only(top: 8), child: InfoBanner(BannerKind.warn,
              '没有可用链路，扫描并连接适配器后才能执行。', actionLabel: '去连接页 →',
              onAction: () => widget.onGoTab(0))),
          if (app.config.validate().isNotEmpty)
            Padding(padding: const EdgeInsets.only(top: 8), child: InfoBanner(BannerKind.error,
              '参数有 ${app.config.validate().length} 处不合法：${app.config.validate().first}',
              actionLabel: '去连接页 →', onAction: () => widget.onGoTab(0))),
          const SizedBox(height: 8),
          SectionTitle(Icons.flag, '本次写入目标',
              trailing: Text('留空 = 保持当前值', style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant))),
          Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(children: [
            _field('新表号', '留空 = 保持当前表号', _meterCtrl, Icons.numbers,
                (v) => app.targets.meterNo = v),
            _field('新资产管理码', '留空按下方策略处理', _assetCtrl, Icons.qr_code_2,
                (v) => app.targets.assetCode = v),
            _field('新通信地址', '留空 = 保持当前地址（6–12 位）', _commCtrl, Icons.network_cell,
                (v) => app.targets.newCommAddress = v, number: true),
            SwitchListTile(
              title: const Text('资产号高位补零', style: TextStyle(fontSize: 13)),
              subtitle: const Text('前补 0 至 32 字节', style: TextStyle(fontSize: 11)),
              value: app.config.assetCodePadLeft,
              onChanged: (v) { app.config.assetCodePadLeft = v; app.saveConfig(); },
              dense: true,
            ),
            SwitchListTile(
              title: const Text('允许将资产号写为空', style: TextStyle(fontSize: 13)),
              subtitle: const Text('留空时写入 32 字节全 00', style: TextStyle(fontSize: 11)),
              value: app.config.assetCodeAllowEmpty,
              onChanged: (v) { app.config.assetCodeAllowEmpty = v; app.saveConfig(); },
              dense: true,
            ),
          ]))),
          const SizedBox(height: 8),
          if (validation != null)
            InfoBanner(BannerKind.warn, validation)
          else
            const InfoBanner(BannerKind.ok, '目标合法，可以执行。'),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: canRun ? () => app.runWorkflow() : null,
            icon: app.isWorkflowRunning
                ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.play_arrow),
            label: Text(app.isWorkflowRunning ? '执行中…' : '执行完整流程'),
          ),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: OutlinedButton.icon(
              onPressed: canRun ? () => app.readAddressOnly() : null,
              icon: const Icon(Icons.wifi_find, size: 16),
              label: const Text('读通信地址', style: TextStyle(fontSize: 12)),
            )),
            const SizedBox(width: 10),
            Expanded(child: OutlinedButton.icon(
              onPressed: canRun ? () => widget.onGoTab(4) : null,
              icon: const Icon(Icons.terminal, size: 16),
              label: const Text('打开调试台', style: TextStyle(fontSize: 12)),
            )),
          ]),
          const SizedBox(height: 12),
          SectionTitle(Icons.list_alt, '执行流程',
              trailing: IconButton(
                tooltip: '重置流程',
                icon: const Icon(Icons.restart_alt, size: 20),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                onPressed: app.isWorkflowRunning ? null : () {
                  app.resetWorkflow();
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('流程状态已重置')));
                },
              )),
          Card(child: Column(
            children: WorkflowSteps.all.asMap().entries.map((e) {
              final i = e.key + 1;
              final step = e.value;
              final status = app.stepStatus[step.key] ?? StepStatus.pending;
              return _stepRow(i, step, status, cs);
            }).toList(),
          )),
        ],
    );
  }

  Widget _stepRow(int index, StepDefinition step, StepStatus status, ColorScheme cs) {
    Color color;
    String label;
    switch (status) {
      case StepStatus.pending:
        color = cs.outline; label = '待执行'; break;
      case StepStatus.running:
        color = AppTheme.warning; label = '执行中'; break;
      case StepStatus.done:
        color = AppTheme.success; label = '完成'; break;
      case StepStatus.failed:
        color = AppTheme.danger; label = '失败'; break;
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      child: Row(children: [
        CircleAvatar(
          radius: 13,
          backgroundColor: color.withOpacity(0.15),
          child: status == StepStatus.running
              ? SizedBox(width: 13, height: 13, child: CircularProgressIndicator(strokeWidth: 2, color: color))
              : Text('$index', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: color)),
        ),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(step.title, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600,
              color: status == StepStatus.pending ? cs.onSurfaceVariant : cs.onSurface)),
          const SizedBox(height: 2),
          Text(step.detail, style: TextStyle(fontSize: 10.5, color: cs.onSurfaceVariant)),
        ])),
        Text(label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: color)),
      ]),
    );
  }

  Widget _field(String label, String hint, TextEditingController ctrl, IconData icon,
      ValueChanged<String> onChanged, {bool number = false}) {
    return Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: TextField(
      controller: ctrl,
      keyboardType: number ? TextInputType.number : TextInputType.text,
      onChanged: onChanged,
      decoration: InputDecoration(
        labelText: label, hintText: hint, isDense: true,
        prefixIcon: Icon(icon, size: 18), border: const OutlineInputBorder(),
      ),
    ));
  }
}
