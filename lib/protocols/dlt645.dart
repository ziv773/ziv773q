import 'dart:typed_data';

import '../models/meter.dart';
import 'protocol.dart';

/// DL/T645-2007 多功能电能表通信协议实现
///
/// 帧结构（GB/T 和国网规范通用）：
/// FE...FE | 68 | A0..A5(6字节表地址,低字节在前) | 68 | C(控制码) | L(数据长度)
/// | DATA(数据域,每个字节+0x33) | CS(校验和) | 16
///
/// 关键点：
/// 1. 表地址和数据域收发时都要 +/- 0x33
/// 2. CS = 从第一个 68 到数据域结束所有字节的累加和（模 256）
/// 3. 数据以 BCD 码传输，低字节在前
class Dlt645Protocol implements MeterProtocol {
  static const int _frameHead = 0x68;
  static const int _frameTail = 0x16;
  static const int _preamble = 0xFE;
  static const int _offset = 0x33;
  static const int _ctrlRead = 0x11; // 读数据

  @override
  ProtocolType get type => ProtocolType.dlt645;

  /// 常用数据标识（DI3 DI2 DI1 DI0，均为未加 0x33 的原始值）
  static const Map<String, List<int>> dataIds = {
    // 组合有功总电能 (当前)
    'total': [0x00, 0x01, 0x00, 0x00],
    // 尖峰平谷各费率电能
    'peak': [0x00, 0x01, 0x01, 0x00],
    'valley': [0x00, 0x01, 0x02, 0x00],
    'flat': [0x00, 0x01, 0x03, 0x00],
    'sharp': [0x00, 0x01, 0x04, 0x00],
    // 当前总有功功率
    'power': [0x02, 0x01, 0x00, 0x00],
    // 当前 A 相电压
    'voltageA': [0x02, 0x01, 0x01, 0x00],
    // 当前 A 相电流
    'currentA': [0x02, 0x01, 0x02, 0x00],
  };

  /// 数据标识对应的显示名称与单位、BCD 小数位缩放
  static const Map<String, _Meta> _meta = {
    'total': _Meta('当前组合有功总电能', 'kWh', 100),
    'peak': _Meta('尖峰有功电能', 'kWh', 100),
    'valley': _Meta('谷段有功电能', 'kWh', 100),
    'flat': _Meta('平段有功电能', 'kWh', 100),
    'sharp': _Meta('峰段有功电能', 'kWh', 100),
    'power': _Meta('当前总有功功率', 'kW', 1000),
    'voltageA': _Meta('A相电压', 'V', 10),
    'currentA': _Meta('A相电流', 'A', 1000),
  };

  /// 将表号字符串（12位十六进制，高字节在前）转换为 6 字节低字节在前的地址域
  static List<int> _parseAddress(String address) {
    final hex = address.replaceAll(RegExp(r'[^0-9A-Fa-f]'), '');
    if (hex.length != 12) {
      throw ArgumentError('DL/T645 表号必须为 12 位十六进制数字，当前输入: $address');
    }
    final bytes = <int>[];
    for (int i = 0; i < 12; i += 2) {
      bytes.add(int.parse(hex.substring(i, i + 2), radix: 16));
    }
    // 表号书写顺序是高字节在前，帧内要求低字节在前
    return bytes.reversed.toList();
  }

  /// 构造读数据帧
  ///
  /// [address] 12位表号，若为广播地址可用 'AAAAAAAAAAAA'（读取时需表号，通常不用广播读）
  /// [dataFlag] 数据标识键名，见 [dataIds]
  List<int> buildReadFrame(String address, String dataFlag) {
    final di = dataIds[dataFlag];
    if (di == null) {
      throw ArgumentError('未知数据标识: $dataFlag');
    }

    final addr = _parseAddress(address);
    final body = <int>[];

    // 1. 引导码 FE（4字节，唤醒接收）
    body.addAll(List.filled(4, _preamble));

    // 2. 帧起始符 + 地址域(每字节+0x33) + 帧起始符
    body.add(_frameHead);
    body.addAll(addr.map((b) => (b + _offset) & 0xFF));
    body.add(_frameHead);

    // 3. 控制码 C
    body.add(_ctrlRead);

    // 4. 数据长度 L = 4（DI 四个字节）
    body.add(0x04);

    // 5. 数据域：DI0..DI3，每个字节 +0x33（注意 DI 数组存的是 DI3..DI0，需反转）
    final diReversed = di.reversed.toList();
    body.addAll(diReversed.map((b) => (b + _offset) & 0xFF));

    // 6. 校验和 CS：从第一个 68 开始到数据域末尾（不含引导码）
    final start = body.indexWhere((b) => b == _frameHead);
    int cs = 0;
    for (int i = start; i < body.length; i++) {
      cs = (cs + body[i]) & 0xFF;
    }
    body.add(cs);

    // 7. 结束符
    body.add(_frameTail);

    return Uint8List.fromList(body);
  }

