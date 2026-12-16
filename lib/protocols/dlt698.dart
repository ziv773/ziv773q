import '../models/meter.dart';
import 'protocol.dart';

/// DL/T 698.45-2017 面向对象电表规约实现
///
/// 关键背景（与 DL/T645 完全不同）：
///  - 寻址：OAD = OI(2B) + 属性(1B) + 元素索引(1B)，不再是 DI
///  - 校验：两级 PPP FCS-16（HCS 帧头校验 + FCS 整帧校验），不是累加和
///  - 编码：A-XDR 带类型标签，数据明文，无 ±33H 偏移
///  - 倍率：电能量值属性(2/4)与倍率单位属性(3/5)成对，需分别读取
///
/// 帧结构：68 + L(2B小端,=整帧长-2) + C + SA + HCS(2B) + APDU + FCS(2B) + 16
/// 校验覆盖（经权威报文验证）：
///  - HCS = FCS16(L 起 到 客户机地址末)
///  - FCS = FCS16(L 起 到 APDU 末)
///  - 校验值写入帧时低字节在前
class Dlt698Protocol implements MeterProtocol {
  @override
  ProtocolType get type => ProtocolType.dlt698;

  static const int _start = 0x68;
  static const int _end = 0x16;
  static const int _ctrlClient = 0x43; // 客户机→服务器，完整帧，数据交换服务

  /// PPP FCS-16（X.25/PPP，反射多项式 0x8408，初值 FFFF，结果取反）
  /// 校验"好值"：对数据连同其 FCS（低字节在前）再算一次得 0xF0B8
  static int fcs16(List<int> data, [int start = 0, int? end]) {
    end ??= data.length;
    int crc = 0xFFFF;
    for (int i = start; i < end; i++) {
      crc ^= data[i];
      for (int bit = 0; bit < 8; bit++) {
        crc = (crc & 1) != 0 ? (crc >> 1) ^ 0x8408 : (crc >> 1);
      }
    }
    return (~crc) & 0xFFFF;
  }

  /// 构造服务器地址域（SA）
  /// 单地址格式：首字节 bit7~6=00 单地址，bit5~4=00 无逻辑地址，
  ///             bit3~0 = 地址字节数 - 1；后跟地址（低字节在前）
  static List<int> _buildSA(String addressHex) {
    final bytes = _hexToBytes(addressHex);
    if (bytes.isEmpty || bytes.length > 16) {
      return [0x00]; // 通配地址（广播/未知表号时）
    }
    // 698 表地址低字节在前：输入表号 "28914178" -> 报文 [91,78,41,28]
    final reversed = bytes.reversed.toList();
    return [reversed.length - 1, ...reversed];
  }

  /// 组读请求帧：GetRequestNormal，读取一组 OAD
  /// meter.address 为表号（十六进制，低字节在前），
  /// meter.register 作为 OAD 低位长度选择：0=默认电能组合，非0=自定义OAD(32位)
  @override
  List<int> buildReadRequest(MeterConfig meter) {
    // 默认读取：组合有功总电能数值(属性4, 4位小数) + 倍率单位(属性5)
    // 一次请求两个 OAD，可同时拿到裸值与倍率
    final oads = _defaultOads(meter);

    // APDU: 05(GetRequest) 01(Normal) PIID OAD数 OAD... 时间标签(00=无)
    final apdu = <int>[0x05, 0x01, 0x00, oads.length];
    for (final oad in oads) {
      apdu.addAll(oad);
    }
    apdu.add(0x00); // 时间标签：无

    return _buildFrame(meter.address, apdu);
  }

  /// 组装完整 698 帧
  List<int> _buildFrame(String address, List<int> apdu) {
    final sa = _buildSA(address);
    const clientAddr = 0x00;

    // 长度域 L = 整帧长 - 2 = 除起始符68和结束符16外的所有字节
    // = L(2) + C(1) + SA + client(1) + HCS(2) + APDU + FCS(2)
    final l = 2 + 1 + sa.length + 1 + 2 + apdu.length + 2;

    final buf = <int>[_start];
    buf.add(l & 0xFF);
    buf.add((l >> 8) & 0xFF);
    buf.add(_ctrlClient);
    buf.addAll(sa);
    buf.add(clientAddr);

    // HCS：从长度域(索引1)到客户机地址末
    final hcs = fcs16(buf, 1, buf.length);
    buf.add(hcs & 0xFF);
    buf.add((hcs >> 8) & 0xFF);

    buf.addAll(apdu);

    // FCS：从长度域(索引1)到 APDU 末
    final fcs = fcs16(buf, 1, buf.length);
    buf.add(fcs & 0xFF);
    buf.add((fcs >> 8) & 0xFF);
    buf.add(_end);
    return buf;
  }

