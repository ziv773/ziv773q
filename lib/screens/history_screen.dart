import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../providers/app_state.dart';

class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('抄表历史'),
        centerTitle: true,
        actions: [
          Consumer<AppState>(
            builder: (context, app, _) => app.records.isEmpty
                ? const SizedBox.shrink()
                : IconButton(
                    icon: const Icon(Icons.delete_sweep_outlined),
                    tooltip: '清空历史',
                    onPressed: () => _confirmClear(context, app),
                  ),
          ),
        ],
      ),
      body: Consumer<AppState>(
        builder: (context, app, _) {
          if (app.records.isEmpty) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.history, size: 72, color: Colors.grey.shade300),
                  const SizedBox(height: 16),
                  const Text('暂无抄表记录'),
                ],
              ),
            );
          }
          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: app.records.length,
            itemBuilder: (context, index) {
              final record = app.records[index];
              return Card(
                child: ExpansionTile(
                  leading: Icon(
                    record.success ? Icons.check_circle : Icons.error_outline,
                    color: record.success ? Colors.green : Colors.red,
                  ),
                  title: Text(record.meterName),
                  subtitle: Text(DateFormat('yyyy-MM-dd HH:mm:ss').format(record.timestamp)),
                  children: [
                    if (!record.success)
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(record.error ?? '未知错误', style: const TextStyle(color: Colors.red)),
                      )
                    else
                      ...record.items.map(
                        (item) => ListTile(
                          title: Text(item.name),
                          trailing: Text(
                            '${item.value.toStringAsFixed(2)} ${item.unit}',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                    ListTile(
                      leading: const Icon(Icons.delete_outline, color: Colors.red),
                      title: const Text('删除此记录', style: TextStyle(color: Colors.red)),
                      onTap: () => app.deleteRecord(record.id),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }

  void _confirmClear(BuildContext context, AppState app) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('清空历史'),
        content: const Text('确定要清空全部抄表记录吗？此操作不可撤销。'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
          TextButton(
            onPressed: () {
              app.clearRecords();
              Navigator.pop(ctx);
            },
            child: const Text('清空', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }
}
