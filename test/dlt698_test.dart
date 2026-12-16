import 'package:flutter_test/flutter_test.dart';
import 'package:meter_reader/models/meter.dart';
import 'package:meter_reader/protocols/dlt698.dart';
import 'package:meter_reader/protocols/protocol_factory.dart';

void main() {
  group('DL/T698.45 FCS-16 校验', () {
    test('权威请求帧 HCS/FCS 校验正确', () {
      // 来源：阿木物联《DL645 与 DL698 有什么不同》读总电能实例
      // 68 15 00 43 03 91 78 41 28 00 EB 64 05 01 00 00 10 04 00 00 0C CB 16
      final req = <int>[
        0x68, 0x15, 0x00, 0x43, 0x03, 0x91, 0x78, 0x41, 0x28, 0x00,
        0xEB, 0x64, 0x05, 0x01, 0x00, 0x00, 0x10, 0x04, 0x00, 0x00,
        0x0C, 0xCB, 0x16,
      ];
      // HCS = FCS16(L起到客户机地址末) = 0x64EB，帧中低字节在前 EB 64
      expect(Dlt698Protocol.fcs16(req, 1, 10), 0x64EB);
      expect(req[10], 0xEB);
      expect(req[11], 0x64);
      // FCS = FCS16(L起到APDU末) = 0xCB0C，帧中低字节在前 0C CB
      expect(Dlt698Protocol.fcs16(req, 1, 20), 0xCB0C);
      expect(req[20], 0x0C);
      expect(req[21], 0xCB);
    });

    test('权威响应帧 FCS 校验正确', () {
      final resp = <int>[
        0x68, 0x46, 0x00, 0xC3, 0x03, 0x91, 0x78, 0x41, 0x28, 0x00,
        0x06, 0x2D, 0x85, 0x01, 0x00, 0x00, 0x10, 0x04, 0x00, 0x01,
        0x01, 0x05,
        0x15, 0, 0, 0, 0, 0, 0, 0, 0, // 总电能 8字节uint64
        0x15, 0, 0, 0, 0, 0, 0, 0, 0, // 尖
        0x15, 0, 0, 0, 0, 0, 0, 0, 0, // 峰
        0x15, 0, 0, 0, 0, 0, 0, 0, 0, // 平
        0x15, 0, 0, 0, 0, 0, 0, 0, 0, // 谷
        0x00, 0x00, 0xC3, 0x52, 0x16,
      ];
      // FCS 覆盖 L起到APDU末(倒数第3字节之前)
      expect(Dlt698Protocol.fcs16(resp, 1, resp.length - 3), 0x52C3);
      expect(resp[resp.length - 3], 0xC3);
      expect(resp[resp.length - 2], 0x52);
    });
  });

  group('DL/T698.45 组帧', () {
    test('buildReadRequest 生成合法帧', () {
      const meter = MeterConfig(
        id: 'p1',
        name: '698测试表',
        protocol: ProtocolType.dlt698,
        baudRate: 2400,
        address: '28417891', // 低字节在前 -> 91 78 41 28
        parity: SerialParity.even,
      );
      final proto = Dlt698Protocol();
      final frame = proto.buildReadRequest(meter);

      expect(frame.first, 0x68);
      expect(frame.last, 0x16);
      // 长度域 = 整帧长 - 2
      final l = frame[1] | (frame[2] << 8);
      expect(l, frame.length - 2);
      expect(l, 26); // L(2)+C(1)+SA(5)+client(1)+HCS(2)+APDU(13)+FCS(2)=26
      // 控制域 0x43
      expect(frame[3], 0x43);
      // SA 首字节 = 地址字节数-1 = 3
      expect(frame[4], 0x03);
      // SA 地址：91 78 41 28（低字节在前）
      expect(frame.sublist(5, 9), [0x91, 0x78, 0x41, 0x28]);
      // HCS/FCS 自洽
      final hcs = Dlt698Protocol.fcs16(frame, 1, 10);
      expect(frame[10], hcs & 0xFF);
      expect(frame[11], hcs >> 8);
      final fcs = Dlt698Protocol.fcs16(frame, 1, frame.length - 3);
      expect(frame[frame.length - 3], fcs & 0xFF);
      expect(frame[frame.length - 2], fcs >> 8);
    });

    test('isFrameComplete 正确判断帧完整', () {
      final proto = Dlt698Protocol();
      expect(proto.isFrameComplete([0x68]), false);
      final frame = <int>[0x68, 0x05, 0x00, 0x43, 0x00, 0x00, 0x00, 0x16];
      expect(proto.isFrameComplete(frame), true);
      expect(proto.isFrameComplete(frame.sublist(0, 5)), false);
    });
  });

  group('DL/T698.45 响应解析', () {
    test('解析电能量数组（5个费率，倍率-4）', () {
      final proto = Dlt698Protocol();
      // 程序化构造响应帧，自动填长度与校验，避免手算偏移出错
      List<int> buildResp(List<int> apdu) {
        final sa = <int>[0x03, 0x91, 0x78, 0x41, 0x28]; // 特征+4字节地址
        final buf = <int>[0x68];
        final l = 1 + sa.length + 1 + 2 + apdu.length + 2;
        buf.addAll([l & 0xFF, l >> 8, 0xC3]);
        buf.addAll(sa);
        buf.add(0x00); // 客户机地址
        final hcs = Dlt698Protocol.fcs16(buf, 1, buf.length);
        buf.addAll([hcs & 0xFF, hcs >> 8]);
        buf.addAll(apdu);
        final fcs = Dlt698Protocol.fcs16(buf, 1, buf.length);
        buf.addAll([fcs & 0xFF, fcs >> 8, 0x16]);
        return buf;
      }

      final apdu = <int>[
        0x85, 0x01, 0x00, 0x00, 0x00, 0x04, 0x00, // GetResponseNormal, OAD=00000400
        0x01, // 结果成功
        0x01, 0x05, // 数组类型，5元素
        0x15, 0x40, 0xE2, 0x01, 0x00, 0x00, 0x00, 0x00, 0x00, // 123456
        0x15, 0, 0, 0, 0, 0, 0, 0, 0,
        0x15, 0, 0, 0, 0, 0, 0, 0, 0,
        0x15, 0, 0, 0, 0, 0, 0, 0, 0,
        0x15, 0, 0, 0, 0, 0, 0, 0, 0,
        0x00, 0x00, // 跟随域、时间标签
      ];
      final resp = buildResp(apdu);

      const meter = MeterConfig(
        id: 'p1', name: '698表', protocol: ProtocolType.dlt698,
        baudRate: 2400, address: '28417891', parity: SerialParity.even,
      );
      final result = proto.parseResponse(resp, meter);
      expect(result.ok, true, reason: result.message);
      expect(result.items.length, 5);
      // 属性4 -> 倍率 10^-4；123456 * 0.0001 = 12.3456
      expect(result.items.first.value, closeTo(12.3456, 0.0001));
      expect(result.items.first.unit, 'kWh');
      expect(result.items.first.name, contains('总'));
    });

    test('FCS 错误时返回失败', () {
      final proto = Dlt698Protocol();
      final bad = <int>[0x68, 0x08, 0x00, 0xC3, 0x00, 0x00, 0x00, 0x00, 0xFF, 0xFF, 0x16];
      const meter = MeterConfig(
        id: 'p1', name: '698表', protocol: ProtocolType.dlt698,
        baudRate: 2400, address: '28417891', parity: SerialParity.even,
      );
      final result = proto.parseResponse(bad, meter);
      expect(result.ok, false);
    });
  });

  group('协议工厂', () {
    test('dlt698 类型返回正确实现', () {
      expect(ProtocolFactory.get(ProtocolType.dlt698), isA<Dlt698Protocol>());
    });
  });
}
