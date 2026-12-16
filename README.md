# 电测助手 Pro

BLE 转 RS485 电表**抄读 + 资产号写入**一体化工具，合并了抄表 App 与 AssetSetterIOS 的全部功能。基于 Flutter 跨平台（iOS / Android）。

## 功能（6 个页签）

| 页签 | 功能 |
|---|---|
| **连接** | 扫描 BLE 设备、串口参数（数熵 4 字节头 / 校验位）、加密机 TCP 配置、AT 指令调试、AUTH 认证 |
| **抄表** | DL/T645-2007、Modbus RTU、DL/T698.45 电量读取，历史记录 |
| **改表** | 资产号写入 9 步工作流：读地址→读ESAM→建链→写表号→写资产号→写通信地址→回读 |
| **验收** | 改前/回读对照、台账归档、CSV 导出 |
| **调试台** | HEX/ASCII 裸收发、SUM/FCS 实时计算、698 帧结构校验、快捷帧、定时发送、收发记录、CSV 导出 |
| **日志** | 步骤日志 + 原始报文 |

界面：Material 3 专业风格，浅色/深色双主题，卡片化，状态色清晰。

## 硬件适配

- **数熵 ED-N2 / EB 系列**：FFF0 服务，FFF1 notify / FFF2 write，4 字节串口头配波特率/校验位
- **亿佰特 EWD104-BT57**：FFF0 + FFF3（AT 配置通道），需 AT+AUTH 认证
- **Nordic UART（JDY/HC）**：6E400002 / 6E400003

国网 8E1 电表由硬件直接下发偶校验，无需探测固件。

## 开发

```bash
flutter pub get
flutter analyze      # 无 error
flutter test         # 45 tests passed
flutter build apk --release
```

## iOS IPA

推送到 GitHub 后，用 Actions 工作流「编译苹果版 IPA」在云端 macOS（macos-26 + Xcode 26 + Flutter 3.32）编译，Artifacts 下载 IPA，配合 Live Container / Sideloadly 侧载。

## 重要说明

DL/T698.45 的资产号写入依赖**远程加密机（ESAM 认证 + SID/MAC 校验）**。本 App 按 698 标准构造并发送每一帧，FCS/HCS/A-XDR 编码均经单元测试验证；但真表是否成功写入取决于现场加密机与电表的实际认证，需在真机环境验证。调试台可用于现场判定链路是否通畅（发一帧读广播地址，看表回不回字节）。
