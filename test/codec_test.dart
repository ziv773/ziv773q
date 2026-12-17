import 'package:flutter_test/flutter_test.dart';
import 'package:meter_reader/protocols/dlt698_codec.dart';

void main() {
  group('DL/T698 Codec 编解码', () {
    test('读通信地址广播帧是标准金标准帧', () {
      final f = Dlt698Codec.makeReadAddressBroadcast(logicalAddr: 0);
      expect(f, 'FE FE FE FE 68 17 00 43 45 AA AA AA AA AA AA 10 DA 5F 05 01 00 40 01 02 00 00 ED 03 16');
    });

    test('FCS-16 对权威帧计算正确（HCS=DA5F, FCS=03ED）', () {
      // 帧：68 17 00 43 45 AA AA AA AA AA AA 10 DA 5F ... ED 03 16
      final frame = Dlt698Codec.hexToBytes(
          '68 17 00 43 45 AA AA AA AA AA AA 10 DA 5F 05 01 00 40 01 02 00 00 ED 03 16');
      // HCS：长度域(索引1) 到 客户机地址末(索引11，即 0x10)
      final hcs = Dlt698Codec.fcsLEHex(frame.sublist(1, 12));
      expect(hcs, 'DA5F');
      // FCS：长度域(索引1) 到 APDU末(倒数第3字节前)
      final fcs = Dlt698Codec.fcsLEHex(frame.sublist(1, frame.length - 3));
      expect(fcs, 'ED03');
    });

    test('frameCheck 对合法帧报 FCS 通过', () {
      final f = Dlt698Codec.makeReadAddressBroadcast(logicalAddr: 0);
      expect(Dlt698Codec.frameCheck(f), '698 帧 · FCS 通过');
    });

    test('frameCheck 对坏 FCS 报出期望值', () {
      const bad = 'FE FE FE FE 68 17 00 43 45 AA AA AA AA AA AA 10 DA 5F 05 01 00 40 01 02 00 00 ED 04 16';
      final r = Dlt698Codec.frameCheck(bad);
      expect(r, contains('FCS 不符'));
      expect(r, contains('03ED'));
    });

    test('extractFrame 从噪声中提取完整帧', () {
      final noise = Dlt698Codec.hexToBytes('FF 00');
      final frame = Dlt698Codec.hexToBytes(
          '68 17 00 43 45 AA AA AA AA AA AA 10 DA 5F 05 01 00 40 01 02 00 00 ED 03 16');
      final extracted = Dlt698Codec.extractFrame([...noise, ...frame]);
      expect(extracted, isNotNull);
      expect(extracted!.first, 0x68);
      expect(extracted.last, 0x16);
      expect(extracted.length, frame.length);
    });

    test('从广播读地址应答帧提取电表真实表号', () {
      // 构造一帧：电表表号书写顺序 123456789012，帧内 SA 低字节在前 = 12 90 78 56 34 12
      // SA 特征字节 0x05 = 单地址、无逻辑地址、地址字节数 6-1
      const frame = '68 10 00 85 05 12 90 78 56 34 12 00 AA BB CC DD EE 16';
      expect(Dlt698Codec.extractServerAddressHex(frame), '123456789012');
    });

    test('地址提取带 FE 前导与噪声仍能定位', () {
      const noisy = 'FF FE FE 68 10 00 85 05 12 90 78 56 34 12 00 AA BB CC DD EE 16 00';
      expect(Dlt698Codec.extractServerAddressHex(noisy), '123456789012');
    });

    test('地址提取对逻辑地址帧正确跳过 2 字节', () {
      // 特征字节 0x26：bit5=1 含逻辑地址，低4位=6 → 地址字节数 6
      // 逻辑地址 2 字节 = 01 00，其后 6 字节地址
      const frame = '68 12 00 85 26 01 00 12 90 78 56 34 12 00 AA BB CC DD EE 16';
      expect(Dlt698Codec.extractServerAddressHex(frame), '123456789012');
    });

    test('地址提取对非 698 帧返回 null', () {
      expect(Dlt698Codec.extractServerAddressHex('00 11 22 33'), isNull);
    });

    test('A-XDR 长度编码：短/中/长', () {
      expect(Dlt698Codec.makeAxdrLen(5), '05');
      expect(Dlt698Codec.makeAxdrLen(200), '81C8');
      expect(Dlt698Codec.makeAxdrLen(300), '82012C');
    });

    test('SET 请求 APDU 构造', () {
      final apdu = Dlt698Codec.setRequestNormal('41030200', '09042031323334');
      expect(apdu.startsWith('0601'), isTrue);
      expect(apdu, contains('41030200'));
    });

    test('资产号补齐到 32 字节', () {
      final bytes = Dlt698Codec.hexToBytes('31323334'); // "1234"
      final padded = List<int>.from(bytes)..addAll(List<int>.filled(32 - bytes.length, 0));
      expect(padded.length, 32);
      expect(padded.sublist(0, 4), [0x31, 0x32, 0x33, 0x34]);
      expect(padded.sublist(4).every((b) => b == 0), isTrue);
    });
  });
}
