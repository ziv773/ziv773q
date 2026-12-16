import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';

import '../ble/ble_service.dart';
import '../data/repository.dart';
import '../models/meter.dart';
import '../protocols/protocol_factory.dart';

/// 应用全局状态（Provider）
class AppState extends ChangeNotifier {
  final BleService ble = BleService();
  final Repository repo = Repository.instance;

  BleConnectionState _connectionState = BleConnectionState.idle;
  String _statusMessage = '';
  bool _isReading = false;
  List<MeterConfig> _meters = [];
  List<ReadingRecord> _records = [];

  BleConnectionState get connectionState => _connectionState;
  String get statusMessage => _statusMessage;
  bool get isReading => _isReading;
  List<MeterConfig> get meters => _meters;
  List<ReadingRecord> get records => _records;
  bool get isConnected => ble.isConnected;

  Future<void> init() async {
    await repo.init();
    _meters = repo.getAllMeters();
    _records = repo.getAllRecords();
    notifyListeners();
  }

  void _setState(BleConnectionState state, [String message = '']) {
    _connectionState = state;
    _statusMessage = message;
    notifyListeners();
  }

  /// 连接指定蓝牙设备（数熵 ED-N2）
  Future<void> connectTo(BluetoothDevice device) async {
    try {
      _setState(BleConnectionState.connecting, '正在连接数熵 ED-N2...');
      await ble.connect(device);
      _setState(BleConnectionState.connected, '已连接：${device.platformName}');
    } catch (e) {
      _setState(BleConnectionState.error, '连接失败: $e');
    }
  }

  /// 当前连接模块名
  String? get connectedDeviceName => ble.connectedDevice?.platformName;

  Future<void> disconnect() async {
    await ble.disconnect();
    _setState(BleConnectionState.idle, '已断开连接');
  }

  /// 执行一次抄表
  Future<ReadingRecord> readMeter(MeterConfig meter) async {
    if (!ble.isConnected) {
      throw StateError('请先连接数熵 ED-N2 蓝牙模块');
    }

    _isReading = true;
    _statusMessage = '正在配置串口（4字节串口头）...';
    notifyListeners();

    try {
      // 1. 配置数熵 4 字节串口头：数据位 / 波特率 / 校验位 / 停止位
      //    ED-N2 原生支持偶校验，国网表 8E1 不再需要探测 AT 固件
      ble.configureSerial(
        dataBits: meter.dataBits == 7 ? 0x01 : 0x02,
        baud: BleService.baudHeaderValue(meter.baudRate),
        parityHeader: meter.parity.headerValue,
        stopBits: meter.stopBits == 2 ? 0x02 : 0x01,
      );
      final headerDesc = '${meter.dataBits}${meter.parity.short}${meter.stopBits} ${meter.baudRate}bps';
      _statusMessage = '串口已配置：$headerDesc（偶校验由硬件下发）';
      notifyListeners();

      // 2. 构造请求帧
      final protocol = ProtocolFactory.get(meter.protocol);
      final requestFrame = protocol.buildReadRequest(meter);

      _statusMessage = '正在读取数据...';
      notifyListeners();

      // 3. 发送并等待响应
      final response = await ble.request(
        requestFrame,
        isFrameComplete: protocol.isFrameComplete,
        timeout: const Duration(seconds: 5),
      );

      if (response == null || response.isEmpty) {
        throw TimeoutException(
          '未收到电表响应。请检查：①A/B 接线是否接反；②表号是否正确；'
          '③波特率/校验位是否与电表一致（国网表多为 2400bps 8E1）；④电表是否上电。',
        );
      }

      // 4. 解析
      final result = protocol.parseResponse(response, meter);
      final now = DateTime.now();
      final record = ReadingRecord(
        id: now.microsecondsSinceEpoch.toString(),
        meterId: meter.id,
        meterName: meter.name,
        timestamp: now,
        items: result.items,
        success: result.ok,
        error: result.ok ? null : result.message,
      );

      await repo.saveRecord(record);
      _records = repo.getAllRecords();
      _statusMessage = result.ok ? '抄表成功' : result.message;
      notifyListeners();

      return record;
    } finally {
      _isReading = false;
      notifyListeners();
    }
  }

  Future<void> saveMeter(MeterConfig meter) async {
    final toSave = meter.id.isEmpty
        ? MeterConfig(
            id: DateTime.now().microsecondsSinceEpoch.toString(),
            name: meter.name,
            protocol: meter.protocol,
            baudRate: meter.baudRate,
            address: meter.address,
            register: meter.register,
            registerCount: meter.registerCount,
            parity: meter.parity,
            dataBits: meter.dataBits,
            stopBits: meter.stopBits,
          )
        : meter;
    await repo.saveMeter(toSave);
    _meters = repo.getAllMeters();
    notifyListeners();
  }

  Future<void> deleteMeter(String id) async {
    await repo.deleteMeter(id);
    _meters = repo.getAllMeters();
    notifyListeners();
  }

  Future<void> deleteRecord(String id) async {
    await repo.deleteRecord(id);
    _records = repo.getAllRecords();
    notifyListeners();
  }

  Future<void> clearRecords() async {
    await repo.clearRecords();
    _records = [];
    notifyListeners();
  }

  @override
  void dispose() {
    ble.dispose();
    super.dispose();
  }
}
