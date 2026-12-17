import 'dlt698.dart';

/// DL/T 698.45 编解码工具库（供"改表工作流"与"调试台"使用）
///
/// 移植自 AssetSetterIOS 的 Protocol.swift。这里的构造遵循 698 标准：
///  - FCS/HCS = PPP FCS-16（反射多项式 0x8408，初值 FFFF，取反，写入时低字节在前）
///  - FCS 覆盖"长度域 → APDU 末"，**不含起始符 68**（这是真表不丢帧的关键）
///  - HCS 覆盖"长度域 → 客户机地址"
///  - 帧长关系：整帧字节数 = L + 2（L 为长度域值）
class Dlt698Codec {
  static String cleanHex(String s) =>
      s.toUpperCase().replaceAll(RegExp(r'[^0-9A-F]'), '');

  static List<int> hexToBytes(String s) {
    final c = cleanHex(s);
    final out = <int>[];
    for (int i = 0; i + 1 < c.length; i += 2) {
      out.add(int.parse(c.substring(i, i + 2), radix: 16));
    }
    return out;
  }

  static String bytesToHex(List<int> b) => b
      .map((e) => (e & 0xFF).toRadixString(16).padLeft(2, '0').toUpperCase())
      .join(' ');

  static String toHex2(int v) => (v & 0xFF).toRadixString(16).padLeft(2, '0').toUpperCase();
  static String toHex4(int v) => (v & 0xFFFF).toRadixString(16).padLeft(4, '0').toUpperCase();

  static List<int> reverseBytes(List<int> b) => b.reversed.toList();

  static String zfillNumeric(String text, int width) {
    var t = text.replaceAll(RegExp(r'\D'), '');
    if (t.isEmpty) t = '0';
    if (t.length >= width) return t.substring(t.length - width);
    return '0' * (width - t.length) + t;
  }

  // ---------- FCS ----------
  static int fcs16(List<int> data) => Dlt698Protocol.fcs16(data);

  static String fcsLEHex(List<int> bytes) {
    final v = fcs16(bytes);
    return toHex2(v & 0xFF) + toHex2((v >> 8) & 0xFF);
  }

  /// SUM（16 位累加和）
  static int sum16(List<int> bytes) =>
      bytes.fold<int>(0, (a, b) => (a + b) & 0xFFFF);

  // ---------- A-XDR 编码 ----------
  static String makeAxdrLen(int length) {
    if (length < 128) return toHex2(length);
    if (length < 256) return '81' + toHex2(length);
    if (length < 65536) return '82' + toHex4(length);
    return '82FFFF';
  }

  static AxdrLen readAxdrLen(List<int> bytes, int offset) {
    if (offset >= bytes.length) return const AxdrLen(0, 0);
    final first = bytes[offset];
    if (first < 128) return AxdrLen(first, offset + 1);
    final count = first & 0x7F;
    if ((count != 1 && count != 2) || offset + count >= bytes.length) {
      return AxdrLen(0, offset + 1);
    }
    var raw = '';
    for (int i = 1; i <= count; i++) {
      raw += toHex2(bytes[offset + i]);
    }
    return AxdrLen(int.parse(raw, radix: 16), offset + count + 1);
  }

  static String makeOctetData(String text) {
    final c = cleanHex(text);
    return makeAxdrLen(c.length ~/ 2) + c;
  }

  static String makeOctetString(String text, {bool withType = true}) =>
      (withType ? '09' : '') + makeOctetData(text);

  static String makeVisibleString(String text,
      {int size = 0, bool withType = true, bool padLeft = false}) {
    var raw = text.codeUnits.map((u) => toHex2(u)).join();
    if (size > 0) {
      final len = raw.length ~/ 2;
      if (len > size) {
        raw = raw.substring(0, size * 2);
      } else {
        final pad = '00' * (size - len);
        raw = padLeft ? pad + raw : raw + pad;
      }
    }
    return (withType ? '0A' : '') + makeAxdrLen(raw.length ~/ 2) + raw;
  }

