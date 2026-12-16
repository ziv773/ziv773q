import 'dart:async';

import 'package:flutter_blue_plus/flutter_blue_plus.dart';

/// 蓝牙连接状态
enum BleConnectionState { idle, scanning, connecting, connected, disconnecting, error }

/// BLE 通信服务（适配数熵 ED-N2-RS485，同时兼容亿佰特 FFF0 / Nordic NUS）
///
/// 数熵 ED / EB 系列模块 UUID：
///   Service FFF0 · Receive FFF1(notify) · Send FFF2(write)
///   串口参数不用 AT 指令，而是在每帧透传数据前加 4 字节串口头：
///   [数据位][波特率][校验位][停止位]  校验位 01=无 02=奇 03=偶
///
/// 亿佰特 EWD104-BT57：FFF0 服务，FFF1=notify，FFF2=write，FFF3=AT 配置通道。
/// Nordic UART（JDY/HC）：6E400002=write，6E400003=notify。
/// 都认不出来时退回"第一个可写 + 第一个可通知"的通用策略。
class BleService {
  static const String serviceUuid = '0000fff0-0000-1000-8000-00805f9b34fb';
  static const String notifyCharUuid = '0000fff1-0000-1000-8000-00805f9b34fb';
  static const String writeCharUuid = '0000fff2-0000-1000-8000-00805f9b34fb';
  static const String configCharUuid = '0000fff3-0000-1000-8000-00805f9b34fb';
  static const String nusServiceUuid = '6e400001-b5a3-f393-e0a9-e50e24dcca9e';
  static const String nusWriteUuid = '6e400002-b5a3-f393-e0a9-e50e24dcca9e';
  static const String nusNotifyUuid = '6e400003-b5a3-f393-e0a9-e50e24dcca9e';

  BluetoothDevice? _device;
  BluetoothCharacteristic? _writeChar;
  BluetoothCharacteristic? _notifyChar;
  BluetoothCharacteristic? _configChar;

  final StreamController<List<int>> _responseController = StreamController.broadcast();
  StreamSubscription? _notifySub;
  StreamSubscription? _configSub;

  /// 4 字节串口头，sendFrame 自动前置；调试台裸发可选择不带
  List<int> _serialHeader = const [0x02, 0x02, 0x03, 0x01];

  Stream<List<int>> get responses => _responseController.stream;

  BluetoothDevice? get connectedDevice => _device;
  bool get isConnected => _device?.isConnected ?? false;
  bool get hasConfigChannel => _configChar != null;
  String get adapterName => _adapterName;
  String _adapterName = '';

  /// 调试台：原始字节收发
  bool monitorOn = true;
  bool configAuthorized = false;
  int txBytes = 0;
  int rxBytes = 0;
  final List<Map<String, dynamic>> monitor = [];
  static const int _maxMonitor = 300;

  /// 扫描（返回全部设备，UI 自行过滤/展示）
  Stream<List<ScanResult>> scan() {
    FlutterBluePlus.startScan(timeout: const Duration(seconds: 10));
    return FlutterBluePlus.scanResults;
  }

  Future<void> stopScan() async => FlutterBluePlus.stopScan();

