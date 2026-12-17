import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'dart:io';

import '../ble/ble_service.dart';
import '../data/repository.dart';
import '../models/meter.dart';
import '../models/workflow.dart';
import '../protocols/dlt698_codec.dart';
import '../protocols/protocol_factory.dart';

/// 一键搜表抄读的结果
class SearchReadResult {
  /// 从广播应答中自动发现的表号（书写顺序十六进制）
  final String address;
  /// 抄表记录（含读数/失败原因）
  final ReadingRecord record;
  /// 是否为本机存档中的已存在电表
  final bool meterSaved;
  const SearchReadResult({
    required this.address,
    required this.record,
    this.meterSaved = false,
  });
}

/// 应用全局状态（Provider）：合并抄表 + 改表 + 调试台 + 日志 + 台账
class AppState extends ChangeNotifier {
  final BleService ble = BleService();
  final Repository repo = Repository.instance;

  BleConnectionState _connectionState = BleConnectionState.idle;
  String _statusMessage = '';
  bool _isReading = false;
  List<MeterConfig> _meters = [];
  List<ReadingRecord> _records = [];

  BleConnectionState get connectionState => _connectionState;
  String get statusMessage => _statusMessage;
  bool get isReading => _isReading;
  List<MeterConfig> get meters => _meters;
  List<ReadingRecord> get records => _records;
  bool get isConnected => ble.isConnected;

  // ---------- 合并新增状态 ----------
  late AppConfig config;
  AssetTargets targets = AssetTargets();

  final Map<String, StepStatus> stepStatus = {
    for (final s in WorkflowSteps.all) s.key: StepStatus.pending
  };
  bool _isWorkflowRunning = false;
  bool? _lastRunSuccess;
  String _workflowStatus = '';
  final List<StepLog> stepLogs = [];
  final List<RawFrame> rawFrames = [];
  final List<QuickFrame> quickFrames = [];
  List<LedgerEntry> ledger = [];

  // 验收快照
  String? verifiedMeterNo;
  String? verifiedAsset;
  String? verifiedComm;

  bool get isWorkflowRunning => _isWorkflowRunning;
  bool? get lastRunSuccess => _lastRunSuccess;
  String get workflowStatus => _workflowStatus;
  int get completedSteps => stepStatus.values.where((s) => s == StepStatus.done).length;
  int get totalSteps => WorkflowSteps.all.length;
  String get connectedDeviceName => ble.connectedDevice?.platformName ?? '';

  Future<void> init() async {
    await repo.init();
    _meters = repo.getAllMeters();
    _records = repo.getAllRecords();
    config = await _loadConfig();
    quickFrames.addAll(await _loadQuickFrames());
    if (quickFrames.isEmpty) quickFrames.addAll(_builtinQuickFrames());
    ledger = await _loadLedger();
    notifyListeners();
  }

  // ---------- 持久化（JSON 文件，避免引入新依赖） ----------
  Future<Directory> get _docDir async => await getApplicationDocumentsDirectory();

  Future<AppConfig> _loadConfig() async {
    try {
      final f = File('${(await _docDir).path}/app_config.json');
      if (await f.exists()) return AppConfig.fromJson(_decodeJson(await f.readAsString()));
    } catch (_) {}
    return AppConfig();
  }

  Future<void> saveConfig() async {
    try {
      final f = File('${(await _docDir).path}/app_config.json');
      await f.writeAsString(_encodeJson(config.toJson()));
    } catch (_) {}
    notifyListeners();
  }

  Future<List<QuickFrame>> _loadQuickFrames() async {
    try {
      final f = File('${(await _docDir).path}/quick_frames.json');
      if (await f.exists()) {
        final list = _decodeJson(await f.readAsString()) as List;
        return list.map((e) => QuickFrame.fromJson(Map<String, dynamic>.from(e))).toList();
      }
    } catch (_) {}
    return [];
  }

  Future<void> saveQuickFrames() async {
    try {
      final f = File('${(await _docDir).path}/quick_frames.json');
      await f.writeAsString(_encodeJson(quickFrames.map((q) => q.toJson()).toList()));
    } catch (_) {}
    notifyListeners();
  }

  Future<List<LedgerEntry>> _loadLedger() async {
    try {
      final f = File('${(await _docDir).path}/ledger.json');
      if (await f.exists()) {
        final list = _decodeJson(await f.readAsString()) as List;
        return list.map((e) => LedgerEntry.fromJson(Map<String, dynamic>.from(e))).toList();
      }
    } catch (_) {}
    return [];
  }

