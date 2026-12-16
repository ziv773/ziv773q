import 'package:flutter_test/flutter_test.dart';
import 'package:meter_reader/ble/ble_service.dart';
import 'package:meter_reader/models/meter.dart';

void main() {
  group('数熵 ED-N2 4 字节串口头', () {
    test('校验位 header 取值：无=01 偶=03 奇=02', () {
      expect(SerialParity.none.headerValue, 0x01);
      expect(SerialParity.even.headerValue, 0x03);
      expect(SerialParity.odd.headerValue, 0x02);
    });

    test('波特率映射 1200~115200 为 01~08', () {
      expect(baudHeaderValue(1200), 0x01);
      expect(baudHeaderValue(2400), 0x02);
      expect(baudHeaderValue(4800), 0x03);
      expect(baudHeaderValue(9600), 0x04);
      expect(baudHeaderValue(19200), 0x05);
      expect(baudHeaderValue(38400), 0x06);
      expect(baudHeaderValue(57600), 0x07);
      expect(baudHeaderValue(115200), 0x08);
    });

    test('不支持的波特率：模型层返回 null，服务层回退 2400(02)', () {
      expect(baudHeaderValue(14400), isNull);
      expect(BleService.baudHeaderValue(999999), 0x02);
      expect(BleService.baudHeaderValue(14400), 0x02);
    });

    test('数据位/停止位映射', () {
      expect(dataBitsHeaderValue(7), 0x01);
      expect(dataBitsHeaderValue(8), 0x02);
      expect(dataBitsHeaderValue(9), 0x02); // 默认8位
    });

    test('国网表 2400bps 8E1 的串口头 = 02 02 03 01', () {
      const meter = MeterConfig(
        id: 'g1',
        name: '国网表',
        protocol: ProtocolType.dlt645,
        baudRate: 2400,
        address: '000000000001',
        parity: SerialParity.even, // 默认偶校验
        dataBits: 8,
        stopBits: 1,
      );
      final header = [
        dataBitsHeaderValue(meter.dataBits),
        baudHeaderValue(meter.baudRate)!,
        meter.parity.headerValue,
        meter.stopBits == 2 ? 0x02 : 0x01,
      ];
      expect(header, [0x02, 0x02, 0x03, 0x01]);
    });

    test('9600bps 8N1 的串口头 = 02 04 01 01', () {
      const meter = MeterConfig(
        id: 'm1',
        name: '工业表',
        protocol: ProtocolType.modbus,
        baudRate: 9600,
        address: '1',
        parity: SerialParity.none,
      );
      final header = [
        dataBitsHeaderValue(meter.dataBits),
        baudHeaderValue(meter.baudRate)!,
        meter.parity.headerValue,
        meter.stopBits == 2 ? 0x02 : 0x01,
      ];
      expect(header, [0x02, 0x04, 0x01, 0x01]);
    });

    test('dataBits/stopBits 可在 JSON 中往返', () {
      const meter = MeterConfig(
        id: 'j1',
        name: '表',
        protocol: ProtocolType.dlt645,
        baudRate: 2400,
        address: '000000000001',
        dataBits: 7,
        stopBits: 2,
      );
      final restored = MeterConfig.fromJson(meter.toJson());
      expect(restored.dataBits, 7);
      expect(restored.stopBits, 2);
    });

    test('旧 JSON 无 dataBits/stopBits 兼容为 8/1', () {
      final old = {
        'id': 'o1',
        'name': '老表',
        'protocol': 'dlt645',
        'baudRate': 2400,
        'address': '000000000001',
      };
      final meter = MeterConfig.fromJson(old);
      expect(meter.dataBits, 8);
      expect(meter.stopBits, 1);
    });
  });
}
