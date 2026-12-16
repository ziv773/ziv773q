import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/app_state.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('设置与帮助'), centerTitle: true),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _buildSectionTitle('硬件连接'),
          Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('模块型号：数熵 ED-N2-RS485', style: TextStyle(fontWeight: FontWeight.bold)),
                  SizedBox(height: 8),
                  Text('BLE 转 RS485 · 内置锂电池 · 二次开发开放'),
                  SizedBox(height: 12),
                  Text('接线方法：', style: TextStyle(fontWeight: FontWeight.bold)),
                  SizedBox(height: 4),
                  Text('模块 A 接电表 A，模块 B 接电表 B（接反不通可对调）'),
                  Text('长按白色按键开机，蓝牙灯常亮即就绪'),
                  SizedBox(height: 12),
                  Text('BLE UUID：', style: TextStyle(fontWeight: FontWeight.bold)),
                  Text('服务 FFF0 · 接收(Notify) FFF1 · 发送(Write) FFF2'),
                  SizedBox(height: 4),
                  Text('首次配对 PIN：000000', style: TextStyle(color: Color(0xFF9E9E9E))),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          _buildSectionTitle('规约说明'),
          Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('DL/T645-2007', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF2196F3))),
                  Text('国网/南网智能电表，默认 2400bps，需填 12 位表号。'),
                  Text('支持读取：总电能、峰谷平、电压、电流、功率等。'),
                  SizedBox(height: 12),
                  Text('DL/T698.45-2017', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF4CAF50))),
                  Text('国网新国标电表，默认 2400bps，填表号（可变长）。'),
                  Text('采用 OAD 寻址 + 两级 FCS 校验，自动读总/尖/峰/平/谷电能。'),
                  Text('注：该规约常需安全认证，部分电表返回加密帧，届时 App 会提示。'),
                  SizedBox(height: 12),
                  Text('Modbus RTU', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFFFF9800))),
                  Text('工业/商业电表，默认 9600bps，需填从站地址与寄存器。'),
                  Text('读数 = 寄存器32位值 / 100，可在代码中调整比例。'),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          _buildSectionTitle('串口参数配置（4 字节串口头）'),
          Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('数熵 ED-N2 如何配串口？', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF4CAF50))),
                  SizedBox(height: 8),
                  Text('ED-N2 不用 AT 指令，而是在每帧透传数据前加 4 字节串口头，'
                      '模块自动解析并配置 RS485 总线参数（数据位/波特率/校验位/停止位）。'),
                  SizedBox(height: 10),
                  Text('4 字节串口头定义：', style: TextStyle(fontWeight: FontWeight.bold)),
                  Text('第1字节 数据位：01=7位，02=8位\n'
                      '第2字节 波特率：01=1200 … 02=2400 … 04=9600 … 08=115200\n'
                      '第3字节 校验位：01=无，02=奇，03=偶\n'
                      '第4字节 停止位：01=1位，02=2位'),
                  SizedBox(height: 10),
                  Text('国网 8E1（2400bps）串口头 = 02 02 03 01',
                      style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF4CAF50))),
                  SizedBox(height: 10),
                  Text('为什么这样更好？', style: TextStyle(fontWeight: FontWeight.bold)),
                  Text('DL/T645、DL/T698 国网电表几乎都要求偶校验(8E1)。之前亿佰特模块固件多为8N1'
                      '且无改校验位指令，抄不到数。ED-N2 原生支持偶校验，由硬件直接下发，'
                      'App 无需再猜固件能力。'),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          _buildSectionTitle('常见问题'),
          Card(
            child: Column(
              children: [
                ListTile(title: Text('扫描不到设备？'), subtitle: Text('长按模块白色按键开机，蓝牙灯常亮；首次配对 PIN 000000；靠近手机。')),
                Divider(height: 1),
                ListTile(title: Text('连接上但读不到数？'), subtitle: Text('依次检查：A/B 接线是否接反、表号是否正确、波特率与校验位是否与电表一致（国网表多为 2400bps 8E1）。')),
                Divider(height: 1),
                ListTile(title: Text('如何确认偶校验已生效？'), subtitle: Text('抄表页连接卡片会显示 E 校验（硬件下发），串口头第3字节为 03。')),
                Divider(height: 1),
                ListTile(title: Text('返回校验和错误？'), subtitle: Text('可能是波特率不匹配或接线干扰，请核对后重试。')),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _buildSectionTitle('数据管理'),
          Card(
            child: ListTile(
              leading: const Icon(Icons.delete_forever, color: Color(0xFFF44336)),
              title: const Text('清空全部抄表记录'),
              onTap: () => _confirmClear(context),
            ),
          ),
          const SizedBox(height: 24),
          const Center(
            child: Text('蓝牙抄表助手 v1.2.0 · 数熵 ED-N2 版', style: TextStyle(color: Color(0xFF9E9E9E), fontSize: 12)),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, left: 4),
      child: Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Color(0xFF607D8B))),
    );
  }

  void _confirmClear(BuildContext context) {
    final app = context.read<AppState>();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('清空记录'),
        content: const Text('确定清空全部抄表记录吗？'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
          TextButton(
            onPressed: () {
              app.clearRecords();
              Navigator.pop(ctx);
            },
            child: const Text('清空', style: TextStyle(color: Color(0xFFF44336))),
          ),
        ],
      ),
    );
  }
}
