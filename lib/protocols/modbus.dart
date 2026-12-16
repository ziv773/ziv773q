import 'dart:typed_data';

import '../models/meter.dart';
import 'protocol.dart';

/// Modbus RTU 协议实现（用于工业/商业多功能电表）
///
/// 请求帧：从站地址 | 功能码 | 起始地址Hi | 起始地址Lo | 数量Hi | 数量Lo | CRC-Lo | CRC-Hi
/// 响应帧：从站地址 | 功能码 | 字节数 | 数据... | CRC-Lo | CRC-Hi
///
/// CRC16-Modbus：多项式 0xA001（反射），初值 0xFFFF，结果低字节在前
class ModbusProtocol implements MeterProtocol {
  static const int _funcReadHolding = 0x03; // 读保持寄存器
  static const int _funcReadInput = 0x04;   // 读输入寄存器

  @override
  ProtocolType get type => ProtocolType.modbus;

  /// Modbus 数据缩放配置：寄存器值 -> 实际值
  /// 常见电表：电压 = 寄存器值/10 (V)，电流 = /1000 (A)，功率 = /1000 (kW)，电能 = /100 (kWh)
  /// 这里按"读取的寄存器按 32 位无符号整数、再除以 scale"处理
  static const double _defaultScale = 100.0;

  @override
  List<int> buildReadRequest(MeterConfig meter) {
    final slaveId = _parseSlaveId(meter.address);
    return buildReadFrame(
      slaveId: slaveId,
      functionCode: _funcReadHolding,
      startAddress: meter.register,
      quantity: meter.registerCount,
    );
  }

  /// 构造读寄存器帧
  List<int> buildReadFrame({
    required int slaveId,
    required int functionCode,
    required int startAddress,
    required int quantity,
  }) {
    if (slaveId < 1 || slaveId > 247) {
      throw ArgumentError('Modbus 从站地址必须在 1~247 之间，当前: $slaveId');
    }
    if (quantity < 1 || quantity > 125) {
      throw ArgumentError('Modbus 读取数量必须在 1~125 之间，当前: $quantity');
    }

    final frame = <int>[
      slaveId & 0xFF,
      functionCode & 0xFF,
      (startAddress >> 8) & 0xFF,
      startAddress & 0xFF,
      (quantity >> 8) & 0xFF,
      quantity & 0xFF,
    ];
    final crc = crc16(frame);
    frame.add(crc & 0xFF);       // CRC 低字节在前
    frame.add((crc >> 8) & 0xFF);
    return Uint8List.fromList(frame);
  }

  /// 解析从站地址：支持十进制（如 "1"）和十六进制（如 "0x01"）
  static int _parseSlaveId(String address) {
    final cleaned = address.trim();
    if (cleaned.toLowerCase().startsWith('0x')) {
      return int.parse(cleaned.substring(2), radix: 16);
    }
    return int.parse(cleaned);
  }

  @override
  bool isFrameComplete(List<int> buffer) {
    if (buffer.length < 5) return false;
    final byteCount = buffer[2];
    return buffer.length >= byteCount + 5; // 地址+功能码+字节数+数据+CRC(2)
  }

  @override
  ParseResult parseResponse(List<int> response, MeterConfig meter) {
    if (response.length < 5) {
      return ParseResult.failure('Modbus 响应帧过短 (${response.length} 字节)');
    }

    // CRC 校验：最后两字节为 CRC（低字节在前）
    final dataPart = response.sublist(0, response.length - 2);
    final crcReceived = response[response.length - 2] | (response[response.length - 1] << 8);
    final crcCalculated = crc16(dataPart);
    if (crcReceived != crcCalculated) {
      return ParseResult.failure(
        'CRC 校验错误: 期望 ${crcCalculated.toRadixString(16).toUpperCase()}, '
        '实际 ${crcReceived.toRadixString(16).toUpperCase()}',
      );
    }

    final func = response[1];

    // 异常响应：功能码最高位置 1
    if (func & 0x80 != 0) {
      final exCode = response[2];
      return ParseResult.failure('Modbus 异常响应，功能码 0x${func.toRadixString(16)}, 异常码 0x${exCode.toRadixString(16)}: ${_exceptionMessage(exCode)}');
    }

    if (func != _funcReadHolding && func != _funcReadInput) {
      return ParseResult.failure('非预期的功能码: 0x${func.toRadixString(16)}');
    }

    final byteCount = response[2];
    if (response.length < byteCount + 5) {
      return ParseResult.failure('数据域长度不足: 声明 $byteCount 字节');
    }

    final data = response.sublist(3, 3 + byteCount);

    // 解析寄存器：每 2 字节一个寄存器，高字节在前
    final registers = <int>[];
    for (int i = 0; i + 1 < data.length; i += 2) {
      registers.add((data[i] << 8) | data[i + 1]);
    }

    if (registers.isEmpty) {
      return ParseResult.failure('未解析到任何寄存器数据');
    }

    // 若是 2/4 字节组合成 32 位整数（常见于电量寄存器）
    final items = <ReadingItem>[];
    if (registers.length >= 2) {
      final raw32 = (registers[0] << 16) | registers[1];
      final value = raw32 / _defaultScale;
      items.add(ReadingItem(
        code: '4x${meter.register.toString().padLeft(4, '0')}',
        name: '电表读数 (寄存器 ${meter.register})',
        value: value,
        unit: 'kWh',
      ));
    }

    // 同时保留每个原始寄存器值，便于高级用户自行换算
    for (int i = 0; i < registers.length; i++) {
      items.add(ReadingItem(
        code: '4x${(meter.register + i).toString().padLeft(4, '0')}',
        name: '寄存器 ${meter.register + i} 原值',
        value: registers[i].toDouble(),
        unit: '',
      ));
    }

    return ParseResult.success(items);
  }

  /// CRC16-Modbus 计算（多项式 0xA001）
  static int crc16(List<int> data) {
    int crc = 0xFFFF;
    for (final byte in data) {
      crc ^= byte & 0xFF;
      for (int i = 0; i < 8; i++) {
        if ((crc & 0x0001) != 0) {
          crc = (crc >> 1) ^ 0xA001;
        } else {
          crc >>= 1;
        }
      }
    }
    return crc & 0xFFFF;
  }

  static String _exceptionMessage(int code) {
    switch (code) {
      case 0x01:
        return '非法功能码';
      case 0x02:
        return '非法数据地址';
      case 0x03:
        return '非法数据值';
      case 0x04:
        return '从站设备故障';
      case 0x06:
        return '从站设备忙';
      default:
        return '未知异常';
    }
  }
}
