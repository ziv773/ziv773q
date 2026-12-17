import 'package:flutter_test/flutter_test.dart';
import 'package:meter_reader/models/workflow.dart';

void main() {
  group('国网规范串口参数', () {
    test('默认配置为 DL/T645 国网存量表的 2400bps 8E1', () {
      final c = AppConfig();
      expect(c.baudrate, AppConfig.baud645);
      expect(c.dataBits, 8);
      expect(c.parity, 'E');
      expect(c.stopBits, 1);
      expect(c.serialSummary, '2400 8E1');
    });

    test('国网两种规约默认波特率：645 为 2400，698 为 9600', () {
      expect(AppConfig.baud645, 2400);
      expect(AppConfig.baud698, 9600);
    });

    test('数据位选项只含硬件支持的 7/8 位', () {
      expect(AppConfig.dataBitsOptions, [7, 8]);
      expect(AppConfig.dataBitsOptions.contains(5), isFalse);
      expect(AppConfig.dataBitsOptions.contains(6), isFalse);
    });

    test('校验位拒绝 5/6 位，接受 7/8 位', () {
      final c = AppConfig();
      c.dataBits = 5;
      expect(c.validate().any((e) => e.contains('数据位')), isTrue);
      c.dataBits = 6;
      expect(c.validate().any((e) => e.contains('数据位')), isTrue);
      c.dataBits = 7;
      expect(c.validate().any((e) => e.contains('数据位')), isFalse);
      c.dataBits = 8;
      expect(c.validate().isEmpty, isTrue);
    });

    test('旧配置中的非法数据位 5/6 加载时归正为 8', () {
      final c5 = AppConfig.fromJson({'dataBits': 5});
      final c6 = AppConfig.fromJson({'dataBits': 6});
      final c7 = AppConfig.fromJson({'dataBits': 7});
      expect(c5.dataBits, 8);
      expect(c6.dataBits, 8);
      expect(c7.dataBits, 7);
    });

    test('国网 2400 8E1 对应的数熵串口头为 02 02 03 01', () {
      final c = AppConfig();
      final header = <int>[
        c.dataBits == 7 ? 0x01 : 0x02,
        _baudHeader(c.baudrate),
        AppConfig.parityHeader(c.parity),
        c.stopBits == 2 ? 0x02 : 0x01,
      ];
      expect(header, [0x02, 0x02, 0x03, 0x01]);
    });
  });
}

int _baudHeader(int baud) => const {
      1200: 0x01, 2400: 0x02, 4800: 0x03, 9600: 0x04,
      19200: 0x05, 38400: 0x06, 57600: 0x07, 115200: 0x08,
    }[baud] ?? 0x02;