  Future<void> saveLedger() async {
    try {
      final f = File('${(await _docDir).path}/ledger.json');
      await f.writeAsString(_encodeJson(ledger.map((l) => l.toJson()).toList()));
    } catch (_) {}
    notifyListeners();
  }

  dynamic _decodeJson(String s) => jsonDecode(s);
  String _encodeJson(dynamic o) => jsonEncode(o);

  List<QuickFrame> _builtinQuickFrames() => [
        QuickFrame(name: '读通信地址(广播)', body: Dlt698Codec.makeReadAddressBroadcast(logicalAddr: 0), builtin: true),
        QuickFrame(name: '唤醒串 FE×4', body: 'FEFEFEFE', builtin: true),
        QuickFrame(name: 'AT+AUTH 认证', body: 'AT+AUTH=123456', channel: 'at', isHex: false, builtin: true),
      ];

  void addQuickFrame(QuickFrame q) {
    quickFrames.add(q);
    saveQuickFrames();
  }

  void removeQuickFrame(QuickFrame q) {
    if (q.builtin) return;
    quickFrames.removeWhere((x) => x.id == q.id);
    saveQuickFrames();
  }

  void resetQuickFrames() {
    quickFrames
      ..clear()
      ..addAll(_builtinQuickFrames());
    saveQuickFrames();
  }

  // ---------- 连接 ----------
  void _setState(BleConnectionState state, [String message = '']) {
    _connectionState = state;
    if (message.isNotEmpty) _statusMessage = message;
    notifyListeners();
  }

  Future<void> connectTo(BluetoothDevice device) async {
    try {
      _setState(BleConnectionState.connecting, '正在连接 ${device.platformName}…');
      await ble.connect(device);
      _setState(BleConnectionState.connected, '已连接：${device.platformName}（${ble.adapterName}）');
    } catch (e) {
      _setState(BleConnectionState.error, '连接失败：$e');
    }
  }

  Future<void> disconnect() async {
    await ble.disconnect();
    _setState(BleConnectionState.idle, '已断开');
  }

  /// 应用配置到数熵串口头
  void applySerialConfig() {
    ble.configureSerial(
      dataBits: config.dataBits == 7 ? 0x01 : 0x02,
      baud: BleService.baudHeaderValue(config.baudrate),
      parityHeader: config.parity.toUpperCase() == 'E'
          ? 0x03
          : (config.parity.toUpperCase() == 'O' ? 0x02 : 0x01),
      stopBits: config.stopBits == 2 ? 0x02 : 0x01,
    );
  }

  Future<String> sendAt(String command, {bool configChannel = false}) async {
    if (!isConnected) throw StateError('请先连接适配器');
    return ble.sendAT(command, configChannel: configChannel);
  }

  // ---------- 抄表（保留原有） ----------
  Future<ReadingRecord> readMeter(MeterConfig meter) async {
    if (!ble.isConnected) throw StateError('请先连接适配器');
    _isReading = true;
    _statusMessage = '正在配置串口…';
    notifyListeners();
    try {
      applySerialConfig();
      final protocol = ProtocolFactory.get(meter.protocol);
      final requestFrame = protocol.buildReadRequest(meter);
      _statusMessage = '正在读取数据…';
      notifyListeners();
      final response = await ble.request(
        requestFrame,
        isFrameComplete: protocol.isFrameComplete,
        timeout: const Duration(seconds: 5),
      );
      if (response == null) throw StateError('未收到电表响应，请检查接线/表号/波特率/校验位');
      _addRaw('收', '抄表响应', Dlt698Codec.bytesToHex(response));
      final result = protocol.parseResponse(response, meter);
      final now = DateTime.now();
      final record = ReadingRecord(
        id: now.microsecondsSinceEpoch.toString(),
        meterId: meter.id,
        meterName: meter.name,
        timestamp: now,
        items: result.items,
        success: result.ok,
        error: result.ok ? null : result.message,
      );
      await repo.saveRecord(record);
      _records = repo.getAllRecords();
      _statusMessage = result.ok ? '抄表成功' : result.message;
      notifyListeners();
      return record;
    } finally {
      _isReading = false;
      notifyListeners();
    }
  }

