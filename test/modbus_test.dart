import 'package:flutter_test/flutter_test.dart';
import 'package:meter_reader/models/meter.dart';
import 'package:meter_reader/protocols/modbus.dart';

void main() {
  group('Modbus CRC16', () {
    test('标准测试向量 01 03 00 00 00 0A -> 0xCDC5', () {
      final crc = ModbusProtocol.crc16([0x01, 0x03, 0x00, 0x00, 0x00, 0x0A]);
      expect(crc, equals(0xCDC5));
    });

    test('空数据 CRC 为 0xFFFF', () {
      expect(ModbusProtocol.crc16([]), equals(0xFFFF));
    });
  });

  group('Modbus 组帧', () {
    final protocol = ModbusProtocol();

    test('读保持寄存器帧 - 标准向量', () {
      final frame = protocol.buildReadFrame(
        slaveId: 1,
        functionCode: 0x03,
        startAddress: 0,
        quantity: 10,
      );
      final hex = frame.map((b) => b.toRadixString(16).toUpperCase().padLeft(2, '0')).join(' ');
      // CRC 0xCDC5，低字节在前 -> C5 CD
      expect(hex, equals('01 03 00 00 00 0A C5 CD'));
    });

    test('非法从站地址被拒绝', () {
      expect(
        () => protocol.buildReadFrame(
          slaveId: 0,
          functionCode: 0x03,
          startAddress: 0,
          quantity: 2,
        ),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('十六进制从站地址解析', () {
      const meter = MeterConfig(
        id: 'm1',
        name: '工业表',
        protocol: ProtocolType.modbus,
        baudRate: 9600,
        address: '0x01',
        register: 0,
        registerCount: 2,
      );
      final frame = protocol.buildReadRequest(meter);
      expect(frame[0], equals(1));
      expect(frame[1], equals(0x03));
    });
  });

  group('Modbus 解析', () {
    final protocol = ModbusProtocol();
    const meter = MeterConfig(
      id: 'm1',
      name: '工业表',
      protocol: ProtocolType.modbus,
      baudRate: 9600,
      address: '1',
      register: 0,
      registerCount: 2,
    );

    test('正确解析 12345 -> 123.45 kWh', () {
      final response = [0x01, 0x03, 0x04, 0x00, 0x00, 0x30, 0x39, 0x2E, 0x21];
      final result = protocol.parseResponse(response, meter);
      expect(result.ok, isTrue, reason: result.message);
      final totalItem = result.items.firstWhere((i) => i.unit == 'kWh');
      expect(totalItem.value, closeTo(123.45, 0.001));
    });

    test('CRC 错误被拒绝', () {
      final response = [0x01, 0x03, 0x04, 0x00, 0x00, 0x30, 0x39, 0x00, 0x00];
      final result = protocol.parseResponse(response, meter);
      expect(result.ok, isFalse);
      expect(result.message, contains('CRC'));
    });

    test('异常响应被识别', () {
      final body = [0x01, 0x83, 0x02];
      final crc = ModbusProtocol.crc16(body);
      final response = [...body, crc & 0xFF, (crc >> 8) & 0xFF];
      final result = protocol.parseResponse(response, meter);
      expect(result.ok, isFalse);
      expect(result.message, contains('异常'));
      expect(result.message, contains('非法数据地址'));
    });
  });
}
