import '../models/meter.dart';
import 'dlt645.dart';
import 'dlt698.dart';
import 'modbus.dart';
import 'protocol.dart';

/// 协议工厂：根据规约类型返回对应实现
class ProtocolFactory {
  static final Map<ProtocolType, MeterProtocol> _cache = {
    ProtocolType.dlt645: Dlt645Protocol(),
    ProtocolType.dlt698: Dlt698Protocol(),
    ProtocolType.modbus: ModbusProtocol(),
  };

  static MeterProtocol get(ProtocolType type) => _cache[type]!;

  /// 根据波特率推测规约（导入旧配置或自动识别时使用）
  /// 2400 多为国网表（645/698），默认 645；9600 多为工业表 Modbus
  static ProtocolType guessByBaud(int baud) {
    return baud == 2400 ? ProtocolType.dlt645 : ProtocolType.modbus;
  }
}