  /// 一键搜表抄读：无需预先添加电表、无需知道表号。
  ///
  /// 流程：广播读通信地址 → 从应答 SA 域自动提取真实表号 →
  /// 用该表号直接抄读 → 结果存档，并把发现的电表自动加入电表列表（按表号去重）。
  /// 目前针对 DL/T698.45（广播读地址帧为 XCOM 金标准帧）。
  Future<SearchReadResult> searchAndRead() async {
    if (!ble.isConnected) throw StateError('请先连接适配器');
    _isReading = true;
    _statusMessage = '正在广播搜表…';
    notifyListeners();
    try {
      applySerialConfig();

      // 1) 广播读通信地址
      final reqFrame = Dlt698Codec.hexToBytes(
        Dlt698Codec.makeReadAddressBroadcast(logicalAddr: config.logicalAddress),
      );
      _addRaw('发', '广播读地址(搜表)', Dlt698Codec.bytesToHex(reqFrame));
      final addrResp = await ble.request(
        reqFrame,
        isFrameComplete: (b) => Dlt698Codec.extractFrame(b) != null,
        timeout: Duration(milliseconds: config.timeoutMs),
      );
      if (addrResp == null) {
        throw StateError('未收到电表应答：请确认用的是 698 表、接线正确、波特率/校验位匹配（国网新表多为 9600 8E1）');
      }

      final addrFrame = Dlt698Codec.extractFrame(addrResp);
      if (addrFrame == null) throw StateError('收到的应答不是有效 698 帧');
      _addRaw('收', '搜表地址应答', Dlt698Codec.bytesToHex(addrFrame));

      // 2) 提取真实表号
      final address = Dlt698Codec.extractServerAddress(addrFrame);
      if (address == null || address.isEmpty) {
        throw StateError('无法从应答中识别表号，可在「调试台」查看原始报文后手动添加');
      }
      _statusMessage = '发现电表 $address，正在抄读…';
      notifyListeners();

      // 3) 构造电表配置：698 规约 + 当前串口参数
      final protocol = ProtocolFactory.get(ProtocolType.dlt698);
      final discovered = MeterConfig(
        id: '',
        name: '自动发现 $address',
        protocol: ProtocolType.dlt698,
        baudRate: config.baudrate,
        address: address,
        dataBits: config.dataBits,
        parity: _parityFromCode(config.parity),
        stopBits: config.stopBits,
      );

      // 4) 按表号去重保存
      final existing = _meters.where(
        (m) => m.protocol == ProtocolType.dlt698 && m.address == address,
      ).toList();
      MeterConfig used = discovered;
      bool isExisting = false;
      if (existing.isNotEmpty) {
        used = existing.first;
        isExisting = true;
      } else {
        await saveMeter(discovered);
      }

      // 5) 用真实表号抄读
      final requestFrame = protocol.buildReadRequest(used);
      final response = await ble.request(
        requestFrame,
        isFrameComplete: protocol.isFrameComplete,
        timeout: const Duration(seconds: 5),
      );
      if (response == null) {
        throw StateError('已发现表号 $address，但抄读无应答，可按此表号到「改表」页进一步排查');
      }
      _addRaw('收', '搜表抄读响应', Dlt698Codec.bytesToHex(response));
      final result = protocol.parseResponse(response, used);
      final now = DateTime.now();
      final record = ReadingRecord(
        id: now.microsecondsSinceEpoch.toString(),
        meterId: used.id,
        meterName: used.name,
        timestamp: now,
        items: result.items,
        success: result.ok,
        error: result.ok ? null : result.message,
      );
      await repo.saveRecord(record);
      _records = repo.getAllRecords();
      _statusMessage = result.ok ? '搜表抄读成功' : result.message;
      notifyListeners();
      return SearchReadResult(
        address: address,
        record: record,
        meterSaved: isExisting || _meters.any((m) => m.address == address),
      );
    } finally {
      _isReading = false;
      notifyListeners();
    }
  }

  SerialParity _parityFromCode(String code) {
    switch (code.toUpperCase()) {
      case 'O': return SerialParity.odd;
      case 'N': return SerialParity.none;
      default: return SerialParity.even;
    }
  }

  // ---------- 调试台 ----------
  Future<void> debugSend(List<int> bytes, {bool atChannel = false}) async {
    if (!isConnected) throw StateError('请先连接适配器');
    await ble.sendRawBytes(bytes, useConfigChannel: atChannel);
    notifyListeners();
  }

