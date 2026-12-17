/// 应用配置：合并"连接页"的链路/串口/寻址/加密机参数。
/// 对应 Swift AssetSetterIOS 的 AppConfig。
class AppConfig {
  // 加密机（远程 TCP）
  String tcpHost;
  int tcpPort;
  String encryptHost;
  int encryptPort;
  int encryptTimeoutMs;

  // 链路
  int timeoutMs;
  int retries;

  // 串口帧格式
  int baudrate;
  int dataBits;
  String parity; // N / E / O
  int stopBits;

  // 是否允许下发 AT 配置指令 + 认证密码
  bool adapterATEnabled;
  String adapterAuthPassword;

  // 寻址
  int logicalAddress;
  String currentAddress;
  String meterNo;
  String ca; // 2 位十六进制
  String securityMode;

  // 资产号写入策略
  bool assetCodePadLeft;
  bool assetCodeAllowEmpty;

  AppConfig({
    this.tcpHost = '183.129.139.220',
    this.tcpPort = 9009,
    this.encryptHost = '183.129.139.220',
    this.encryptPort = 9009,
    this.encryptTimeoutMs = 10000,
    this.timeoutMs = 10000,
    this.retries = 3,
    this.baudrate = 2400,
    this.dataBits = 8,
    this.parity = 'E',
    this.stopBits = 1,
    this.adapterATEnabled = true,
    this.adapterAuthPassword = '123456',
    this.logicalAddress = 0,
    this.currentAddress = '111111111111',
    this.meterNo = '111111111111',
    this.ca = 'A0',
    this.securityMode = 'manage',
    this.assetCodePadLeft = false,
    this.assetCodeAllowEmpty = false,
  });

  String get serialSummary => '$baudrate ${dataBits}${parity}$stopBits';

  /// 参数校验，返回错误列表；空列表代表合法。
  List<String> validate() {
    final e = <String>[];
    if (tcpHost.trim().isEmpty) e.add('TCP 地址不能为空');
    if (encryptHost.trim().isEmpty) e.add('加密机主机不能为空');
    if (tcpPort <= 0 || tcpPort > 65535) e.add('TCP 端口无效');
    if (encryptPort <= 0 || encryptPort > 65535) e.add('加密机端口无效');
    if (encryptTimeoutMs <= 0) e.add('加密机超时必须大于 0');
    if (timeoutMs <= 0) e.add('超时必须大于 0');
    if (retries < 0) e.add('重发次数不能为负数');
    if (ca.length != 2) e.add('CA 应为 2 位十六进制（如 A0）');
    if (baudrate < 300 || baudrate > 921600) e.add('波特率应在 300–921600 之间');
    if (![7, 8].contains(dataBits)) e.add('数据位只能是 7 或 8（国网规范为 8 位）');
    if (!['N', 'E', 'O'].contains(parity.toUpperCase())) e.add('校验位只能是 N / E / O');
    if (![1, 2].contains(stopBits)) e.add('停止位只能是 1 或 2');
    return e;
  }

  Map<String, dynamic> toJson() => {
        'tcpHost': tcpHost, 'tcpPort': tcpPort,
        'encryptHost': encryptHost, 'encryptPort': encryptPort,
        'encryptTimeoutMs': encryptTimeoutMs,
        'timeoutMs': timeoutMs, 'retries': retries,
        'baudrate': baudrate, 'dataBits': dataBits, 'parity': parity,
        'stopBits': stopBits,
        'adapterATEnabled': adapterATEnabled, 'adapterAuthPassword': adapterAuthPassword,
        'logicalAddress': logicalAddress, 'currentAddress': currentAddress,
        'meterNo': meterNo, 'ca': ca, 'securityMode': securityMode,
        'assetCodePadLeft': assetCodePadLeft, 'assetCodeAllowEmpty': assetCodeAllowEmpty,
      };