  static String makeStruct(List<String> items, {bool withType = true}) =>
      (withType ? '02' : '') + makeAxdrLen(items.length) + items.join();

  static String makeSid(String sid, String attach, {bool withType = true}) =>
      (withType ? '5D' : '') + cleanHex(sid) + makeOctetData(attach);

  static String makeSidMac(String sid, String attach, String mac,
          {bool withType = true}) =>
      (withType ? '5E' : '') + cleanHex(sid) + makeOctetData(attach) + makeOctetData(mac);

  // ---------- APDU 服务 ----------
  static String getRequestNormal(String oad, {String timetag = '00', int piid = 0}) =>
      '0501' + toHex2(piid) + cleanHex(oad) + cleanHex(timetag);

  static String getRequestNormalList(List<String> oads,
          {String timetag = '00', int piid = 1}) =>
      '0502' + toHex2(piid) + toHex2(oads.length) +
      oads.map(cleanHex).join() + cleanHex(timetag);

  static String setRequestNormal(String oad, String data,
          {String timetag = '00', int piid = 0}) =>
      '0601' + toHex2(piid) + cleanHex(oad) + cleanHex(data) + cleanHex(timetag);

  static String actionRequest(String omd, String data,
          {String timetag = '00', int piid = 0}) =>
      '0701' + toHex2(piid) + cleanHex(omd) + cleanHex(data) + cleanHex(timetag);

  /// 安全请求：10 + 数据类型 + octet(data) + 验证类型 + verify
  static String securityRequest(int datatype, String data, int verifyType, String verify) =>
      '10' + toHex2(datatype) + makeOctetData(data) + toHex2(verifyType) + cleanHex(verify);

  // ---------- 链路层 ----------
  static String serverAddrControl(
      {required int addrType, required int logicalAddr, required String address}) {
    final addrLen = cleanHex(address).length ~/ 2;
    final encodedLen = addrLen - 1;
    if (logicalAddr < 2) {
      return toHex2((addrType & 3) << 6 | (logicalAddr & 3) << 4 | encodedLen);
    }
    return toHex2((addrType & 3) << 6 | 0x20 | (encodedLen + 1)) + toHex2(logicalAddr);
  }

  /// 组装完整 698 帧（含 FE 前导）
  static String addLinkLayer({
    required String ctrl,
    required String saCmd,
    required String saText,
    required String ca,
    required String apdu,
    int nFe = 4,
  }) {
    final c = cleanHex(ctrl);
    final sa = cleanHex(saCmd);
    final saReversed = bytesToHex(reverseBytes(hexToBytes(saText))).replaceAll(' ', '');
    final clientAddr = cleanHex(ca);
    final ap = cleanHex(apdu);
    // fullLen = C(1) + SA + SA反转 + client(1) + HCS(2) + APDU + FCS(2)
    final fullLen = 3 + sa.length ~/ 2 + 3 + saReversed.length ~/ 2 + ap.length ~/ 2 + 2;
    final header = '68' + toHex2(fullLen & 0xFF) + toHex2((fullLen >> 8) & 0xFF) +
        c + sa + saReversed + clientAddr;
    final hcs = fcsLEHex(hexToBytes(header));
    final withoutFcs = header + hcs + ap;
    final fcs = fcsLEHex(hexToBytes(withoutFcs));
    return ('FE ' * nFe).trim() + ' ' + withoutFcs + fcs + '16';
  }

  /// 读通信地址（广播）——XCOM 时代留下的金标准帧
  static String makeReadAddressBroadcast({required int logicalAddr}) {
    if (logicalAddr == 0) {
      return 'FE FE FE FE 68 17 00 43 45 AA AA AA AA AA AA 10 DA 5F 05 01 00 40 01 02 00 00 ED 03 16';
    }
    return 'FE FE FE FE 68 17 00 43 55 AA AA AA AA AA AA 10 A2 04 05 01 00 40 01 02 00 00 ED 03 16';
  }