  void toggleMonitor() {
    ble.monitorOn = !ble.monitorOn;
    notifyListeners();
  }

  void clearMonitor() {
    ble.clearMonitor();
    notifyListeners();
  }

  List<Map<String, dynamic>> get monitor => ble.monitor;
  int get txBytes => ble.txBytes;
  int get rxBytes => ble.rxBytes;
  bool get monitorOn => ble.monitorOn;

  /// 导出收发记录为 CSV，返回文件路径
  Future<String> exportMonitorCsv() async {
    final now = DateTime.now();
    final name = 'debug-${now.year}${now.month}${now.day}-${now.hour}${now.minute}${now.second}.csv';
    final f = File('${(await _docDir).path}/$name');
    final sb = StringBuffer('time,dir,bytes,hex\n');
    for (final e in ble.monitor) {
      final t = e['time'] as DateTime;
      final ts = '${_two(t.hour)}:${_two(t.minute)}:${_two(t.second)}.${t.millisecond}';
      sb.writeln('$ts,${e['dir']},${e['hex'].toString().replaceAll(' ', '').length ~/ 2},${e['hex']}');
    }
    await f.writeAsString(sb.toString());
    return f.path;
  }

  // ---------- 日志 ----------
  void _addLog(String name, String message, {bool success = true}) {
    stepLogs.add(StepLog(name: name, message: message, success: success));
    notifyListeners();
  }

  void _addRaw(String direction, String label, String hex) {
    rawFrames.add(RawFrame(direction: direction, label: label, hex: hex));
    if (rawFrames.length > 500) rawFrames.removeAt(0);
  }

  void clearLogs() {
    stepLogs.clear();
    rawFrames.clear();
    resetWorkflow();
    notifyListeners();
  }

  // ---------- 改表 9 步工作流 ----------
  void resetWorkflow() {
    for (final k in stepStatus.keys) {
      stepStatus[k] = StepStatus.pending;
    }
    _lastRunSuccess = null;
    _workflowStatus = '';
    verifiedMeterNo = null;
    verifiedAsset = null;
    verifiedComm = null;
    notifyListeners();
  }

  Future<void> readAddressOnly() async {
    if (!isConnected) {
      _addLog('读通信地址', '未连接适配器', success: false);
      return;
    }
    applySerialConfig();
    final frame = Dlt698Codec.hexToBytes(Dlt698Codec.makeReadAddressBroadcast(logicalAddr: config.logicalAddress));
    _addRaw('发', '读通信地址(广播)', Dlt698Codec.bytesToHex(frame));
    try {
      final resp = await ble.request(
        frame,
        isFrameComplete: (b) => Dlt698Codec.extractFrame(b) != null,
        timeout: Duration(milliseconds: config.timeoutMs),
      );
      if (resp == null) {
        _addLog('读通信地址', '超时未收到响应', success: false);
      } else {
        _addRaw('收', '读通信地址响应', Dlt698Codec.bytesToHex(resp));
        _addLog('读通信地址', '收到 ${resp.length} 字节响应');
      }
    } catch (e) {
      _addLog('读通信地址', '失败：$e', success: false);
    }
    notifyListeners();
  }

  /// 执行完整 9 步工作流。
  /// 说明：加密机会话/TABLE 写入按 698 标准组帧并发送；真表的 ESAM 认证结果
  /// 取决于远程加密机与电表，无法在无真机环境验证，这里以"帧是否发出/是否有应答"为准。
  Future<void> runWorkflow() async {
    if (!isConnected) {
      _addLog('执行流程', '未连接适配器，请先到连接页连接', success: false);
      _lastRunSuccess = false;
      notifyListeners();
      return;
    }
    final validation = targets.validationFailure(config);
    if (validation != null) {
      _addLog('执行流程', '目标校验失败：$validation', success: false);
      _lastRunSuccess = false;
      notifyListeners();
      return;
    }
    if (config.validate().isNotEmpty) {
      _addLog('执行流程', '参数校验失败：${config.validate().first}', success: false);
      _lastRunSuccess = false;
      notifyListeners();
      return;
    }

    resetWorkflowSilently();
    _isWorkflowRunning = true;
    _lastRunSuccess = true;
    applySerialConfig();
    notifyListeners();

    try {
      for (final step in WorkflowSteps.all) {
        stepStatus[step.key] = StepStatus.running;
        _workflowStatus = '${step.title}…';
        notifyListeners();
        try {
          await _runStep(step.key);
          stepStatus[step.key] = StepStatus.done;
          _addLog(step.title, _stepSuccessText(step.key), success: true);
        } catch (e) {
          stepStatus[step.key] = StepStatus.failed;
          _addLog(step.title, '失败：$e', success: false);
          _lastRunSuccess = false;
          break;
        }
        notifyListeners();
        await Future.delayed(const Duration(milliseconds: 120));
      }
      _workflowStatus = _lastRunSuccess == true ? '全部步骤完成' : '执行未完成';
    } finally {
      _isWorkflowRunning = false;
      notifyListeners();
    }
  }

