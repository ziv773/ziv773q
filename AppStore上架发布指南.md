# 蓝牙抄表助手 · App Store 上架发布完整指南

> 基于 2026 年最新苹果政策编写。工程已升级到 **Flutter 3.32 + iOS 26 SDK**，满足当前上架门槛。
> 全文按"准备 → 打包 → 上传 → 填资料 → 提审 → 发布"顺序，照着做即可。

---

## ⚠️ 先看：2026 年上架的硬性门槛（已为你处理好的部分）

| 苹果要求 | 生效时间 | 本工程状态 |
|---|---|---|
| 必须用 **Xcode 26 / iOS 26 SDK** 构建 | 2026-04-28 | ✅ 云端工作流用 macos-26 + Flutter 3.32 |
| 最低部署目标 **iOS 13+** | 2026-09-09 | ✅ 已设为 13.0 |
| 必须含 **隐私清单 PrivacyInfo.xcprivacy** | 2024-05-01 | ✅ 已添加并声明必需理由 API |
| 年龄分级按新系统重新填写 | 2026-01-31 | ⚠️ 需你在 App Store Connect 回答 |
| App 隐私详情（营养标签） | 每次提交必填 | ⚠️ 需你填，下方给了本 App 的标准答案 |

Dart 代码已用 Flutter 3.32 验证：`analyze` 零问题、16/16 测试通过。

---

## 第一步：加入 Apple Developer Program（必须，$99/年）

不加入付费计划**无法上架**，免费账号只能在自己手机上测试 7 天。

1. 打开 https://developer.apple.com/programs/enroll
2. 用你的 Apple ID 登录，选 **Individual（个人）**——最快，通常 24–48 小时通过，显示你的法定姓名为卖家
   - 公司需要 D-U-N-S 编码（免费申请，5–14 个工作日），个人用不到
3. 完成身份验证（可能需证件或视频通话），付 **$99/年**（中国区按当地价格+税）
4. 通过后登录 App Store Connect 接受协议

> 这是唯一绕不开的硬性成本。个人和企业价格一样，按 App 数量不额外收费。

---

## 第二步：在 App Store Connect 创建 App

1. 登录 https://appstoreconnect.apple.com → **App** → **+** → **New App**
2. 填写：
   - **Name（名称）**：如"蓝牙抄表助手"（30 字符内，全 App Store 唯一，被占就换一个）
   - **Primary Language**：简体中文
   - **Bundle ID**：选 `com.meterreader.meter_reader`（本工程已用这个；想改要先在开发者后台注册新 ID，再改工程）
   - **SKU**：任意内部编号，如 `meter-reader-001`
3. 创建后进入 App 详情页

---

## 第三步：打包上传 IPA

### 方式 A：云端编译（无需 Mac，推荐）

1. 把源码（`蓝牙抄表助手-源码.zip` 解压后的 `meter_reader`）传到 GitHub 仓库
2. 在仓库 **Settings → Secrets and variables → Actions** 添加三个 Secret（用你的开发者证书）：
   - `P12_CERT`：iOS Distribution 证书 `.p12` 的 base64（命令：`base64 -i cert.p12 | pbcopy`）
   - `P12_PASSWORD`：证书密码
   - `PROVISION_PROFILE`：App Store 描述文件 `.mobileprovision` 的 base64
3. **Actions → 编译苹果版 IPA → Run workflow**
4. 跑完后下载 Artifact 里的 `.ipa`

> 证书和描述文件在 Apple Developer 后台创建：Certificates 里建 iOS Distribution 证书，Identifiers 里确认 Bundle ID，Profiles 里建 App Store 描述文件关联二者。

### 方式 B：自己有 Mac

```bash
cd meter_reader
flutter pub get
flutter build ipa --release --build-name=1.0.0 --build-number=1
```
然后用 Xcode 打开 `build/ios/archive/Runner.xcarchive` → **Distribute App → App Store Connect → Upload**；或用 **Transporter** App 上传 `.ipa`。

> 每次上传 build number 必须递增（1、2、3…），否则被拒。

上传后等 **15–30 分钟**处理，出现在 App Store Connect 的 **TestFlight → Builds** 里。

---

## 第四步：TestFlight 测试（强烈建议）

1. 在 **TestFlight** 里把刚上传的 build 加到 **Internal Testing（内部测试）**，加你自己为测试员
2. iPhone 装 TestFlight → 收到邀请 → 安装测试
3. **重点验证**：扫描 `CDEBYTE_` 模块、连接、抄表读数、历史记录、权限弹窗
4. 真机测通再提审——硬件类 App 最容易在这里发现问题

> 外部测试（External Testing）需要苹果 Beta 审核，可跳过，直接进正式审核。

---

## 第五步：填写产品页资料

在 App 详情页逐项填写：