  /// 默认读取数据项（OAD 列表）
  /// 属性4 = 4位小数电能数值；属性5 = 倍率单位；属性2 = 电压/电流数组等
  List<List<int>> _defaultOads(MeterConfig meter) {
    // 若 register 非0，视作用户自定义 OAD（32位整数时取低4字节）
    if (meter.register > 0) {
      final v = meter.register;
      return [
        [(v >> 24) & 0xFF, (v >> 16) & 0xFF, (v >> 8) & 0xFF, v & 0xFF],
      ];
    }
    // 组合有功总电能（OI=0000）：数值属性4 + 倍率属性5
    return [
      [0x00, 0x00, 0x04, 0x00],
      [0x00, 0x00, 0x05, 0x00],
    ];
  }

  @override
  bool isFrameComplete(List<int> buffer) {
    if (buffer.length < 8) return false;
    if (buffer[0] != _start) return false;
    if (buffer[buffer.length - 1] != _end) return false;
    final l = buffer[1] | (buffer[2] << 8);
    return buffer.length >= l + 2;
  }

  @override
  ParseResult parseResponse(List<int> response, MeterConfig meter) {
    if (response.length < 12 || response.first != _start || response.last != _end) {
      return ParseResult.failure('响应帧格式错误（非 68...16）');
    }

    // 校验 FCS
    final fcsCalc = fcs16(response, 1, response.length - 3);
    final fcsInFrame = response[response.length - 3] | (response[response.length - 2] << 8);
    if (fcsCalc != fcsInFrame) {
      return ParseResult.failure('FCS 校验失败，可能接线干扰或波特率不符');
    }

    final c = response[3];
    // 如果是异常响应（EE = 不支持 / 否定应答）
    if ((c & 0x40) == 0) {
      return ParseResult.failure('电表返回否定/异常响应，请确认 OAD 与表地址');
    }

    // 定位 APDU：68 + L(2) + C + SA + client + HCS(2)
    // SA 域 = 特征字节(1) + 地址字节((特征&0x0F)+1)，故 SA 总长 = (特征&0x0F)+2
    final saLen = (response[4] & 0x0F) + 2;
    final apduStart = 1 + 2 + 1 + saLen + 1 + 2;
    if (apduStart >= response.length - 3) {
      return ParseResult.failure('响应帧过短，无 APDU 数据');
    }

    final apduEnd = response.length - 3; // 去掉 FCS(2)+16
    final apdu = response.sublist(apduStart, apduEnd);
    return _parseApdu(apdu, meter);
  }

  ParseResult _parseApdu(List<int> apdu, MeterConfig meter) {
    if (apdu.isEmpty) return ParseResult.failure('APDU 为空');
    final service = apdu[0];
    if (service == 0xEE) {
      return ParseResult.failure('电表返回"不支持"服务，OAD 可能不适用于该表');
    }
    // 85 = GetResponseNormal, 8A/8B = 安全封装响应
    if (service != 0x85 && service != 0x8A && service != 0x8B) {
      return ParseResult.failure('未知 APDU 服务 0x${service.toRadixString(16).toUpperCase()}，可能被安全封装');
    }

    // GetResponseNormal: 85 + 类型(01) + PIID + OAD + 结果标志 + 数据...
    int idx = 1;
    if (idx >= apdu.length) return ParseResult.failure('响应缺少类型字段');
    // 跳过类型(01)与 PIID(00)
    idx += 2;
    // OAD 4 字节
    if (idx + 4 > apdu.length) return ParseResult.failure('响应缺少 OAD');
    final oad = apdu.sublist(idx, idx + 4);
    idx += 4;

    if (idx >= apdu.length) return ParseResult.failure('响应缺少结果标志');
    final resultFlag = apdu[idx++];
    if (resultFlag != 0x01) {
      return ParseResult.failure('读取失败（结果标志 0x${resultFlag.toRadixString(16)}），对象不存在或需安全认证');
    }

    // 解析数据（A-XDR 带标签）
    final parsed = _readData(apdu, idx, apdu.length);
    if (parsed == null) {
      return ParseResult.failure('数据解码失败（未知类型标签）');
    }

    final items = _toReadings(parsed.value, oad, parsed.nextIndex, apdu, meter);
    if (items.isEmpty) {
      return ParseResult.failure('未解析出有效读数');
    }
    return ParseResult.success(items);
  }

