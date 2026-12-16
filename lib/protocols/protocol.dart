import '../models/meter.dart';

/// 协议解析结果
class ParseResult {
  final bool ok;
  final List<ReadingItem> items;
  final String message;

  const ParseResult({required this.ok, required this.items, required this.message});

  factory ParseResult.success(List<ReadingItem> items) =>
      ParseResult(ok: true, items: items, message: '解析成功');

  factory ParseResult.failure(String message) =>
      ParseResult(ok: false, items: const [], message: message);
}

/// 电表规约抽象接口
abstract class MeterProtocol {
  ProtocolType get type;

  /// 构造读取请求帧，返回原始字节（十六进制发往 RS485）
  List<int> buildReadRequest(MeterConfig meter);

  /// 从电表返回的原始字节解析出读数
  ParseResult parseResponse(List<int> response, MeterConfig meter);

  /// 判断一帧响应是否完整（用于流式组帧）
  bool isFrameComplete(List<int> buffer);
}
