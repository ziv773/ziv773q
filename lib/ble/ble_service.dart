import 'dart:async';

import 'package:flutter_blue_plus/flutter_blue_plus.dart';

/// 数熵 ED-N2-RS485 蓝牙转 RS485 模块的连接状态
enum BleConnectionState { idle, scanning, connecting, connected, disconnecting, error }

/// BLE 通信服务（适配数熵 ED-N2-RS485）
///
/// 数熵 ED / EB 系列模块的关键 UUID（出厂 16 位 UUID）：
///   Service UUID:        FFF0  数据传输服务
///   Receive Character:   FFF1  模块 -> 手机（notify），电表返回的数据从这里来
///   Send Character:      FFF2  手机 -> 模块（write），我们发的协议帧写这里
///
/// 串口参数配置方式与亿佰特模块不同——**不用 AT 指令**，而是在每帧透传数据前
/// 加 4 字节串口头，模块自动解析并配置 RS485 总线参数：
///   ┌────────┬────────┬────────┬────────┬──────────────┐
///   │ 数据位 │ 波特率 │ 校验位 │ 停止位 │  协议原始数据 │
///   │ 1字节  │ 1字节  │ 1字节  │ 1字节  │   N字节       │
///   └────────┴────────┴────────┴────────┴──────────────┘
///   数据位：01=7位 02=8位
///   波特率：01=1200 … 04=9600 02=2400 … 08=115200
///   校验位：01=无 02=奇 03=偶
///   停止位：01=1位 02=2位
/// 例：2400bps 8E1 读表 → 02 02 03 01 + <645/698帧>
///
/// 数据流：
///   手机 write(FFF2: 串口头+帧) -> 模块配参 -> RS485 -> 电表
///   电表 -> RS485 -> 模块 -> notify(FFF1) -> 手机
class BleService {
  static const String serviceUuid = '0000fff0-0000-1000-8000-00805f9b34fb';
  static const String notifyCharUuid = '0000fff1-0000-1000-8000-00805f9b34fb';
  static const String writeCharUuid = '0000fff2-0000-1000-8000-00805f9b34fb';

  BluetoothDevice? _device;
  BluetoothCharacteristic? _writeChar;
  BluetoothCharacteristic? _notifyChar;

  final StreamController<List<int>> _responseController = StreamController.broadcast();
  StreamSubscription? _notifySub;

  /// 当前 4 字节串口头，由 [configureSerial] 设置，每次 [sendFrame] 自动前置
  List<int> _serialHeader = const [0x02, 0x02, 0x03, 0x01]; // 默认 8E1 / 2400

  Stream<List<int>> get responses => _responseController.stream;

  BluetoothDevice? get connectedDevice => _device;
  bool get isConnected => _device?.isConnected ?? false;

  /// 扫描附近的数熵 ED-N2 模块（名称通常含「数熵」「ED」「N2」）
  /// 不硬限制关键词——数熵不同固件广播名可能是「数熵ED-N2-RS485」「ED-N2」等
  Stream<List<ScanResult>> scan() {
    FlutterBluePlus.startScan(timeout: const Duration(seconds: 8));
    return FlutterBluePlus.scanResults.map(
      (results) => results.where((r) => _looksLikeShuShang(r)).toList(),
    );
  }

  bool _looksLikeShuShang(ScanResult r) {
    final name = r.device.platformName.trim();
    if (name.isEmpty) return false;
    final upper = name.toUpperCase();
    // 优先匹配数熵命名；宽泛匹配 ED-N2 / EDN2 / 数熵
    return upper.contains('数熵') ||
        upper.contains('ED-N2') ||
        upper.contains('EDN2') ||
        upper.contains('SLINK') ||
        (upper.contains('ED') && upper.contains('N2'));
  }

  Future<void> stopScan() async {
    await FlutterBluePlus.stopScan();
  }