  /// 读取 A-XDR 数据，返回值与消费到的下一索引
  _Decoded? _readData(List<int> buf, int pos, int end) {
    if (pos >= end) return null;
    final tag = buf[pos++];
    // 数组：01(type=array) + 元素数 + 各元素（各带自己的类型标签）
    // 依据权威报文 85 01 00 00 10 04 00 01 01 05 15...：01=array, 05=5个元素
    if (tag == 0x01) {
      if (pos >= end) return null;
      final count = buf[pos++];
      final list = <dynamic>[];
      for (int i = 0; i < count; i++) {
        final d = _readData(buf, pos, end);
        if (d == null) return null;
        list.add(d.value);
        pos = d.nextIndex;
      }
      return _Decoded(list, pos);
    }
    // bitstring: 03/04/06/07 ...（简化：按标准常见长度）
    // 整数类型标签
    final len = _typeLength(tag);
    if (len == 0) return null; // 不支持的类型
    if (pos + len > end) return null;
    final bytes = buf.sublist(pos, pos + len);
    num value;
    if (_isSigned(tag)) {
      value = _bytesToSigned(bytes);
    } else {
      value = _bytesToUnsigned(bytes);
    }
    return _Decoded(value, pos + len);
  }

  /// 类型标签 -> 字节长度（0 = 暂不支持）
  static int _typeLength(int tag) {
    if (tag >= 0x00 && tag <= 0x03) return 1; // null/normal/bool
    if (tag == 0x04 || tag == 0x05) return 1; // 数组头已单独处理；04 保留
    if (tag == 0x06) return 1; // bitstring 简化
    if (tag == 0x07) return 1;
    if (tag == 0x08) return 1;
    if (tag == 0x09) return 1;
    if (tag == 0x0A) return 1;
    if (tag == 0x0B) return 1;
    if (tag == 0x0C) return 1;
    if (tag == 0x0D) return 1;
    if (tag == 0x0E) return 1;
    if (tag == 0x0F) return 1;
    if (tag == 0x10) return 1; // 8位
    if (tag == 0x11) return 2; // int16
    if (tag == 0x12) return 4; // int32
    if (tag == 0x13) return 8; // int64
    if (tag == 0x14) return 1; // uint8
    if (tag == 0x15) return 8; // uint64（实测电能数组用此）
    if (tag == 0x16) return 4; // uint32
    if (tag == 0x17) return 2; // uint16
    if (tag == 0x59) return 3; // Scaler_Unit: 倍率(1) + 单位(2)
    if (tag == 0x5A) return 5; // Scaler_Unit 扩展
    return 0;
  }

  static bool _isSigned(int tag) => tag == 0x11 || tag == 0x12 || tag == 0x13;

  static num _bytesToUnsigned(List<int> b) {
    // DL/T698 A-XDR 多字节整数低字节在前（小端）
    num v = 0;
    for (int i = 0; i < b.length; i++) {
      v += b[i] * (1 << (8 * i));
    }
    return v;
  }

  static num _bytesToSigned(List<int> b) {
    if (b.isEmpty) return 0;
    num v = _bytesToUnsigned(b);
    // 小端：符号位在最高字节（数组末字节）的最高位
    if ((b[b.length - 1] & 0x80) != 0) {
      v -= 1 << (8 * b.length);
    }
    return v;
  }

  /// 将解码值转为读数项
  List<ReadingItem> _toReadings(dynamic value, List<int> oad, int nextIdx,
      List<int> apdu, MeterConfig meter) {
    final items = <ReadingItem>[];
    final oi = (oad[0] << 8) | oad[1];
    final attr = oad[2];
    final oadName = _oadName(oi, attr);

    // 倍率单位属性(3/5/9)：返回 Scaler_Unit，含倍率与单位
    if (attr == 0x03 || attr == 0x05 || attr == 0x09) {
      if (value is num && value == 0) {
        // 0x59 三个字节已在 _typeLength 处理；这里 value 为合并数，忽略
      }
      // 直接重新解析原始字节更可靠
      final scaler = _parseScalerUnit(apdu, nextIdx - 3);
      if (scaler != null) {
        items.add(ReadingItem(
          code: _bytesToHex(oad),
          name: '$oadName（倍率×10^${scaler.exponent}, ${scaler.unit}）',
          value: 1, // 倍率信息本身不作为读数
          unit: scaler.unit,
        ));
      }
      return items;
    }

    // 电能量数值属性(2/4/8)
    if (attr == 0x02 || attr == 0x04 || attr == 0x08) {
      final exp = attr == 0x02 ? -2 : (attr == 0x04 ? -4 : -6);
      final factor = _pow10(exp);
      if (value is List) {
        final names = ['总', '尖', '峰', '平', '谷'];
        for (int i = 0; i < value.length && i < names.length; i++) {
          final raw = value[i] as num;
          items.add(ReadingItem(
            code: '${_bytesToHex(oad)}[$i]',
            name: '$oadName·${names[i]}',
            value: raw * factor,
            unit: 'kWh',
          ));
        }
      } else if (value is num) {
        items.add(ReadingItem(
          code: _bytesToHex(oad),
          name: oadName,
          value: value * factor,
          unit: 'kWh',
        ));
      }
      return items;
    }

    // 瞬时量属性(2)：电压/电流/功率，倍率固化
    if (oi >= 0x2000 && oi <= 0x200F && attr == 0x02) {
      final scale = _instantScale(oi); // 返回 (倍率, 单位)
      if (value is List) {
        final phases = ['A相', 'B相', 'C相', '合相'];
        for (int i = 0; i < value.length && i < phases.length; i++) {
          items.add(ReadingItem(
            code: '${_bytesToHex(oad)}[$i]',
            name: '${scale.name}·${phases[i]}',
            value: (value[i] as num) * scale.factor,
            unit: scale.unit,
          ));
        }
      } else if (value is num) {
        items.add(ReadingItem(
          code: _bytesToHex(oad),
          name: scale.name,
          value: value * scale.factor,
          unit: scale.unit,
        ));
      }
      return items;
    }

    // 通用数值
    items.add(ReadingItem(
      code: _bytesToHex(oad),
      name: oadName,
      value: value is num ? value.toDouble() : 0,
      unit: '',
    ));
    return items;
  }

