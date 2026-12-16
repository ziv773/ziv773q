import 'package:flutter_test/flutter_test.dart';
import 'package:meter_reader/models/meter.dart';

void main() {
  group('SerialParity 校验位模型', () {
    test('AT 指令参数值正确', () {
      expect(SerialParity.none.atValue, 'NONE');
      expect(SerialParity.even.atValue, 'EVEN');
      expect(SerialParity.odd.atValue, 'ODD');
    });

    test('短标识正确（用于 8N1/8E1/8O1 显示）', () {
      expect(SerialParity.none.short, 'N');
      expect(SerialParity.even.short, 'E');
      expect(SerialParity.odd.short, 'O');
    });

    test('DL/T645 电表默认偶校验，Modbus 可设无校验', () {
      const dlt = MeterConfig(
        id: 'd1',
        name: '国网表',
        protocol: ProtocolType.dlt645,
        baudRate: 2400,
        address: '000000000001',
      );
      expect(dlt.parity, SerialParity.even); // 默认值
    });

    test('校验位可在 JSON 中往返序列化', () {
      const meter = MeterConfig(
        id: 'm1',
        name: '工业表',
        protocol: ProtocolType.modbus,
        baudRate: 9600,
        address: '1',
        parity: SerialParity.none,
      );
      final json = meter.toJson();
      expect(json['parity'], 'none');
      final restored = MeterConfig.fromJson(json);
      expect(restored.parity, SerialParity.none);
    });

    test('旧数据无 parity 字段时兼容为偶校验', () {
      final oldJson = {
        'id': 'old',
        'name': '老电表',
        'protocol': 'dlt645',
        'baudRate': 2400,
        'address': '000000000001',
        'register': 0,
        'registerCount': 2,
      };
      final meter = MeterConfig.fromJson(oldJson);
      expect(meter.parity, SerialParity.even);
    });

    test('copyWith 保留并更新校验位', () {
      const meter = MeterConfig(
        id: 'x',
        name: '表',
        protocol: ProtocolType.dlt645,
        baudRate: 2400,
        address: '000000000001',
      );
      final changed = meter.copyWith(parity: SerialParity.odd);
      expect(changed.parity, SerialParity.odd);
      expect(meter.parity, SerialParity.even); // 原对象不变
    });
  });
}