  factory AppConfig.fromJson(Map<String, dynamic> j) => AppConfig(
        tcpHost: j['tcpHost'] ?? '183.129.139.220',
        tcpPort: j['tcpPort'] ?? 9009,
        encryptHost: j['encryptHost'] ?? '183.129.139.220',
        encryptPort: j['encryptPort'] ?? 9009,
        encryptTimeoutMs: j['encryptTimeoutMs'] ?? 10000,
        timeoutMs: j['timeoutMs'] ?? 10000,
        retries: j['retries'] ?? 3,
        baudrate: j['baudrate'] ?? 2400,
        // 数熵串口头只认 7/8 位，旧配置里若有 5/6 位则归正为国网标准的 8 位
        dataBits: ([7, 8].contains(j['dataBits'])) ? j['dataBits'] as int : 8,
        parity: j['parity'] ?? 'E',
        stopBits: j['stopBits'] ?? 1,
        adapterATEnabled: j['adapterATEnabled'] ?? true,
        adapterAuthPassword: j['adapterAuthPassword'] ?? '123456',
        logicalAddress: j['logicalAddress'] ?? 0,
        currentAddress: j['currentAddress'] ?? '111111111111',
        meterNo: j['meterNo'] ?? '111111111111',
        ca: j['ca'] ?? 'A0',
        securityMode: j['securityMode'] ?? 'manage',
        assetCodePadLeft: j['assetCodePadLeft'] ?? false,
        assetCodeAllowEmpty: j['assetCodeAllowEmpty'] ?? false,
      );

  static const baudrateOptions = [300, 600, 1200, 2400, 4800, 7200, 9600,
    14400, 19200, 38400, 57600, 115200, 230400, 460800];
  // 数熵 ED-N2 串口头仅支持 7/8 位；国网 DL/T645、DL/T698 电表统一为 8 位
  static const dataBitsOptions = [7, 8];

  // 国网规约的标准串口参数（位格式均为 8E1，仅默认波特率不同）
  // DL/T645-2007：缺省 2400bps（Q/GDW354-2012）
  // DL/T698.45：国网新一代智能表，默认 9600bps
  static const int baud645 = 2400;
  static const int baud698 = 9600;
  static const parityOptions = ['N', 'E', 'O'];
  static const stopBitsOptions = [1, 2];

  /// 数熵 4 字节串口头里的校验位值：N=0x01 / O=0x02 / E=0x03。
  static int parityHeader(String p) {
    switch (p.toUpperCase()) {
      case 'E': return 0x03;
      case 'O': return 0x02;
      default: return 0x01;
    }
  }

  static String parityLabel(String p) {
    switch (p.toUpperCase()) {
      case 'N': return 'N 无校验';
      case 'E': return 'E 偶校验';
      case 'O': return 'O 奇校验';
      default: return p;
    }
  }
}

/// 本次写入目标。空字符串代表"保持当前值"。
class AssetTargets {
  String meterNo;
  String assetCode;
  String newCommAddress;

  AssetTargets({this.meterNo = '', this.assetCode = '', this.newCommAddress = ''});

  bool get writesMeterNo => meterNo.trim().isNotEmpty;
  bool get writesAssetCode => assetCode.trim().isNotEmpty;
  bool get writesCommAddress => newCommAddress.trim().isNotEmpty;

  String? validationFailure(AppConfig config) {
    if (!writesAssetCode && !config.assetCodeAllowEmpty) {
      return '新资产号为空会写空资产号；请填写资产号，或勾选"允许将资产号写为空"。';
    }
    if (writesMeterNo && meterNo.replaceAll(RegExp(r'\D'), '').length < 4) {
      return '新表号至少需要 4 位数字。';
    }
    if (writesCommAddress) {
      final n = newCommAddress.replaceAll(RegExp(r'\D'), '').length;
      if (n < 6 || n > 12) return '新通信地址应为 6–12 位数字（当前 $n 位）。';
    }
    if (writesAssetCode && assetCode.length > 32) {
      return '资产号不能超过 32 字节。';
    }
    return null;
  }
}

/// 步骤状态
enum StepStatus { pending, running, done, failed }

/// 一步工作流定义
class StepDefinition {
  final String key;
  final String title;
  final String detail;
  const StepDefinition(this.key, this.title, this.detail);
}