  static double _pow10(int exp) {
    var r = 1.0;
    if (exp >= 0) {
      for (int i = 0; i < exp; i++) {
        r *= 10;
      }
    } else {
      for (int i = 0; i < -exp; i++) {
        r /= 10;
      }
    }
    return r;
  }

  /// 解析 Scaler_Unit：类型标签 59 后的 [倍率(补码), 单位高, 单位低] 或 [倍率, 单位]
  _Scaler? _parseScalerUnit(List<int> buf, int tagPos) {
    if (tagPos < 0 || tagPos >= buf.length || buf[tagPos] != 0x59) return null;
    if (tagPos + 3 >= buf.length + 1) return null;
    final expByte = buf[tagPos + 1];
    final exponent = expByte >= 0x80 ? expByte - 0x100 : expByte;
    final unitCode = (buf[tagPos + 2] << 8) | buf[tagPos + 3];
    return _Scaler(exponent, _unitName(unitCode));
  }

  static String _unitName(int code) {
    switch (code) {
      case 0x21: return 'kWh';
      case 0x22: return 'kvarh';
      case 0x23: return 'W';
      case 0x25: return 'V';
      case 0x26: return 'A';
      default: return '单位0x${code.toRadixString(16)}';
    }
  }

  static _InstantScale _instantScale(int oi) {
    switch (oi) {
      case 0x2000: return const _InstantScale('电压', 0.1, 'V');
      case 0x2001: return const _InstantScale('电流', 0.001, 'A');
      case 0x2004: return const _InstantScale('有功功率', 0.001, 'kW');
      case 0x2005: return const _InstantScale('无功功率', 0.001, 'kvar');
      case 0x2006: return const _InstantScale('视在功率', 0.001, 'kVA');
      case 0x200A: return const _InstantScale('功率因数', 0.001, '');
      case 0x200F: return const _InstantScale('频率', 0.01, 'Hz');
      default: return const _InstantScale('数值', 1.0, '');
    }
  }

  static String _oadName(int oi, int attr) {
    String base;
    switch (oi) {
      case 0x0000:
        base = '组合有功总电能';
        break;
      case 0x0010:
        base = '正向有功总电能';
        break;
      case 0x0020:
        base = '反向有功总电能';
        break;
      case 0x2000:
        base = 'A相电压';
        break;
      case 0x2001:
        base = 'A相电流';
        break;
      case 0x2004:
        base = '有功功率';
        break;
      case 0x2005:
        base = '无功功率';
        break;
      default:
        base = '对象0x${oi.toRadixString(16).padLeft(4, '0').toUpperCase()}';
    }
    return '$base·属性$attr';
  }

  static List<int> _hexToBytes(String hex) {
    final s = hex.replaceAll(RegExp(r'[\s\-]'), '');
    if (s.length % 2 != 0) return [];
    final out = <int>[];
    for (int i = 0; i < s.length; i += 2) {
      final v = int.tryParse(s.substring(i, i + 2), radix: 16);
      if (v == null) return [];
      out.add(v);
    }
    return out;
  }

  static String _bytesToHex(List<int> b) =>
      b.map((e) => e.toRadixString(16).padLeft(2, '0').toUpperCase()).join('');
}

class _Decoded {
  final dynamic value;
  final int nextIndex;
  const _Decoded(this.value, this.nextIndex);
}

class _Scaler {
  final int exponent;
  final String unit;
  const _Scaler(this.exponent, this.unit);
}

class _InstantScale {
  final String name;
  final double factor;
  final String unit;
  const _InstantScale(this.name, this.factor, this.unit);
}
