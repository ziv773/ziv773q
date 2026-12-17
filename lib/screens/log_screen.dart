import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../providers/app_state.dart';
import '../theme.dart';

class LogScreen extends StatelessWidget {
  const LogScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Column(
        children: [
          Container(
            color: Theme.of(context).colorScheme.surface,
            child: Padding(
              padding: const EdgeInsets.only(left: 12, right: 6, top: 6),
              child: Row(children: [
                const Expanded(
                  child: TabBar(tabs: [
                    Tab(text: '步骤日志'),
                    Tab(text: '原始报文'),
                  ]),
                ),
                IconButton(
                  tooltip: '清空',
                  onPressed: () => _confirmClear(context),
                  icon: const Icon(Icons.delete_outline, size: 20),
                ),
              ]),
            ),
          ),
          const Expanded(
            child: TabBarView(children: [
              _LogList(),
              _FrameList(),
            ]),
          ),
        ],
      ),
    );
  }

  void _confirmClear(BuildContext context) {
    showDialog(context: context, builder: (ctx) => AlertDialog(
      title: const Text('清空日志与报文？'),
      content: const Text('流程进度会一起重置。'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
        FilledButton(onPressed: () {
          context.read<AppState>().clearLogs();
          Navigator.pop(ctx);
        }, child: const Text('清空')),
      ],
    ));
  }
}

class _LogList extends StatelessWidget {
  const _LogList();

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final cs = Theme.of(context).colorScheme;
    if (app.stepLogs.isEmpty) {
      return Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.article_outlined, size: 44, color: cs.onSurfaceVariant),
        const SizedBox(height: 12),
        const Text('还没有日志', style: TextStyle(fontSize: 14)),
        const Text('执行流程或链路探测后会逐条记录', style: TextStyle(fontSize: 12)),
      ]));
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 90),
      itemCount: app.stepLogs.length,
      itemBuilder: (_, i) {
        final l = app.stepLogs[i];
        return Card(child: ListTile(
          leading: Icon(l.success ? Icons.check_circle : Icons.cancel,
              color: l.success ? AppTheme.success : AppTheme.danger),
          title: Text(l.name, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
          subtitle: Text(l.message, style: const TextStyle(fontSize: 11.5)),
          trailing: Text('${l.time.hour.toString().padLeft(2, '0')}:${l.time.minute.toString().padLeft(2, '0')}:${l.time.second.toString().padLeft(2, '0')}',
              style: TextStyle(fontSize: 10, color: cs.onSurfaceVariant)),
        ));
      },
    );
  }
}

class _FrameList extends StatelessWidget {
  const _FrameList();

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final cs = Theme.of(context).colorScheme;
    if (app.rawFrames.isEmpty) {
      return Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.show_chart, size: 44, color: cs.onSurfaceVariant),
        const SizedBox(height: 12),
        const Text('还没有报文', style: TextStyle(fontSize: 14)),
        const Text('每次收发都会留下完整链路帧', style: TextStyle(fontSize: 12)),
      ]));
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 90),
      itemCount: app.rawFrames.length,
      itemBuilder: (_, i) {
        final f = app.rawFrames[i];
        final isSend = f.direction == '发';
        final color = isSend ? cs.primary : AppTheme.success;
        return Card(child: Padding(padding: const EdgeInsets.all(12), child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Container(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(color: color.withOpacity(0.12), borderRadius: BorderRadius.circular(6)),
                child: Text(f.direction, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: color))),
              const SizedBox(width: 8),
              Text(f.label, style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant)),
              const Spacer(),
              Text('${f.time.hour.toString().padLeft(2, '0')}:${f.time.minute.toString().padLeft(2, '0')}:${f.time.second.toString().padLeft(2, '0')}',
                  style: TextStyle(fontSize: 10, color: cs.onSurfaceVariant)),
            ]),
            const SizedBox(height: 8),
            InkWell(
              onLongPress: () {
                Clipboard.setData(ClipboardData(text: f.hex));
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('已复制')));
              },
              child: Text(f.hex, style: const TextStyle(fontFamily: 'monospace', fontSize: 11.5)),
            ),
          ],
        )));
      },
    );
  }
}