  /// 连接设备并发现服务、订阅特征
  Future<void> connect(BluetoothDevice device) async {
    _device = device;
    await device.connect(autoConnect: false);

    final services = await device.discoverServices();
    for (final service in services) {
      if (service.uuid.toString().toLowerCase() == serviceUuid) {
        for (final c in service.characteristics) {
          final uuid = c.uuid.toString().toLowerCase();
          if (uuid == notifyCharUuid) {
            _notifyChar = c;
          } else if (uuid == writeCharUuid) {
            _writeChar = c;
          }
        }
      }
    }

    // 兜底：部分固件写入/读取特征号对调，按属性动态识别
    if (serviceUuidFound(services)) {
      for (final service in services) {
        final su = service.uuid.toString().toLowerCase();
        if (su != serviceUuid) continue;
        for (final c in service.characteristics) {
          if (c.properties.write && _writeChar == null) _writeChar = c;
          if ((c.properties.notify || c.properties.indicate) && _notifyChar == null) _notifyChar = c;
        }
      }
    }

    if (_writeChar == null || _notifyChar == null) {
      await disconnect();
      throw StateError('未找到数熵 ED-N2 的 FFF0 服务特征，请确认设备型号');
    }

    await _notifyChar!.setNotifyValue(true);
    _notifySub?.cancel();
    _notifySub = _notifyChar!.lastValueStream.listen((data) {
      if (data.isNotEmpty) _responseController.add(List<int>.from(data));
    });
  }

  bool serviceUuidFound(List<BluetoothService> services) =>
      services.any((s) => s.uuid.toString().toLowerCase() == serviceUuid);

  Future<void> disconnect() async {
    await _notifySub?.cancel();
    _notifySub = null;
    _writeChar = null;
    _notifyChar = null;
    if (_device != null) {
      await _device!.disconnect();
      _device = null;
    }
  }

  /// 配置数熵 4 字节串口头（发给模块的每帧数据都会带上它）
  void configureSerial({
    required int dataBits,
    required int baud,
    required int parityHeader,
    required int stopBits,
  }) {
    _serialHeader = [dataBits, baud, parityHeader, stopBits];
  }

  /// 将波特率映射到数熵串口头的取值
  /// 数熵仅支持 1200~115200 共 8 档，超出范围回退 2400(0x02)
  static int baudHeaderValue(int baud) {
    const map = <int, int>{
      1200: 0x01,
      2400: 0x02,
      4800: 0x03,
      9600: 0x04,
      19200: 0x05,
      38400: 0x06,
      57600: 0x07,
      115200: 0x08,
    };
    return map[baud] ?? 0x02;
  }

  /// 向 RS485 透传：自动前置 4 字节串口头 + 协议帧，按 MTU 20 字节分包
  /// 串口头只在首包携带，模块据此配置总线参数后转发协议数据
  Future<void> sendFrame(List<int> bytes) async {
    if (_writeChar == null) {
      throw StateError('未连接或未找到写入通道');
    }
    final payload = <int>[..._serialHeader, ...bytes];
    const chunkSize = 20;
    for (int i = 0; i < payload.length; i += chunkSize) {
      final end = (i + chunkSize < payload.length) ? i + chunkSize : payload.length;
      await _writeChar!.write(payload.sublist(i, end), withoutResponse: false);
    }
  }

  /// 发送协议帧并等待响应（带超时）
  Future<List<int>?> request(
    List<int> frame, {
    required bool Function(List<int> buffer) isFrameComplete,
    Duration timeout = const Duration(seconds: 5),
  }) async {
    final buffer = <int>[];
    final completer = Completer<List<int>?>();
    late StreamSubscription sub;
    final timer = Timer(timeout, () {
      if (!completer.isCompleted) completer.complete(null);
      sub.cancel();
    });

    sub = responses.listen((chunk) {
      buffer.addAll(chunk);
      if (isFrameComplete(buffer) && !completer.isCompleted) {
        completer.complete(List<int>.from(buffer));
        timer.cancel();
        sub.cancel();
      }
    });

    await sendFrame(frame);
    return completer.future;
  }

  void dispose() {
    _notifySub?.cancel();
    _responseController.close();
  }
}