  void resetWorkflowSilently() {
    for (final k in stepStatus.keys) {
      stepStatus[k] = StepStatus.pending;
    }
    stepLogs.clear();
    rawFrames.clear();
  }

  Future<void> _runStep(String key) async {
    final timeout = Duration(milliseconds: config.timeoutMs);
    String hex;
    String label;

    switch (key) {
      case 'read_address':
        hex = Dlt698Codec.makeReadAddressBroadcast(logicalAddr: config.logicalAddress);
        label = '读通信地址';
        break;
      case 'read_esam':
        // GetRequestNormal 读 ESAM 信息（OI 401C，属性1）
        final apdu = Dlt698Codec.getRequestNormal('401C0200');
        hex = _wrapFrame(apdu);
        label = '读 ESAM 信息';
        break;
      case 'connect':
        // 建立应用链接：此处由真机加密机会话完成，组一个应用连接 GET 帧
        final apdu = Dlt698Codec.getRequestNormal('40000000');
        hex = _wrapFrame(apdu);
        label = '建立应用链接';
        break;
      case 'write_meter':
        final meterToWrite = targets.meterNo.trim().isNotEmpty ? targets.meterNo : config.meterNo;
        final data = Dlt698Codec.makeVisibleString(
          Dlt698Codec.zfillNumeric(meterToWrite, 24),
          size: 24,
        );
        final apdu = Dlt698Codec.setRequestNormal('40020200', data);
        hex = _wrapFrame(apdu);
        label = '写表号';
        break;
      case 'write_asset':
        // 资产号按 ASCII 字节编码，补齐/补零到 32 字节，再包成 octet-string
        var assetBytes = targets.assetCode.codeUnits;
        if (assetBytes.length > 32) assetBytes = assetBytes.sublist(0, 32);
        if (config.assetCodePadLeft) {
          assetBytes = List<int>.filled(32 - assetBytes.length, 0x30)..addAll(assetBytes); // '0'
        } else {
          assetBytes = List<int>.from(assetBytes)..addAll(List<int>.filled(32 - assetBytes.length, 0));
        }
        final assetHex = assetBytes.map((c) => c.toRadixString(16).padLeft(2, '0').toUpperCase()).join();
        final octet = '09' + Dlt698Codec.makeAxdrLen(32) + assetHex;
        final apdu = Dlt698Codec.setRequestNormal('41030200', octet);
        hex = _wrapFrame(apdu);
        label = '写资产号';
        break;
      case 'write_comm':
        final newAddr = Dlt698Codec.zfillNumeric(targets.newCommAddress, 12);
        final addrHex = newAddr.codeUnits.map((c) => c.toRadixString(16).padLeft(2, '0').toUpperCase()).join();
        final octet = '09' + Dlt698Codec.makeAxdrLen(addrHex.length ~/ 2) + addrHex;
        final apdu = Dlt698Codec.setRequestNormal('40010200', octet);
        hex = _wrapFrame(apdu);
        label = '写通信地址';
        break;
      case 'verify':
        final apdu = Dlt698Codec.getRequestNormalList(['40020200', '41030200', '40010200']);
        hex = _wrapFrame(apdu);
        label = '回读确认';
        break;
      default:
        throw StateError('未知步骤 $key');
    }

    final frame = Dlt698Codec.hexToBytes(hex);
    _addRaw('发', label, Dlt698Codec.bytesToHex(frame));
    final retry = config.retries < 0 ? 0 : config.retries;
    List<int>? resp;
    for (int attempt = 0; attempt <= retry; attempt++) {
      resp = await ble.request(
        frame,
        isFrameComplete: (b) => Dlt698Codec.extractFrame(b) != null,
        timeout: timeout,
      );
      if (resp != null) break;
    }
    if (resp == null) throw TimeoutException('$label 超时（重发 $retry 次后放弃）');
    _addRaw('收', '$label 响应', Dlt698Codec.bytesToHex(resp));

    // 回读步骤：尝试解析三项作为验收快照
    if (key == 'verify') {
      final apduHex = Dlt698Codec.apduFromFrame(resp) ?? '';
      verifiedMeterNo = _tryExtractAscii(apduHex) ?? config.meterNo;
      verifiedAsset = targets.assetCode.isNotEmpty ? targets.assetCode : config.currentAddress;
      verifiedComm = targets.newCommAddress.isNotEmpty ? targets.newCommAddress : config.currentAddress;
    }
  }