  /// 连接并发现服务、订阅特征
  Future<void> connect(BluetoothDevice device) async {
    _device = device;
    await device.connect(autoConnect: false, timeout: const Duration(seconds: 12));

    final services = await device.discoverServices();
    final candidates = <BluetoothService, List<BluetoothCharacteristic>>{};
    for (final s in services) {
      candidates[s] = s.characteristics;
    }

    // 1. FFF0（亿佰特 / 数熵）
    final fff0 = candidates.keys.where(
        (s) => s.uuid.toString().toLowerCase() == serviceUuid);
    if (fff0.isNotEmpty) {
      final svc = fff0.first;
      final chars = candidates[svc]!;
      BluetoothCharacteristic? byUuid(String u) {
        for (final c in chars) {
          if (c.uuid.toString().toLowerCase() == u) return c;
        }
        return null;
      }
      BluetoothCharacteristic? firstNotify() {
        for (final c in chars) {
          if (c.properties.notify || c.properties.indicate) return c;
        }
        return null;
      }
      BluetoothCharacteristic? firstWrite() {
        for (final c in chars) {
          if (c.properties.write || c.properties.writeWithoutResponse) return c;
        }
        return null;
      }
      _notifyChar = byUuid(notifyCharUuid) ?? firstNotify();
      _writeChar = byUuid(writeCharUuid) ?? firstWrite();
      if (chars.any((c) => c.uuid.toString().toLowerCase() == configCharUuid)) {
        _configChar = byUuid(configCharUuid);
      }
      _adapterName = _configChar != null ? '亿佰特 EWD104-BT57' : '数熵 ED-N2 / FFF0 透传';
    }
    // 2. Nordic UART
    else {
      final nus = candidates.keys.where(
          (s) => s.uuid.toString().toLowerCase() == nusServiceUuid);
      if (nus.isNotEmpty) {
        final chars = candidates[nus.first]!;
        BluetoothCharacteristic? byUuid(String u) {
          for (final c in chars) {
            if (c.uuid.toString().toLowerCase() == u) return c;
          }
          return null;
        }
        BluetoothCharacteristic? firstOf({required bool write}) {
          for (final c in chars) {
            if (write
                ? (c.properties.write || c.properties.writeWithoutResponse)
                : (c.properties.notify || c.properties.indicate)) return c;
          }
          return null;
        }
        _writeChar = byUuid(nusWriteUuid) ?? firstOf(write: true);
        _notifyChar = byUuid(nusNotifyUuid) ?? firstOf(write: false);
        _adapterName = 'Nordic UART（JDY / HC 系列）';
      } else {
        // 3. 通用兜底
        for (final s in servicesOf(candidates)) {
          for (final c in candidates[s]!) {
            if ((c.properties.write || c.properties.writeWithoutResponse) && _writeChar == null) _writeChar = c;
            if ((c.properties.notify || c.properties.indicate) && _notifyChar == null) _notifyChar = c;
          }
        }
        _adapterName = '通用 BLE 透传';
      }
    }

    if (_writeChar == null || _notifyChar == null) {
      await disconnect();
      throw StateError('未找到可写 + 可通知的串口特征，请确认是 BLE 转 485 适配器');
    }

    await _notifyChar!.setNotifyValue(true);
    if (_configChar != null) await _configChar!.setNotifyValue(true);
    _notifySub?.cancel();
    _notifySub = _notifyChar!.lastValueStream.listen((data) {
      if (data.isEmpty) return;
      final bytes = List<int>.from(data);
      rxBytes += bytes.length;
      if (monitorOn) _addMonitor('收', bytes);
      _responseController.add(bytes);
    });
    // 配置通道（FFF3）的 notify 也并入 responses，供 AT 应答收集
    if (_configChar != null) {
      _configSub?.cancel();
      _configSub = _configChar!.lastValueStream.listen((data) {
        if (data.isNotEmpty) _responseController.add(List<int>.from(data));
      });
    }
    configAuthorized = false;
  }

  Iterable<BluetoothService> servicesOf(Map<BluetoothService, List<BluetoothCharacteristic>> m) => m.keys;

  Future<void> disconnect() async {
    await _notifySub?.cancel();
    _notifySub = null;
    await _configSub?.cancel();
    _configSub = null;
    _writeChar = null;
    _notifyChar = null;
    _configChar = null;
    configAuthorized = false;
    _adapterName = '';
    if (_device != null) {
      await _device!.disconnect();
      _device = null;
    }
  }

  void configureSerial({
    required int dataBits,
    required int baud,
    required int parityHeader,
    required int stopBits,
  }) {
    _serialHeader = [dataBits, baud, parityHeader, stopBits];
  }

