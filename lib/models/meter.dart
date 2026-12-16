/// 电表通信规约枚举
enum ProtocolType {
  dlt645('DL/T645-2007', 2400, '国网/南网智能电表（国内住宅最常见）'),
  dlt698('DL/T698.45-2017', 2400, '国网新国标智能电表（面向对象，新型住宅/工商业表）'),
  modbus('Modbus RTU', 9600, '工业与商业多功能电表');

  const ProtocolType(this.label, this.defaultBaud, this.description);

  final String label;
  final int defaultBaud;
  final String description;
}

/// 串口校验位
///
/// 数熵 ED-N2 通过每帧数据前的 4 字节串口头配置校验位，无需 AT 指令：
///   01=无校验(N)　02=奇校验(O)　03=偶校验(E)
/// DL/T645-2007 与 DL/T698.45 国网电表绝大多数要求 **偶校验 8E1**，
/// ED-N2 原生支持偶校验——串口头第 3 字节设为 0x03 即可，不再需要探测固件。
enum SerialParity {
  none('NONE', '无校验 (8N1)', 'N', 0x01),
  even('EVEN', '偶校验 (8E1)', 'E', 0x03),
  odd('ODD', '奇校验 (8O1)', 'O', 0x02);

  const SerialParity(this.atValue, this.label, this.short, this.headerValue);

  /// 兼容旧字段（历史 JSON / 旧文档引用），新逻辑不使用 AT 指令
  final String atValue;
  final String label;
  final String short;

  /// 数熵 4 字节串口头中"校验位"字节的取值：01=无 / 02=奇 / 03=偶
  final int headerValue;
}

/// 数熵 ED-N2 支持的波特率（4 字节串口头第 2 字节 01~08）
const kSupportedBaudRates = [
  1200, 2400, 4800, 9600, 19200, 38400, 57600, 115200,
];

/// 将波特率映射为数熵串口头的取值（1~8）；不支持的波特率返回 null
int? baudHeaderValue(int baud) {
  const map = <int, int>{
    1200: 0x01,
    2400: 0x02,
    4800: 0x03,
    9600: 0x04,
    19200: 0x05,
    38400: 0x06,
    57600: 0x07,
    115200: 0x08,
  };
  return map[baud];
}

/// 数据位 7/8 → 串口头取值 01/02
int dataBitsHeaderValue(int dataBits) => dataBits == 7 ? 0x01 : 0x02;

/// 停止位 1/2 → 串口头取值 01/02
int stopBitsHeaderValue(int stopBits) => stopBits == 2 ? 0x02 : 0x01;

/// 电表配置
class MeterConfig {
  final String id;
  final String name;
  final ProtocolType protocol;
  final int baudRate;
  final String address;   // DL/T645: 12位十六进制表号；Modbus: 1~247 十进制从站号
  final int register;     // Modbus: 起始寄存器地址；DL/T645 忽略
  final int registerCount; // Modbus: 读取寄存器数量
  final SerialParity parity; // 串口校验位，国网表通常为 even(8E1)
  final int dataBits;  // 串口数据位 7/8，数熵串口头第1字节
  final int stopBits;  // 串口停止位 1/2，数熵串口头第4字节

  const MeterConfig({
    required this.id,
    required this.name,
    required this.protocol,
    required this.baudRate,
    required this.address,
    this.register = 0,
    this.registerCount = 2,
    this.parity = SerialParity.even,
    this.dataBits = 8,
    this.stopBits = 1,
  });

  MeterConfig copyWith({
    String? name,
    ProtocolType? protocol,
    int? baudRate,
    String? address,
    int? register,
    int? registerCount,
    SerialParity? parity,
    int? dataBits,
    int? stopBits,
  }) {
    return MeterConfig(
      id: id,
      name: name ?? this.name,
      protocol: protocol ?? this.protocol,
      baudRate: baudRate ?? this.baudRate,
      address: address ?? this.address,
      register: register ?? this.register,
      registerCount: registerCount ?? this.registerCount,
      parity: parity ?? this.parity,
      dataBits: dataBits ?? this.dataBits,
      stopBits: stopBits ?? this.stopBits,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'protocol': protocol.name,
        'baudRate': baudRate,
        'address': address,
        'register': register,
        'registerCount': registerCount,
        'parity': parity.name,
        'dataBits': dataBits,
        'stopBits': stopBits,
      };

  factory MeterConfig.fromJson(Map<String, dynamic> json) {
    return MeterConfig(
      id: json['id'] as String,
      name: json['name'] as String,
      protocol: ProtocolType.values.firstWhere(
        (p) => p.name == json['protocol'],
        orElse: () => ProtocolType.dlt645,
      ),
      baudRate: json['baudRate'] as int,
      address: json['address'] as String,
      register: json['register'] as int? ?? 0,
      registerCount: json['registerCount'] as int? ?? 2,
      parity: SerialParity.values.firstWhere(
        (p) => p.name == json['parity'],
        orElse: () => SerialParity.even, // 旧数据兼容：默认偶校验
      ),
      dataBits: json['dataBits'] as int? ?? 8,
      stopBits: json['stopBits'] as int? ?? 1,
    );
  }
}

/// 单条读数项
class ReadingItem {
  final String code;   // 数据标识 / 寄存器地址
  final String name;
  final double value;
  final String unit;

  const ReadingItem({
    required this.code,
    required this.name,
    required this.value,
    required this.unit,
  });

  Map<String, dynamic> toJson() => {
        'code': code,
        'name': name,
        'value': value,
        'unit': unit,
      };

  factory ReadingItem.fromJson(Map<String, dynamic> json) => ReadingItem(
        code: json['code'] as String,
        name: json['name'] as String,
        value: (json['value'] as num).toDouble(),
        unit: json['unit'] as String,
      );
}

/// 一次抄表记录
class ReadingRecord {
  final String id;
  final String meterId;
  final String meterName;
  final DateTime timestamp;
  final List<ReadingItem> items;
  final bool success;
  final String? error;

  const ReadingRecord({
    required this.id,
    required this.meterId,
    required this.meterName,
    required this.timestamp,
    required this.items,
    this.success = true,
    this.error,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'meterId': meterId,
        'meterName': meterName,
        'timestamp': timestamp.toIso8601String(),
        'items': items.map((e) => e.toJson()).toList(),
        'success': success,
        'error': error,
      };

  factory ReadingRecord.fromJson(Map<String, dynamic> json) => ReadingRecord(
        id: json['id'] as String,
        meterId: json['meterId'] as String,
        meterName: json['meterName'] as String,
        timestamp: DateTime.parse(json['timestamp'] as String),
        items: (json['items'] as List)
            .map((e) => ReadingItem.fromJson(e as Map<String, dynamic>))
            .toList(),
        success: json['success'] as bool? ?? true,
        error: json['error'] as String?,
      );
}
