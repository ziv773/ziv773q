import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/app_state.dart';
import '../theme.dart';

class VerifyScreen extends StatefulWidget {
  final ValueChanged<int> onGoTab;
  const VerifyScreen({super.key, required this.onGoTab});

  @override
  State<VerifyScreen> createState() => _VerifyScreenState();
}

class _VerifyScreenState extends State<VerifyScreen> {
  final _regionCtrl = TextEditingController(text: '默认台区');

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final cs = Theme.of(context).colorScheme;
    final hasResult = app.verifiedMeterNo != null || app.verifiedAsset != null || app.verifiedComm != null;

    return Scaffold(
      appBar: AppBar(title: const Text('验收与台账')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 90),
        children: [
          if (hasResult)
            const InfoBanner(BannerKind.ok, '回读完成，三项数据可归档。台账按地区分开保存，导出为 Excel 可直接打开的 CSV。')
          else if (app.lastRunSuccess == false)
            InfoBanner(BannerKind.error, '上次执行没有走完，先看日志定位原因，再重新执行。',
                actionLabel: '去日志页 →', onAction: () => widget.onGoTab(5))
          else
            const InfoBanner(BannerKind.info, '还没有回读结果。执行完整流程，或到调试台手工抄录。'),
          const SizedBox(height: 8),
          SectionTitle(Icons.compare_arrows, '改前 / 回读对照'),
          Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(children: [
            _compareRow('表号', app.config.meterNo, app.verifiedMeterNo ?? '—', cs),
            const Divider(height: 20),
            _compareRow('资产号', app.targets.assetCode.isEmpty ? '（保持）' : app.targets.assetCode,
                app.verifiedAsset ?? '—', cs),
            const Divider(height: 20),
            _compareRow('通信地址', app.config.currentAddress, app.verifiedComm ?? '—', cs),
          ]))),
          const SizedBox(height: 12),
          SectionTitle(Icons.save, '归档台账'),
          Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(children: [
            TextField(controller: _regionCtrl,
              decoration: const InputDecoration(labelText: '台区 / 地区', border: OutlineInputBorder(), isDense: true)),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: FilledButton.tonal(
                onPressed: hasResult ? () async {
                  await app.saveToLedger(region: _regionCtrl.text.trim().isEmpty ? '默认台区' : _regionCtrl.text.trim());
                  if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('已归档到账本')));
                } : null,
                child: const Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center,
                  children: [Icon(Icons.add, size: 16), SizedBox(width: 6), Text('存入台账', style: TextStyle(fontSize: 12))]),
              )),
              const SizedBox(width: 10),
              Expanded(child: OutlinedButton.icon(
                onPressed: app.ledger.isEmpty ? null : () async {
                  final p = await app.exportLedgerCsv();
                  if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('已导出：$p')));
                },
                icon: const Icon(Icons.file_download, size: 16),
                label: const Text('导出 CSV', style: TextStyle(fontSize: 12)),
              )),
            ]),
          ]))),
          const SizedBox(height: 8),
          SectionTitle(Icons.table_rows, '台账记录',
              trailing: Text('${app.ledger.length} 条', style: const TextStyle(fontSize: 12))),
          if (app.ledger.isEmpty)
            const Card(child: Padding(padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(child: Text('暂无台账', style: TextStyle(fontSize: 12.5)))))
          else
            Card(child: Column(children: app.ledger.map((l) => ListTile(
              leading: CircleAvatar(radius: 16, backgroundColor: cs.primary.withOpacity(0.12),
                child: Icon(Icons.electric_meter, size: 16, color: cs.primary)),
              title: Text('${l.region} · ${l.meterNo}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
              subtitle: Text('资产 ${l.assetBefore} → ${l.assetAfter}', style: const TextStyle(fontSize: 11)),
              trailing: Text('${l.time.month}/${l.time.day}', style: const TextStyle(fontSize: 11)),
            )).toList())),
        ],
      ),
    );
  }

  Widget _compareRow(String label, String before, String after, ColorScheme cs) {
    return Row(children: [
      SizedBox(width: 72, child: Text(label, style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant))),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('改前', style: TextStyle(fontSize: 10, color: cs.onSurfaceVariant)),
        Text(before, style: const TextStyle(fontSize: 13), maxLines: 1, overflow: TextOverflow.ellipsis),
      ])),
      const Icon(Icons.arrow_forward, size: 16),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('回读', style: TextStyle(fontSize: 10, color: cs.onSurfaceVariant)),
        Text(after, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: cs.primary),
            maxLines: 1, overflow: TextOverflow.ellipsis),
      ])),
    ]);
  }
}
