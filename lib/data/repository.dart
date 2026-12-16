import 'dart:convert';

import 'package:hive/hive.dart';
import 'package:path_provider/path_provider.dart';

import '../models/meter.dart';

/// 本地数据仓库（基于 Hive，以 JSON 字符串存储，无需生成 TypeAdapter）
class Repository {
  static const String _settingsBox = 'settings';
  static const String _metersBox = 'meters';
  static const String _recordsBox = 'records';

  static final Repository instance = Repository._internal();
  Repository._internal();

  bool _initialized = false;

  Future<void> init() async {
    if (_initialized) return;
    final dir = await getApplicationDocumentsDirectory();
    Hive.init(dir.path);
    await Hive.openBox<String>(_settingsBox);
    await Hive.openBox<String>(_metersBox);
    await Hive.openBox<String>(_recordsBox);
    _initialized = true;
  }

  Box<String> get _settings => Hive.box<String>(_settingsBox);
  Box<String> get _meters => Hive.box<String>(_metersBox);
  Box<String> get _records => Hive.box<String>(_recordsBox);

  // ---------- 电表配置 ----------

  List<MeterConfig> getAllMeters() {
    return _meters.values
        .map((json) => MeterConfig.fromJson(jsonDecode(json) as Map<String, dynamic>))
        .toList();
  }

  Future<void> saveMeter(MeterConfig meter) async {
    await _meters.put(meter.id, jsonEncode(meter.toJson()));
  }

  Future<void> deleteMeter(String id) async {
    await _meters.delete(id);
  }

  // ---------- 抄表记录 ----------

  List<ReadingRecord> getAllRecords() {
    final list = _records.values
        .map((json) => ReadingRecord.fromJson(jsonDecode(json) as Map<String, dynamic>))
        .toList();
    list.sort((a, b) => b.timestamp.compareTo(a.timestamp));
    return list;
  }

  List<ReadingRecord> getRecordsForMeter(String meterId) {
    return getAllRecords().where((r) => r.meterId == meterId).toList();
  }

  Future<void> saveRecord(ReadingRecord record) async {
    await _records.put(record.id, jsonEncode(record.toJson()));
  }

  Future<void> deleteRecord(String id) async {
    await _records.delete(id);
  }

  Future<void> clearRecords() async {
    await _records.clear();
  }

  // ---------- 设置 ----------

  String? getSetting(String key) => _settings.get(key);

  Future<void> setSetting(String key, String value) async {
    await _settings.put(key, value);
  }
}