  @override
  List<int> buildReadRequest(MeterConfig meter) {
    // 默认读取总电能
    return buildReadFrame(meter.address, 'total');
  }

  /// 批量读取多项数据，返回每个数据标识对应的帧（供调用方逐个发送）
  List<List<int>> buildReadAllFrames(String address) {
    return dataIds.keys.map((key) => buildReadFrame(address, key)).toList();
  }

  @override
  bool isFrameComplete(List<int> buffer) {
    if (buffer.length < 12) return false;
    // 最后一字节为 0x16 表示帧结束
    return buffer.last == _frameTail;
  }

  @override
  ParseResult parseResponse(List<int> response, MeterConfig meter) {
    if (response.isEmpty) {
      return ParseResult.failure('响应数据为空');
    }

    // 去掉引导码 FE
    int start = 0;
    while (start < response.length && response[start] == _preamble) {
      start++;
    }
    final data = response.sublist(start);
    if (data.length < 12) {
      return ParseResult.failure('响应帧过短 (${data.length} 字节)');
    }

    // 校验帧头
    if (data[0] != _frameHead || data[7] != _frameHead) {
      return ParseResult.failure('帧头校验失败，不是有效的 DL/T645 帧');
    }

    // 校验帧尾
    if (data.last != _frameTail) {
      return ParseResult.failure('帧尾校验失败（缺少 0x16）');
    }

    // 校验和范围：从第一个 68 到倒数第二字节（CS）之前
    final csIndex = data.length - 2;
    int cs = 0;
    for (int i = 0; i < csIndex; i++) {
      cs = (cs + data[i]) & 0xFF;
    }
    if (cs != data[csIndex]) {
      return ParseResult.failure('校验和错误: 期望 ${data[csIndex].toRadixString(16)}, 实际 ${cs.toRadixString(16)}');
    }

    final ctrl = data[8];
    // 正常响应控制码为 0x91（读数据应答），异常为 0xD1
    if (ctrl & 0x40 != 0) {
      final err = data.length > 10 ? data[10] - _offset : 0xFF;
      return ParseResult.failure('电表返回异常应答，错误码: $err');
    }

    final length = data[9];
    if (data.length < 10 + length + 2) {
      return ParseResult.failure('数据域长度不足');
    }

    // 数据域：去掉每字节的 0x33
    final rawData = data.sublist(10, 10 + length).map((b) => (b - _offset) & 0xFF).toList();

    // 前 4 字节是数据标识 DI0..DI3（低字节在前）
    if (rawData.length < 4) {
      return ParseResult.failure('数据域缺少数据标识');
    }
    final di = rawData.sublist(0, 4);
    final valueBytes = rawData.sublist(4);

    // 找到对应的数据标识键
    String? flag;
    for (final entry in dataIds.entries) {
      final expected = entry.value.reversed.toList(); // DI0..DI3
      if (_listEquals(di, expected)) {
        flag = entry.key;
        break;
      }
    }

    final flagKey = flag ?? 'unknown';
    final meta = _meta[flagKey] ?? const _Meta('未知数据项', '', 1);

    // BCD 解码：低字节在前
    final bcdValue = bcdToDouble(valueBytes);
    final value = bcdValue / meta.scale;

    final item = ReadingItem(
      code: di.map((b) => b.toRadixString(16).padLeft(2, '0').toUpperCase()).join(''),
      name: meta.name,
      value: value,
      unit: meta.unit,
    );

    return ParseResult.success([item]);
  }

  /// BCD 码转数值（低字节在前）
  /// 例如字节 [0x78, 0x56, 0x34] 表示 3456.78
  static double bcdToDouble(List<int> bytes) {
    final reversed = bytes.reversed.toList();
    final sb = StringBuffer();
    for (final b in reversed) {
      final hi = (b >> 4) & 0x0F;
      final lo = b & 0x0F;
      sb.write(hi.toString());
      sb.write(lo.toString());
    }
    final str = sb.toString();
    if (str.isEmpty) return 0;
    return double.tryParse(str) ?? 0;
  }

  static bool _listEquals(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    for (int i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

class _Meta {
  final String name;
  final String unit;
  final double scale;

  const _Meta(this.name, this.unit, this.scale);
}