/// 9 步工作流（对齐 Swift WorkflowSteps + HTML 预览的 STEPS）
class WorkflowSteps {
  static const all = <StepDefinition>[
    StepDefinition('read_address', '连接电表 / 读通信地址', '打开链路，读取当前通信地址'),
    StepDefinition('read_esam', '读 ESAM 信息', '获取 ESAM 号、表号、密钥版本、KeyState、ASCTR'),
    StepDefinition('connect', '建立应用链接', '加密机初始化会话，表端连接，验证会话'),
    StepDefinition('write_meter', '写表号', '40020200，ESAM 写入，Action F1000400'),
    StepDefinition('write_asset', '写资产号', '41030200，visible-string(SIZE(32))'),
    StepDefinition('write_comm', '写通信地址', '40010200，成功后切换到新地址'),
    StepDefinition('verify', '回读确认', '使用新地址回读表号、资产号、通信地址'),
  ];

  static int indexOf(String key) => all.indexWhere((s) => s.key == key);
}

/// 一条快捷帧（调试台）
class QuickFrame {
  String id;
  String name;
  String body;
  String channel; // data / at
  bool isHex;
  bool builtin;

  QuickFrame({
    String? id,
    required this.name,
    required this.body,
    this.channel = 'data',
    this.isHex = true,
    this.builtin = false,
  }) : id = id ?? DateTime.now().microsecondsSinceEpoch.toString();

  bool get isAT => channel == 'at';

  Map<String, dynamic> toJson() => {
        'id': id, 'name': name, 'body': body,
        'channel': channel, 'isHex': isHex, 'builtin': builtin,
      };

  factory QuickFrame.fromJson(Map<String, dynamic> j) => QuickFrame(
        id: j['id'], name: j['name'] ?? '', body: j['body'] ?? '',
        channel: j['channel'] ?? 'data',
        isHex: j['isHex'] ?? true, builtin: j['builtin'] ?? false,
      );
}

/// 调试台收发记录
class MonitorEntry {
  final String id;
  final DateTime time;
  final String dir; // 发 / 收
  final String hex;
  final String note;

  MonitorEntry({
    String? id,
    DateTime? time,
    required this.dir,
    required this.hex,
    this.note = '',
  })  : id = id ?? DateTime.now().microsecondsSinceEpoch.toString(),
        time = time ?? DateTime.now();

  int get count => hex.replaceAll(RegExp(r'\s'), '').length ~/ 2;
}

/// 工作流日志条目
class StepLog {
  final String id;
  final DateTime time;
  final String name;
  final String message;
  final bool success;
  StepLog({
    String? id,
    DateTime? time,
    required this.name,
    required this.message,
    this.success = true,
  })  : id = id ?? DateTime.now().microsecondsSinceEpoch.toString(),
        time = time ?? DateTime.now();
}

/// 原始报文
class RawFrame {
  final String id;
  final DateTime time;
  final String direction; // 发 / 收
  final String label;
  final String hex;
  RawFrame({
    String? id,
    DateTime? time,
    required this.direction,
    required this.label,
    required this.hex,
  })  : id = id ?? DateTime.now().microsecondsSinceEpoch.toString(),
        time = time ?? DateTime.now();
}

/// 验收台账记录
class LedgerEntry {
  final String id;
  final DateTime time;
  final String region;
  final String meterNo;
  final String assetBefore;
  final String assetAfter;
  final String commBefore;
  final String commAfter;

  LedgerEntry({
    String? id,
    DateTime? time,
    required this.region,
    required this.meterNo,
    required this.assetBefore,
    required this.assetAfter,
    this.commBefore = '',
    this.commAfter = '',
  })  : id = id ?? DateTime.now().microsecondsSinceEpoch.toString(),
        time = time ?? DateTime.now();

  Map<String, dynamic> toJson() => {
        'id': id, 'time': time.toIso8601String(), 'region': region,
        'meterNo': meterNo, 'assetBefore': assetBefore, 'assetAfter': assetAfter,
        'commBefore': commBefore, 'commAfter': commAfter,
      };

  factory LedgerEntry.fromJson(Map<String, dynamic> j) => LedgerEntry(
        id: j['id'],
        time: DateTime.tryParse(j['time'] ?? '') ?? DateTime.now(),
        region: j['region'] ?? '', meterNo: j['meterNo'] ?? '',
        assetBefore: j['assetBefore'] ?? '', assetAfter: j['assetAfter'] ?? '',
        commBefore: j['commBefore'] ?? '', commAfter: j['commAfter'] ?? '',
      );
}