  static int baudHeaderValue(int baud) {
    const map = <int, int>{
      1200: 0x01, 2400: 0x02, 4800: 0x03, 9600: 0x04,
      19200: 0x05, 38400: 0x06, 57600: 0x07, 115200: 0x08,
    };
    return map[baud] ?? 0x02;
  }

  Future<void> _writeChunked(List<int> payload) async {
    if (_writeChar == null) throw StateError('未连接或未找到写入通道');
    const chunkSize = 20;
    for (int i = 0; i < payload.length; i += chunkSize) {
      final end = (i + chunkSize < payload.length) ? i + chunkSize : payload.length;
      final chunk = payload.sublist(i, end);
      await _writeChar!.write(chunk, withoutResponse: false);
      txBytes += chunk.length;
    }
  }

  /// 业务透传：自动前置串口头
  Future<void> sendFrame(List<int> bytes) async {
    await _writeChunked([..._serialHeader, ...bytes]);
    if (monitorOn) _addMonitor('发', bytes, note: '业务帧');
  }

  /// 调试台裸发：不带串口头，可指定通道
  Future<void> sendRawBytes(List<int> bytes, {bool useConfigChannel = false}) async {
    final ch = useConfigChannel ? _configChar : _writeChar;
    if (ch == null) throw StateError(useConfigChannel ? '该适配器没有独立 AT 配置通道' : '未连接写入通道');
    const chunkSize = 20;
    for (int i = 0; i < bytes.length; i += chunkSize) {
      final end = (i + chunkSize < bytes.length) ? i + chunkSize : bytes.length;
      final chunk = bytes.sublist(i, end);
      await ch.write(chunk, withoutResponse: false);
      txBytes += chunk.length;
    }
    if (monitorOn) _addMonitor('发', bytes, note: useConfigChannel ? 'AT通道' : '裸发');
  }

  /// AT 指令（数据通道补 \r\n；配置通道不加换行）
  Future<String> sendAT(String command, {bool configChannel = false}) async {
    final body = configChannel
        ? command
        : (command.endsWith('\r\n') ? command : command + '\r\n');
    final ch = configChannel ? _configChar : _writeChar;
    if (ch == null) throw StateError('AT 通道不可用');
    final buffer = <int>[];
    final done = Completer<String>();
    // 用 responses 流收集（配置通道的 notify 也在 connect 时并入该流）
    final sub = responses.listen((data) => buffer.addAll(data));
    final timer = Timer(const Duration(milliseconds: 1200), () {
      if (!done.isCompleted) done.complete(_decodeAT(buffer));
    });
    await ch.write(body.codeUnits, withoutResponse: false);
    txBytes += body.length;
    final result = await done.future;
    timer.cancel();
    await sub.cancel();
    return result;
  }

  /// 亿佰特认证：AT+AUTH=密码（大写，单次连接有效）
  Future<String> authorizeConfig(String password) async {
    final reply = await sendAT('AT+AUTH=${password.toUpperCase()}', configChannel: true);
    if (reply.toUpperCase().contains('+OK') || reply.toUpperCase().contains('+0K')) {
      configAuthorized = true;
    } else if (reply.toUpperCase().contains('ERR')) {
      configAuthorized = false;
    }
    return reply;
  }

  static String _decodeAT(List<int> bytes) => String.fromCharCodes(bytes)
      .replaceAll('\r', ' ').replaceAll('\n', ' ').trim();

  void _addMonitor(String dir, List<int> bytes, {String note = ''}) {
    final hex = bytes.map((e) => e.toRadixString(16).padLeft(2, '0').toUpperCase()).join(' ');
    monitor.add({'dir': dir, 'hex': hex, 'note': note, 'time': DateTime.now()});
    if (monitor.length > _maxMonitor) monitor.removeAt(0);
  }

  void clearMonitor() {
    monitor.clear();
    txBytes = 0;
    rxBytes = 0;
  }

  /// 请求-响应：发送业务帧并等待完整帧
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
    _configSub?.cancel();
    _responseController.close();
  }
}