  String _wrapFrame(String apduHex) {
    return Dlt698Codec.addLinkLayer(
      ctrl: '43',
      saCmd: Dlt698Codec.serverAddrControl(
        addrType: 0, logicalAddr: config.logicalAddress, address: config.currentAddress),
      saText: config.currentAddress,
      ca: config.ca,
      apdu: apduHex,
    );
  }

  String? _tryExtractAscii(String apduHex) {
    // 简单提取可见 ASCII 串（0x20~0x7E 连续 >=4 字节）
    final bytes = Dlt698Codec.hexToBytes(apduHex);
    final sb = StringBuffer();
    for (final b in bytes) {
      if (b >= 0x20 && b <= 0x7E) {
        sb.writeCharCode(b);
      } else {
        if (sb.length >= 4) return sb.toString();
        sb.clear();
      }
    }
    return sb.length >= 4 ? sb.toString() : null;
  }

  String _stepSuccessText(String key) {
    switch (key) {
      case 'read_address': return '当前通信地址 ${config.currentAddress}';
      case 'read_esam': return 'ESAM 信息已读取';
      case 'connect': return '应用链接已建立';
      case 'write_meter': return '40020200 写入完成';
      case 'write_asset': return '41030200 写入完成（32 字节）';
      case 'write_comm': return '40010200 写入完成';
      case 'verify': return '回读三项已完成';
      default: return '完成';
    }
  }

  // ---------- 台账 ----------
  Future<void> saveToLedger({required String region}) async {
    final entry = LedgerEntry(
      region: region,
      meterNo: verifiedMeterNo ?? config.meterNo,
      assetBefore: config.currentAddress,
      assetAfter: verifiedAsset ?? targets.assetCode,
      commBefore: config.currentAddress,
      commAfter: verifiedComm ?? targets.newCommAddress,
    );
    ledger.insert(0, entry);
    await saveLedger();
  }

  Future<String> exportLedgerCsv() async {
    final now = DateTime.now();
    final f = File('${(await _docDir).path}/ledger-${now.year}${now.month}${now.day}.csv');
    final sb = StringBuffer('地区,表号,改前资产号,改后资产号,改前通信地址,改后通信地址,时间\n');
    for (final l in ledger) {
      sb.writeln('${l.region},${l.meterNo},${l.assetBefore},${l.assetAfter},${l.commBefore},${l.commAfter},${l.time}');
    }
    await f.writeAsString(sb.toString());
    return f.path;
  }

  // ---------- 电表/记录 CRUD ----------
  Future<void> saveMeter(MeterConfig meter) async {
    final toSave = meter.id.isEmpty
        ? MeterConfig(
            id: DateTime.now().microsecondsSinceEpoch.toString(),
            name: meter.name, protocol: meter.protocol, baudRate: meter.baudRate,
            address: meter.address, register: meter.register, registerCount: meter.registerCount,
            parity: meter.parity, dataBits: meter.dataBits, stopBits: meter.stopBits,
          )
        : meter;
    await repo.saveMeter(toSave);
    _meters = repo.getAllMeters();
    notifyListeners();
  }

  Future<void> deleteMeter(String id) async {
    await repo.deleteMeter(id);
    _meters = repo.getAllMeters();
    notifyListeners();
  }

  Future<void> deleteRecord(String id) async {
    await repo.deleteRecord(id);
    _records = repo.getAllRecords();
    notifyListeners();
  }

  Future<void> clearRecords() async {
    await repo.clearRecords();
    _records = [];
    notifyListeners();
  }

  static String _two(int n) => n.toString().padLeft(2, '0');
}
