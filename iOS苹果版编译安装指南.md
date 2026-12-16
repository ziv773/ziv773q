# 蓝牙抄表助手（ED-N2 版）· iOS 苹果版编译安装指南

> 目标：把这套抄表 App 装进你的 iPhone。
> 先说清楚一个绕不开的硬约束，再给你能真正落地的路径。

---

## 一、两个必须先讲明白的事实

**事实 1：iPhone 网页版抄不了表。**
iPhone 上所有浏览器（Safari / Chrome / Edge）底层都被系统强制用 WebKit 内核，而苹果至今（2026 年）没有在 WebKit 开放 Web Bluetooth——`'bluetooth' in navigator` 永远是 `false`。所以"网页添加到主屏幕"做出来只是一张不能连蓝牙的空壳。要能抄表，只有原生 App 一条路。

**事实 2：IPA 无法在当前的 Linux 服务器环境里产出。**
iOS 的 App 必须用 Apple 的 Xcode 编译、并且必须用**你的** Apple ID / 开发者证书签名，才能装到未越狱的 iPhone。当前这套工作环境是 Linux，没有 Xcode、没有 codesign、也没有你的证书，所以**我没法直接在这里给你一个装得上的 IPA 文件**——这不是偷懒，是苹果的安全机制设计如此。

我能做的是：把编译 + 签名配置全部准备好，让你按一下按钮，在**免费的云端 Mac** 上自动编出 IPA。下面是完整步骤。

---

## 二、三条路径，按省事程度排序

| 路径 | 需要什么 | 签名有效期 | 适合谁 |
|---|---|---|---|
| **① 云端编译 + 免费侧载**（推荐先用起来） | 一台 Windows/Mac 电脑 + 免费 Apple ID | 7 天，到期重签 | 没有 Mac、没有付费开发者账号 |
| **② 云端编译 + TestFlight** | 苹果开发者账号 ¥688/年 | 90 天/版本，可续 | 要长期稳定用、不想每周重签 |
| **③ 现成 nRF Connect 手动抄表** | 只要 iPhone | 永久 | 今天就要读一次数，不嫌手动组帧 |

---

## 三、路径①：云端编译 + 免费侧载（无需 Mac、无需付费账号）

### 第 1 步：把源码传到 GitHub

1. 注册/登录 GitHub，新建一个仓库（**Public** 的 Actions 分钟数免费；Private 也行）
2. 把 `蓝牙抄表助手-源码.zip` 解压，把里面 `meter_reader` 文件夹的**全部内容**传到仓库根目录
   - 一定要包含隐藏的 `.github` 文件夹（编译工作流在里面）
   - 命令行最省事：
     ```bash
     cd meter_reader
     git init
     git remote add origin https://github.com/你的用户名/你的仓库名.git
     git add . && git commit -m "first"
     git branch -M main && git push -u origin main
     ```

### 第 2 步：云端自动编译出 IPA

1. 打开仓库网页 → 点上方 **Actions** 标签
2. 左侧选 **"编译苹果版 IPA"** → 右侧点 **Run workflow** → 再点绿色 **Run workflow**
3. 等 5–15 分钟（首次较慢），跑完后点进这次任务，往下拉到 **Artifacts**
4. 下载 **蓝牙抄表助手-IPA**（是个 zip，解压得到 `.ipa` 文件）

> 工作流已配好：自动用 `macos-26`（自带 Xcode 26，满足 2026-04-28 起苹果强制的 iOS 26 SDK 上架要求）、安装 Flutter 3.32、`pod install`、校验隐私清单。未配证书时自动出**未签名 IPA**（工作流会手动把 `.app` 打成标准 IPA 结构）。你不用改任何东西。

### 第 3 步：用免费 Apple ID 签名装到 iPhone

1. 电脑上安装 **Sideloadly**（免费，Windows / Mac 都有）：https://sideloadly.io
2. 数据线连接 iPhone，手机上点"信任此电脑"
3. 打开 Sideloadly：
   - **IPA** 栏选刚下载的 `.ipa`
   - **Apple ID** 填一个免费苹果账号（建议专门注册一个，别用主账号）
   - 选好连接的设备
4. 点 **Start**，输入一次 Apple ID 密码（可能要两步验证码），等装完
5. 桌面出现 **蓝牙抄表助手**

### 第 4 步：7 天后怎么办

免费 Apple ID 签名的 App **7 天后会过期打不开**。到期后把手机连电脑，Sideloadly 里再点一次 **Start** 重签即可——App 和数据都还在（数据存本地 Hive，覆盖安装不丢历史记录）。想彻底不用每周折腾，走路径②。

---

## 四、路径②：云端编译 + TestFlight（长期稳定）

1. 在 [Apple Developer](https://developer.apple.com) 开通开发者账号（¥688/年），拿到 **Team ID**，并在 **App Store Connect** 建一个 App 记录（Bundle ID 默认 `com.meterreader.meter_reader`）
2. 在本仓库 **Settings → Secrets and variables → Actions** 添加 Secret：
   - `P12_CERT`：`.p12` 证书的 base64（`base64 -i cert.p12` 的输出）
   - `P12_PASSWORD`：证书密码
   - `PROVISION_PROFILE`：描述文件 `.mobileprovision` 的 base64
   - `TEAM_ID`：你的 Team ID（备用；工作流会优先从描述文件自动读取）
3. 把 `ios/ExportOptions.plist` 里的 `method` 从 `development` 改成 `app-store`（TestFlight/上架用）
4. 重新跑 Actions，工作流会自动签名并产出可上架的 IPA
5. 上传到 **App Store Connect → TestFlight**，添加测试员，在 iPhone 上装 TestFlight 即可（90 天有效，发新版可续）

---

## 五、路径③：今天就要读数——nRF Connect 手动抄表

1. App Store 搜 **nRF Connect** 安装（免费）
2. 给 ED-N2 供电，RS485 的 A/B 接电表 A/B
3. 打开 nRF Connect 扫描、连接你的 ED-N2
4. 找到透传服务，打开通知特征，向写特征发指令帧
5. 手动按 DL/T645 或 DL/T698.45 规约组帧、解析返回

**缺点**：每次都要自己拼十六进制帧、算校验、解 BCD——能用但累。我们做的 App 就是把这些全自动化。

---

## 六、如果你自己有 Mac（本地直接编译）

```bash
# 1. App Store 装 Xcode 26
sudo gem install cocoapods

cd meter_reader
flutter pub get                 # 用 Flutter 3.32+
cd ios && pod install --repo-update && cd ..

# 用 Xcode 打开（注意是 .xcworkspace，不是 .xcodeproj）
open ios/Runner.xcworkspace
```

在 Xcode 里：顶部设备选你的 iPhone → **Signing** 里 team 选你的 Apple ID（免费也行）→ 点 ▶️ 运行直接装到手机。

命令行出未签名包：
```bash
flutter build ios --release --no-codesign
```

---

## 七、接线与使用（装好后）

1. **接线**：ED-N2 的 `A` 接电表 `A`、`B` 接电表 `B`（接反不通就对调），`VCC/GND` 接电源
2. **添加电表**：填表号、选规约（DL/T645、DL/T698.45 一般 2400bps 偶校验 8E1；Modbus 一般 9600bps）
3. **串口参数由硬件下发**：ED-N2 不用 AT 指令，App 在每帧数据前加 4 字节串口头（数据位/波特率/校验位/停止位），其中校验位 `03`=偶校验——这正是国网表需要的 8E1
4. 详细字段说明在 App 的「设置与帮助」页

> 合规提醒：看自己家电表用电量没问题，但**别动铅封、别改表**。