| 字段 | 内容建议 |
|---|---|
| **Name** | 蓝牙抄表助手 |
| **Subtitle**（副标题） | 蓝牙直连电表 · 一键抄读电量 |
| **Keywords**（关键词，100 字符） | 抄表,电表,蓝牙,RS485,DL/T645,Modbus,电量,智能电表 |
| **Description**（描述，4000 字符） | 写明：通过亿佰特 BLE-RS485 模块读取电表；支持 DL/T645-2007 与 Modbus RTU；自动识别波特率；数据本地存储不上传；**需配合硬件模块使用**（这句很重要，见审核要点） |
| **Promotional Text** | 新增 Modbus 规约支持，数据完全本地化 |
| **Screenshots** | iPhone 6.9"/6.5" 各一组，用真机截图（抄表页、电表管理、历史、帮助） |
| **App Icon** | 1024×1024 PNG，**无透明通道、无圆角** |
| **Support URL** | 你的支持邮箱或网页（必填） |
| **Privacy Policy URL** | 隐私政策链接（必填，见下方） |

### 隐私政策链接怎么弄

苹果要求 **App 内和 App Store 页面都要有隐私政策链接**。我们这个 App 不收集任何数据，可以写一个简单的静态页托管到 GitHub Pages 或任意免费托管：

> 模板（可直接用）："本应用仅在您的设备本地存储电表配置与抄表记录，不收集、不上传任何个人信息或用电数据，不含广告与追踪。蓝牙权限仅用于连接您自有的 RS485 抄表模块。数据仅存于本机，卸载即删除。"

把它做成网页放到 GitHub Pages（免费），把 URL 填到这里。

---

## 第六步：填写 App 隐私详情（营养标签）

在 App 详情页 **App Privacy → Get Started**，按本 App 实际情况这样填：

| 问题 | 答案 |
|---|---|
| 是否收集数据 | **不收集数据**（No Data Collected） |
| 数据类型 | 全选"无" |
| 是否关联身份 | 不适用 |
| 是否用于追踪 | 否 |

**关键点**：本 App 所有数据存本机（Hive），不联网、不上传、无账号、无广告、无分析 SDK，所以如实填"不收集"即可。这与隐私清单、隐私政策一致，审核不会卡。

> 注意：如果以后加了崩溃收集或统计 SDK，这里和数据流都要同步改。

---

## 第七步：其他审核项

- **年龄分级**：回答问卷，本 App 选 4+ 即可（2026 年新系统要重新答）
- **出口合规/加密**：选"应用使用加密但符合豁免条件"（只用了标准 HTTPS/蓝牙，无自研加密）
- **EU 交易商身份**：若上架欧盟区，个人开发者勾选"非交易商"
- **定价**：免费或付费（付费需填银行税务信息）

---

## 第八步：提交审核（重点：硬件类 App 的备注）

点 **Add for Review → Submit for Review**。在 **App Review Information** 里：

- **审核联系人**：填真实姓名、电话、邮箱
- **Notes（备注）**——本 App 必须写清楚，否则审核员连不上模块会直接拒：

> 本应用需配合亿佰特 EWD104-BT57(485) 蓝牙转 RS485 模块及带 RS485 接口的电表使用。审核时若无硬件，可在"设置与帮助"页查看完整功能说明；应用内"常见问题"已列出接线与故障排查步骤。应用不联网、不收集任何数据，所有读数仅存本地。扫描设备需授予蓝牙权限。

- 若 App 有登录才需要 demo account——**本 App 无账号，不用提供**

---

## 第九步：发布

审核通过后（通常 1 天内，首次可能更久）：

- 选 **Manually release**（手动发布）或自动发布
- 确认后点 **Release**，App 上架 App Store

被拒的话：看 Resolution Center 里的具体 Guideline 条款，改完重新提交即可。常见拒因见下方。

---

## 硬件类抄表 App 的常见拒因与对策

| 拒因 | 对策 |
|---|---|
| **审核员无法测试硬件功能** | 备注里写清硬件依赖 + 提供设置页说明；截图展示有数据的界面 |
| **权限用途描述不清** | Info.plist 里 `NSBluetoothAlwaysUsageDescription` 已写中文说明；保留 |
| **隐私标签与实际不符** | 我们填"不收集"，与 App 行为一致，OK |
| **缺少隐私政策链接** | 按第五步托管一份 |
| **build number 未递增** | 每次上传 +1 |
| **SDK 版本过旧（ITMS-90725）** | 已用 Xcode 26/Flutter 3.32，不会出现 |

---

## 上架后的维护

- **版本更新**：改 `pubspec.yaml` 的 `version: 1.0.0+1`（+号后是 build number），重新走第三步
- **隐私答案**：可随时在 App Store Connect 改，不用发新版本
- **年度会员**：$99/年到期需续费，否则 App 下架

---

## 成本与周期小结

| 项目 | 成本 | 时间 |
|---|---|---|
| Apple Developer Program | $99/年 | 个人 1–2 天通过 |
| 云端编译 | GitHub Actions 免费额度 | 每次 10–20 分钟 |
| 隐私政策托管 | GitHub Pages 免费 | 几分钟 |
| 审核 | 免费 | 通常 1 天内，首次可能 2–3 天 |

**总计：约 $99/年 + 几天时间**，就能让这款抄表 App 上架 App Store。

---

## 附：如果暂时不想上架

用之前给的 `iOS苹果版编译安装指南.md` 里的**免费侧载**方案（Sideloadly + 免费 Apple ID），不用开发者账号就能先装到自己 iPhone 上用，7 天重签一次。上架是"给所有人用"的正式路径，侧载是"自己先用起来"的捷径。
