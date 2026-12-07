# 岁岁有约

在 iPhone 或安卓手机上记录亲友生日、纪念日和其他重要日子，按原始历法每年提醒。两端共用根目录下的 Flutter 工程 `suisui_youyue`。界面使用简体中文，录入、换算和提醒均可离线使用。

## 使用

安卓点首页右下角的「新增日子」，iPhone 点右上角的加号。填写名称后，用同一个日期页选择公历或农历与月日。原始年份和农历闰月在「更多日期选项」，生日、纪念日和其他类型在编辑页的「更多选项」。预览放在「保存」前，列出这次公历日期、替代原因及下次提醒时间。

开启提醒后，「提前提醒」选择当天或提前几天，「提醒时间」可以选择任意小时和分钟。保存预览、详情和实际通知使用同一个时刻。旧记录升级后仍保留原来的 09:00。

两端首页都显示这次公历日期和倒数。农历记录还会保留农历月日。点开记录后可以查看原始日期、提醒规则和铃声，点「编辑」可修改或删除。切换历法时会换算日期并展示结果，确认后按所选历法每年重复。

新版使用玫瑰粉、奶油白和原创小日历插画。两端保留各自的平台导航，共用表单和提醒规则。[产品选型与 GitHub 调研](docs/github-references.md#可爱风界面与铃声开发)

应用图标采用用户选定的 D 款「小兔记日」：奶油色小兔抱着爱心卡片，搭配玫瑰粉背景。Android 和 iOS 图标均从同一[原图](assets/branding/app-icon.png)导出。

### 提醒铃声

在编辑页开启提醒后点「铃声」。安卓和 iPhone 都可以选系统默认，或试听并选用 12 款应用内置音色，包括「草莓叮咚」「小兔敲门」「云朵风铃」和「月亮晚安」。安卓还可以点「手机系统铃声」，打开手机的通知铃声列表。选中的音频会保存到「我的铃声」，重复选择同一声音时共用一份。

新增日子默认选用「草莓叮咚」。应用内置、导入和录音铃声在提醒时响约 30 秒，短片段会重复播放；铃声页试听的也是同一长版本，可以点停止。实际生成的 WAV 长 29 秒，兼容 iPhone 对通知音短于 30 秒的要求。安卓的「系统默认」也会读取当前手机通知音并生成长版本，系统静音保持静音。iPhone 的「系统默认」仍由手机播放短提示，需要长铃声时选择应用内置或自己的音频。[时间与铃声调研](docs/reminder-time-sound.md)

从系统文件可导入 MP3、M4A、WAV 等手机能读取的音频，其他音乐软件导出到系统文件后也可导入。在剪辑页选开始和结束位置，试听后点「保存并选用」。片段最长 29 秒，较短的声音可以保留整段。

点「录一段声音」开始录音，首次录音时系统会请求麦克风权限。录完后也可以试听、剪辑并命名。铃声保存在本机，可在多条记录中复用，仍被记录使用的铃声需要先更换后才能删除。返回编辑页后点「保存」，记录才会使用选中的铃声。

## 日期规则

每条记录保留原始历法、月、日、可选的年份和农历闰月标记。年份使用所选历法，同时作为最早发生年份。首页和保存预览查找包含今天在内的下一次日期，倒数按设备当地的日历日计算。

| 原始日期 | 对应年份的处理 |
| --- | --- |
| 公历 2 月 29 日 | 平年取 2 月 28 日，闰年恢复 2 月 29 日 |
| 农历闰月 | 有对应闰月时只取闰月，否则取普通同月 |
| 农历三十 | 该月只有 29 天时取廿九 |

两项农历替代可以同时发生，预览会列出各自原因。每个所选历法年只发生一次。农历换算使用 6tail 的纯 Dart 库，测试对照香港天文台公农历对照表。[lunar](https://pub.dev/packages/lunar) · [香港天文台对照表](https://www.hko.gov.hk/tc/gts/time/conversion.htm)

在仓库根目录运行 `flutter test test/annual_date_test.dart` 可验证跨年、当天、闰月和大小月替代。

## 本机数据

记录与铃声索引保存在应用支持目录中的 Sembast 数据库。铃声片段是本机 WAV 文件。新增、修改和删除先写入本机，通知权限单独处理。旧记录升级后保留原来的铃声选择；没有铃声字段的旧数据使用系统默认。

## 提醒如何安排

每条记录可选关闭、当天、提前 1 天、3 天或 7 天。新增默认当天 **09:00** 提醒，可以在「提醒时间」修改小时和分钟。程序逐年换算记录的发生日期，先在日历上减去提前天数，再按设备所在时区构造所选时刻。即使相隔的几天里切换了夏令时，提醒仍按当天的当地时间排程。

iOS 和 Android 13 及以上会在首次保存需要提醒的记录时申请通知权限，旧版安卓使用系统通知开关。拒绝后记录仍然保存，首页提示「通知未开启」。在系统设置中允许通知后回到应用，即会重查权限、时区和系统待发请求。启动、回到前台、前台跨过午夜、保存或删除时都会重新核对。相同的请求会保留，旧请求会取消，缺失的未来请求会补排。核对时已到或已过所选提醒时刻的请求跳过，即使活动本身还未发生。

| 平台 | 预排范围 | 系统行为 |
| --- | --- | --- |
| iOS | 未来 5 年提醒日中，按提醒时间取最近 64 条 | 应用在提交请求前自行排序、截取。专注模式、通知摘要和锁屏设置会影响展示 |
| Android | 同一窗口中取最近 128 条 | 使用允许待机时投递的非精确闹钟，无需授予精确闹钟权限。省电模式和厂商策略可能使通知晚于所选时刻 |

五年窗口从设备今天起，到五年后的对应日期之前，按**提醒日**截取。容量是全应用合计。记录密集时，可覆盖的实际时间会短于五年。iOS 的待发上限及安卓厂商限制见插件说明。[本地通知插件文档](https://pub.dev/packages/flutter_local_notifications/versions/23.0.4)

长期不打开应用时，系统只能投递已经排入的请求。队列耗尽后需要重新打开应用才能续排。跨时区后请回到前台一次，以更新尚未到期的提醒。Android 的开机及应用更新接收器先筛掉关机期间已过期的提醒，再交给插件恢复其余已排请求。系统强制停止应用或厂商限制开机广播时，需要手动打开应用。

Android 8 及以上为每个自定义铃声使用独立的通知渠道，系统设置里对该渠道的声音和静音设置仍然有效。iOS 将自定义音频名称随本地通知一起交给系统。试听使用应用播放器，锁屏投递的响铃取决于系统通知声音、音量和专注模式。[Android NotificationChannel](https://developer.android.com/reference/android/app/NotificationChannel) · [Apple UNNotificationSound](https://developer.apple.com/documentation/usernotifications/unnotificationsound)

## 运行工程

本次开发使用 Flutter **3.50.1 stable**、Dart **3.14.0**。首次下载 SDK、插件与原生构建依赖需要联网。以下命令均在仓库根目录执行。[Flutter 安装指南](https://docs.flutter.dev/install)

```sh
flutter --version
flutter pub get
flutter analyze
flutter test
```

### 安卓

1. 安装 Android Studio 或 Android 命令行工具，配置可供 Gradle 使用的 JDK 17 或更高兼容版本。应用支持 Android 7.0（API 24）及以上。通知插件 23.0.4 要求使用 **Android SDK Platform 37** 编译。通过 SDK Manager 安装对应平台、项目依赖使用的其他平台、Build-Tools、Platform-Tools 以及 Flutter 指定的 NDK（本版为 28.2.13676358）。在同意 Google SDK 许可的机器上运行 `flutter doctor -v` 检查工具链。[Flutter 安卓环境](https://docs.flutter.dev/platform-integration/android/setup)
2. 在测试机开启 USB 调试，连接并允许调试，或启动安卓模拟器。用 `flutter devices` 查到设备 ID，然后将命令中的 `DEVICE_ID` 替换为该 ID。

```sh
flutter run -d DEVICE_ID
flutter build apk --debug
flutter build apk --release
```

调试安装包位于 `build/app/outputs/flutter-apk/app-debug.apk`，release 模式的安装包位于 `build/app/outputs/flutter-apk/app-release.apk`。当前工程使用调试密钥为测试安装包签名。

### iPhone

1. 在 Mac 安装同版本 Flutter 和兼容的 Xcode，完成 Xcode 初次设置并安装 iOS 平台支持。工程最低支持 iOS 15。Swift Package Manager 的依赖入口、Runner scheme 和构建准备步骤均保存在 `ios/`。[Flutter iOS 环境](https://docs.flutter.dev/platform-integration/ios/setup)
2. 在仓库根目录运行 `flutter pub get` 和 `flutter doctor -v`。启动 Simulator 后，运行以下命令构建和启动调试版。

```sh
flutter build ios --simulator --debug
flutter devices
flutter run -d DEVICE_ID
```

3. 真机首次运行时，在 Xcode 打开 `ios/Runner.xcworkspace`，选择 Runner 的 Signing & Capabilities 并设置自己的开发团队。连接 iPhone、信任开发机、按设备要求开启开发者模式，再选该设备运行。iPhone 通知行为需要在真机上验收。

登录 GitHub 可下载 v1.3.0 的两个 iPhone 包，制品保留到 2027-03-07。[模拟器版 ZIP](https://github.com/qnctx/suisui-youyue/actions/runs/47845366651/artifacts/16072680731) · [未签名真机版 ZIP](https://github.com/qnctx/suisui-youyue/actions/runs/47845366651/artifacts/16072930829)

解压 `suisui-ios-simulator-v1.3.0.zip`，打开 Xcode 的 Simulator 并启动一台 iPhone。在解压目录执行以下命令即可安装和打开应用。

```sh
xcrun simctl install booted Runner.app
xcrun simctl launch booted io.github.qnctx.suisuiYouyue
```

`suisui-ios-unsigned-v1.3.0.zip` 包含面向真机的 release 版 `Runner.app`。要安装到自己的 iPhone，可按上面的第 3 步用自己的 Apple 开发团队签名运行。

## 真机验收步骤

使用专门的测试记录。如需快速验证 09:00，可先在测试机将当地时间设为测试日 08:55，再打开应用保存记录。手动改时后先回前台让队列重新核对，测试结束后恢复自动时间及时区。

| 检查 | 操作与预期 |
| --- | --- |
| 拒绝与恢复授权 | 首次保存「当天」提醒时拒绝通知，确认首页仍有记录且显示未开启提示。关闭并重开应用确认记录还在。在系统设置打开通知，安卓同时开启「重要日子」渠道。回前台后提示应消失 |
| 锁屏投递 | 开启允许锁屏显示，暂时关闭专注或摘要模式。设置今天 09:00 的提醒，08:55 以后锁屏。检查锁屏或通知中心只出现一次对应名称。安卓应为非精确投递，记录实际到达时间 |
| 提前与过期 | 设置三天后的活动并选「提前 3 天」，应安排在今天 09:00。另在今天 09:00 过后新增同样的活动，本次应跳过，首页仍显示活动还有三天 |
| 修改与删除 | 在 09:00 前创建两个当天提醒。把一个改为次日并更名，删除另一个。反复切到后台又返回后锁屏，旧时刻不应收到这两条，次日应只收到更名后的那条 |
| 跨时区 | 为未来一天设好提醒，把设备从上海时区切换到东京或纽约，回前台一次再锁屏。核对新时区当地 09:00 的请求仅一条。另让一条提醒在东侧时区投递后切到当天 09:00 尚未到达的西侧时区，回前台后不应再次投递同一次提醒 |
| 安卓重启 | 提前安排一条未来提醒，重启后解锁一次，保持应用关闭，等待未来通知。再安排一条测试提醒，在目标时间前关机、过时后开机，确认没有补发。记录手机型号、系统版本和省电设置 |
| 农历与离线 | 开飞行模式，新增闰月三十的记录，查看原始月日和换算预览。编辑后重启应用，原始历法和闰月标记应保留 |
| 铃声 | 分别选内置铃声、导入片段、录音。试听后保存记录，退出并重开查看选中的名称。将记录安排到附近的测试时刻，在锁屏状态下核对系统播放的声音 |

## 验证记录

### v1.3.0

2026-12-07 构建版本 1.3.0（5），应用源码提交 `607f31d`。提醒支持自定义小时、分钟，默认铃声和短片段生成 29 秒提醒版本。Flutter 静态检查零问题，全部 35 项测试通过，覆盖两端选择、取消、保存、再次编辑、真实数据库重开、旧记录兼容、时区及夏令时排程、旧历史迁移和 12 款声音的长度与缓存。[调研及验证](docs/reminder-time-sound.md)

Android release APK 本机编译成功，v2 签名、ZIP、版本和三种 CPU 架构检查通过，与 v1.2.0、v1.2.1 的签名一致，可覆盖升级。五种密度的图标与选定小兔资源逐像素一致。Android 36 模拟器原生流程通过：实际保存并排入 09:17，系统默认、两款内置、手机声音、录音与导入均使用 29 秒 WAV；关屏后触发实际待发接收器，系统发布了对应长铃声渠道；重启进程后选择仍保留。本次未测量真实手机扬声器播放时长或非精确闹钟的自然投递延迟。[原生验收](https://github.com/qnctx/suisui-youyue/actions/runs/47848733560)

iPhone 模拟器与未签名真机包构建成功，模拟器已安装并启动。两包的 SHA-256 与 GitHub 制品元数据一致，ZIP、1.3.0（5）、应用标识、最低 iOS 15、12 个 WAV 和图标像素检查通过。模拟器包支持 ARM64、x86_64，真机包为 ARM64，仍需 Apple 签名和真机通知验收。[iPhone 构建](https://github.com/qnctx/suisui-youyue/actions/runs/47845366651)

最终文件、校验值、截图和验证报告位于 `build/mobile-v1.3.0/`。云端 Maven Central 限流及初始化脚本兼容性修正另见[排查记录](docs/maven-mirror-investigation.md)。

### v1.2.1

2026-12-07 按用户选择采用 D 款「小兔记日」应用图标，构建版本 1.2.1（4）。源代码提交为 `6b76016`。Android release APK、iPhone 模拟器 ZIP 和未签名真机 ZIP 均已保存到本机 `build/mobile-v1.2.1/`，SHA-256 记录在该目录的 `SHA256SUMS`，详细核验见 `build-manifest.json`。

Android APK 已通过 v2 签名和 ZIP 完整性检查，签名证书与 v1.2.0 测试包一致。核对了包名、版本和三种 CPU 架构，并将 APK 中五种密度的启动图标解码后与选定资源逐像素对照，全部一致。12 个内置 WAV 与源文件一致。Android 36 模拟器再次通过系统铃声、录音、文件导入、进程重启后保存和关屏通知渠道验收。[安卓原生验收](https://github.com/qnctx/suisui-youyue/actions/runs/47831848653)

两份 iPhone ZIP 已核对文件大小及 SHA-256，均与 GitHub 官方制品元数据一致。ZIP 完整性、应用标识、版本 1.2.1（4）、最低 iOS 15.0 和 12 个 WAV 检查通过；每包实际包含的两份 AppIcon PNG 与选定资源解码后的像素完全一致。模拟器包的 Runner、App.framework 和 Flutter.framework 均包含 ARM64、x86_64，真机包三项均为 ARM64。真机包未签名，需要 Apple 开发团队签名后安装。[iPhone 构建](https://github.com/qnctx/suisui-youyue/actions/runs/47831847996) · [模拟器 ZIP](https://github.com/qnctx/suisui-youyue/actions/runs/47831847996/artifacts/16066880087) · [未签名真机 ZIP](https://github.com/qnctx/suisui-youyue/actions/runs/47831847996/artifacts/16064034818)

### v1.2

2026-12-07 使用 Flutter 3.50.1 运行静态检查，零问题，全部 27 项 Flutter 测试通过。覆盖两端试听新旧内置铃声，以及安卓取消选择、再次选择同一段系统音频和保存后重新安排提醒。逐个核对全部 12 个 WAV 的格式、时长和包内内容。[铃声调研](docs/github-references.md#扩充通知铃声)

安卓 release APK 版本为 1.2.0，版本号为 3，使用 API 37 编译，包含 arm64-v8a、armeabi-v7a 和 x86_64，通过 APK v2 签名和 ZIP 完整性检查。该包使用的测试证书与 v1.1 不同，系统无法将它覆盖安装到 v1.1 测试包上。APK 的 SHA-256 为 `1f4dd8659c0b355a9fc2df5afdfc743a8da084ac82f5f914ac896b75e9a29fb4`。

Android 36 AOSP 模拟器的系统铃声窗口首屏显示了 14 种声音。选中首项后成功转为本机 WAV，并在系统待发通知中查到对应声音 URI。也验证了新版内置铃声、录音和文件导入。文件导入铃声通过关屏后的通知接收器测试，重新打开应用后仍保留所选铃声。[安卓原生验收](https://github.com/qnctx/suisui-youyue/actions/runs/47815397044)

两份 iPhone ZIP 均已下载并验证 SHA-256、ZIP 完整性、应用标识、版本 1.2.0、最低 iOS 15.0，以及包内 12 个 WAV。模拟器包同时支持 ARM64 和 x86_64，已在 iPhone 模拟器安装和启动。未签名真机包支持 ARM64。真机按时响铃待实测。[iPhone 构建记录](https://github.com/qnctx/suisui-youyue/actions/runs/47814598328)

### v1.1

2026-12-06 使用 Flutter 3.50.1 运行静态检查，零问题，全部 26 项 Flutter 测试通过。覆盖两端日期录入、农历换算、试听、文件剪辑、录音流程、铃声选择及将铃声重新排入通知。用 macOS 的 AVFoundation 实测 iOS 共用的剪辑函数，从 WAV 和 AIFF 分别提取了 0.74 秒片段并输出单声道 PCM16，也验证了长度限制。

安卓 release APK 使用 API 37 编译且通过测试签名校验。iOS 通过 Xcode 构建了未签名的 ARM64 真机包和包含 ARM64、x86_64 的模拟器包。模拟器已实测安装并启动应用。iPhone 装机需要 Apple 签名，真机麦克风和锁屏响铃需要实机验收。[本次 iOS 构建](https://github.com/qnctx/suisui-youyue/actions/runs/47658474082)

Android 36 AOSP 模拟器实测了内置声音写入、麦克风录音转 WAV，以及从系统文件导入约 36 秒音频并裁至 29 秒。三种声音均进入带对应 URI 的待发请求，重开应用后仍保留所选铃声。关闭屏幕后单独触发真实待发接收器，系统成功发布了使用该声音 URI 的通知。模拟时钟跳转后的观察窗口内未出现自然投递，按时响铃仍需真机实测。[安卓原生验收](https://github.com/qnctx/suisui-youyue/actions/runs/47665124838) · [模拟时钟试验](https://github.com/qnctx/suisui-youyue/actions/runs/47663489777)

### v1.0

2026-12-02 在 macOS 上使用 Flutter 3.50.1 运行 `flutter analyze --no-pub`，结果为零提示。运行 `flutter test --no-pub --concurrency=1`，全部 **23 项**通过。

| 用例 | 复测命令 | 通过数 |
| --- | --- | --- |
| 公农历、替代规则及倒数 | `flutter test test/annual_date_test.dart` | 8 |
| 真实文件保存、重开、编辑和删除 | `flutter test test/event_store_test.dart` | 1 |
| 提醒、权限、时区与队列恢复 | `flutter test test/reminders_test.dart` | 9 |
| 安卓与 iPhone 界面和操作流程 | `flutter test test/app_test.dart` | 5 |

通知测试使用可控时钟、IANA 时区数据库和模拟的系统待发队列。两端的界面测试覆盖从列表进入详情、编辑和删除，另有农历替代、iPhone 滚轮的取消和确认，以及 320 逻辑像素宽、1.8 倍字体的窄屏用例。

安卓 release APK 使用 API 37 编译，通过 APK v2 签名校验，并在全新的 Android 36 ARM64 模拟器上安装和冷启动。通过系统界面新增农历记录、授予通知权限后，在 AlarmManager 中查到了应用的待发请求。结束进程后重新打开，记录仍在，可以进入详情、编辑并删除。

在同一台隔离模拟器上将测试日期设为 2027-01-15、时区设为 UTC。登记当天 09:00 的提醒，确认系统已安排该时刻的闹钟后，将应用退到后台并关闭模拟器屏幕。在模拟时间 09:00:02 检查到包含该记录名称的活动通知。

GitHub Actions 使用 Xcode 26.3 编译了 iOS 15 及以上的模拟器调试版和未签名真机 release 版。下载后复核了两包的 SHA-256、ZIP 完整性、应用标识和最低系统版本。模拟器包的 Runner、App.framework 和 Flutter.framework 均含 ARM64、x86_64 两种架构，真机包的三项均为 ARM64。已在 Xcode 的 iPhone 模拟器上安装并启动。iPhone 真机安装和锁屏通知投递仍待使用 Apple 签名后实测。[iOS 构建记录](https://github.com/qnctx/suisui-youyue/actions/runs/46904879101)
