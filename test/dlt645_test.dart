import 'package:flutter_test/flutter_test.dart';
import 'package:meter_reader/models/meter.dart';
import 'package:meter_reader/protocols/dlt645.dart';

void main() {
  group('DL/T645-2007 组帧', () {
    final protocol = Dlt645Protocol();

    test('读总电能帧 - 标准向量', () {
      final frame = protocol.buildReadFrame('000000000001', 'total');
      final hex = frame.map((b) => b.toRadixString(16).toUpperCase().padLeft(2, '0')).join(' ');
      // 期望（由独立脚本计算）：FE FE FE FE 68 34 33 33 33 33 33 68 11 04 33 33 34 33 E5 16
      expect(hex, equals('FE FE FE FE 68 34 33 33 33 33 33 68 11 04 33 33 34 33 E5 16'));
    });

    test('引导码为4个FE', () {
      final frame = protocol.buildReadFrame('000000000001', 'total');
      expect(frame.sublist(0, 4), equals([0xFE, 0xFE, 0xFE, 0xFE]));
      expect(frame.last, equals(0x16));
    });

    test('非法表号长度抛出异常', () {
      expect(
        () => protocol.buildReadFrame('123', 'total'),
        throwsA(isA<ArgumentError>()),
      );
    });
  });

  group('DL/T645-2007 解析', () {
    final protocol = Dlt645Protocol();
    const meter = MeterConfig(
      id: 't1',
      name: '测试表',
      protocol: ProtocolType.dlt645,
      baudRate: 2400,
      address: '000000000001',
    );

    test('正确解析总电能 123.45 kWh', () {
      // 期望由独立脚本生成，代表 123.45 kWh
      final response = [
        0x68, 0x34, 0x33, 0x33, 0x33, 0x33, 0x33, 0x68, 0x91, 0x08,
        0x33, 0x33, 0x34, 0x33, 0x78, 0x56, 0x34, 0x33, 0x9E, 0x16,
      ];
      final result = protocol.parseResponse(response, meter);
      expect(result.ok, isTrue, reason: result.message);
      expect(result.items, hasLength(1));
      expect(result.items.first.value, closeTo(123.45, 0.001));
      expect(result.items.first.unit, equals('kWh'));
    });

    test('校验和错误被拒绝', () {
      final response = [
        0x68, 0x34, 0x33, 0x33, 0x33, 0x33, 0x33, 0x68, 0x91, 0x08,
        0x33, 0x33, 0x34, 0x33, 0x78, 0x56, 0x34, 0x33, 0x00, 0x16, // CS 被改为 0
      ];
      final result = protocol.parseResponse(response, meter);
      expect(result.ok, isFalse);
      expect(result.message, contains('校验和'));
    });

    test('异常应答（D1）被识别', () {
      // 控制码改为 0xD1，CS 需要重新计算
      final body = [
        0x68, 0x34, 0x33, 0x33, 0x33, 0x33, 0x33, 0x68, 0xD1, 0x01, 0x33,
      ];
      final cs = body.reduce((a, b) => a + b) & 0xFF;
      final response = [...body, cs, 0x16];
      final result = protocol.parseResponse(response, meter);
      expect(result.ok, isFalse);
      expect(result.message, contains('异常'));
    });

    test('帧尾缺失被拒绝', () {
      final response = [
        0x68, 0x34, 0x33, 0x33, 0x33, 0x33, 0x33, 0x68, 0x91, 0x08,
        0x33, 0x33, 0x34, 0x33, 0x78, 0x56, 0x34, 0x33, 0x9E,
      ];
      final result = protocol.parseResponse(response, meter);
      expect(result.ok, isFalse);
      expect(result.message, contains('帧尾'));
    });
  });

  group('BCD 转换', () {
    test('低字节在前 BCD 转换', () {
      // [0x78,0x56,0x34] 低字节在前 -> "345678"（缩放由 scale 处理）
      expect(Dlt645Protocol.bcdToDouble([0x78, 0x56, 0x34]), closeTo(345678.0, 0.001));
      expect(Dlt645Protocol.bcdToDouble([0x45, 0x23, 0x01, 0x00]), closeTo(12345.0, 0.001));
    });
  });
}