  /// 从「广播读通信地址」的应答帧中提取电表真实表号。
  ///
  /// 698 服务器地址域（SA）规则：
  ///   字节0（特征字节）bit7~6 = 地址类型，bit5 = 是否含逻辑地址，
  ///   bit3~0 = 地址字节数 - 1；其后为地址字节（低字节在前）。
  /// 电表对广播帧应答时，会用自身真实地址填入 SA，因此从这里提取最可靠。
  ///
  /// [input] 可以是带 FE 前导码的原始字节流，也可以是已剥离的纯 68...16 帧。
  /// 返回书写顺序（高字节在前）的十六进制表号；提取失败返回 null。
  static String? extractServerAddress(List<int> input) {
    final frame = extractFrame(input) ??
        ((input.isNotEmpty && input.first == 0x68 && input.last == 0x16)
            ? input
            : null);
    if (frame == null || frame.length < 12) return null;
    final feature = frame[4];
    final hasLogicAddr = ((feature >> 5) & 0x01) == 1;
    var addrBytes = (feature & 0x0F) + 1;
    var pos = 5;
    if (hasLogicAddr) {
      // 含逻辑地址时，特征字节低 4 位存的是「地址字节数」（serverAddrControl 中 encodedLen+1）
      pos += 2; // 跳过 2 字节逻辑地址
      addrBytes = feature & 0x0F;
    }
    if (addrBytes < 1 || addrBytes > 16) return null;
    // 留出 CA(1) + HCS(2) + FCS(2) + 结束符(1) 的空间
    if (pos + addrBytes > frame.length - 6) return null;
    final addr = frame.sublist(pos, pos + addrBytes);
    final display = reverseBytes(addr); // 帧内低字节在前 → 书写高字节在前
    final hex = bytesToHex(display).replaceAll(' ', '');
    return hex.isEmpty ? null : hex;
  }

  /// 便捷重载：直接传十六进制字符串
  static String? extractServerAddressHex(String hex) =>
      extractServerAddress(hexToBytes(hex));

  /// 从字节流中提取第一帧 68...16
  static List<int>? extractFrame(List<int> bytes) {
    if (bytes.length <= 5) return null;
    for (int i = 0; i <= bytes.length - 6; i++) {
      if (bytes[i] != 0x68) continue;
      final len = bytes[i + 1] | (bytes[i + 2] << 8);
      final end = i + len + 2; // 整帧长 = L + 2，结束符索引 = 起始 + L + 1
      if (end <= bytes.length && bytes[end - 1] == 0x16) {
        return bytes.sublist(i, end);
      }
    }
    return null;
  }

  /// 从帧中提取 APDU（若控制域加密位为1则 ±0x33 解密）
  static String? apduFromFrame(List<int> frame) {
    if (frame.length < 11 || frame.first != 0x68 || frame.last != 0x16) return null;
    final saLen = (frame[4] & 0x0F) + 1;
    final start = 5 + saLen + 3;
    if (start > frame.length - 3) return null;
    var apdu = frame.sublist(start, frame.length - 3);
    if (((frame[3] >> 3) & 1) == 1) {
      apdu = apdu.map((b) => (b - 0x33) & 0xFF).toList();
    }
    return bytesToHex(apdu);
  }

  /// 结构校验：返回一句人话，null 表示不是 698 帧/无需校验
  static String? frameCheck(String hex) {
    final data = hexToBytes(hex);
    if (data.length < 8) return null;
    final start = data.indexOf(0x68);
    if (start < 0 || data.last != 0x16) return null;
    final frame = data.sublist(start);
    if (frame.length < 8) return null;
    final total = (frame[1] | (frame[2] << 8)) + 2;
    if (total != frame.length) {
      return '698 帧长度域 $total，实际 ${frame.length} 字节';
    }
    final want = fcs16(frame.sublist(1, frame.length - 3));
    final got = frame[frame.length - 3] | (frame[frame.length - 2] << 8);
    return want == got ? '698 帧 · FCS 通过' : 'FCS 不符（应为 ${toHex4(want)}）';
  }
}
class AxdrLen { final int length; final int next; const AxdrLen(this.length, this.next); }
