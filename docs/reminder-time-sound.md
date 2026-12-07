# 自定义提醒时间与约30秒铃声

日期：2026-12-07（Asia/Shanghai）。用户反馈提醒只能选择当天/提前1/3/7天、固定09:00，短铃声只有约1秒，并选择默认响约30秒。

## 最小复现与现状

- v1.2.1（4），Flutter 3.50.1，flutter_local_notifications 23.0.4。
- 编辑页点击提醒时间只出现提前天数列表；调度器、预览和详情均写死09:00。
- 内置12个WAV的原始片段约1–2秒，试听和实际通知均播放一遍；系统默认使用手机的短通知音。
- 本轮开始前尚未修改实现，也没有把未运行方案记为通过。

## 20组实际GitHub查询

各组实际通过GitHub连接器请求 `sort:stars-desc`，第一页最多3项。返回条数不代表总结果数；连接器不提供完整排名证明。Star仅对实际打开的候选逐个通过仓库API核验。

| # | 查询 | 返回数 | 实际返回仓库 |
| ---: | --- | ---: | --- |
| 1 | [flutter local notifications](https://github.com/search?type=repositories&q=flutter%20local%20notifications%20sort%3Astars-desc) | 3 | [MaikuB/flutter_local_notifications](https://github.com/MaikuB/flutter_local_notifications)、[rafaelsetragni/awesome_notifications](https://github.com/rafaelsetragni/awesome_notifications)、[EmadBeltaje/flutter_getx_template](https://github.com/EmadBeltaje/flutter_getx_template) |
| 2 | [flutter notification custom time](https://github.com/search?type=repositories&q=flutter%20notification%20custom%20time%20sort%3Astars-desc) | 3 | [Yash159357/BlyFt](https://github.com/Yash159357/BlyFt)、[nivdatta/local_notification_example](https://github.com/nivdatta/local_notification_example)、[BlondelSeumo/News-App-with-Wordpress-Firebase-backend-using-Flutter-2.0](https://github.com/BlondelSeumo/News-App-with-Wordpress-Firebase-backend-using-Flutter-2.0) |
| 3 | [flutter reminder time picker](https://github.com/search?type=repositories&q=flutter%20reminder%20time%20picker%20sort%3Astars-desc) | 3 | [Vinithareddy09/To-do-List-with-Notifications-Web-App](https://github.com/Vinithareddy09/To-do-List-with-Notifications-Web-App)、[Rakeshmerala16/reminder_app](https://github.com/Rakeshmerala16/reminder_app)、[mohammadalj5/smartworkapplicationf-flutter1](https://github.com/mohammadalj5/smartworkapplicationf-flutter1) |
| 4 | [flutter time of day persistence](https://github.com/search?type=repositories&q=flutter%20time%20of%20day%20persistence%20sort%3Astars-desc) | 0 | 无结果 |
| 5 | [flutter timezone notification daylight saving](https://github.com/search?type=repositories&q=flutter%20timezone%20notification%20daylight%20saving%20sort%3Astars-desc) | 0 | 无结果 |
| 6 | [android notification long sound](https://github.com/search?type=repositories&q=android%20notification%20long%20sound%20sort%3Astars-desc) | 3 | [sandyrobot/SANDY-THE-INDIAN-HUMANOID.](https://github.com/sandyrobot/SANDY-THE-INDIAN-HUMANOID.)、[cncwebandroid/android-app-development-course-in-nagpur](https://github.com/cncwebandroid/android-app-development-course-in-nagpur)、[MrLaki5/notification-prune](https://github.com/MrLaki5/notification-prune) |
| 7 | [android notification ringtone repeat](https://github.com/search?type=repositories&q=android%20notification%20ringtone%20repeat%20sort%3Astars-desc) | 0 | 无结果 |
| 8 | [android RingtoneManager TYPE_NOTIFICATION](https://github.com/search?type=repositories&q=android%20RingtoneManager%20TYPE_NOTIFICATION%20sort%3Astars-desc) | 0 | 无结果 |
| 9 | [android notification channel custom sound](https://github.com/search?type=repositories&q=android%20notification%20channel%20custom%20sound%20sort%3Astars-desc) | 3 | [bangnvit/Push-Notification-V1](https://github.com/bangnvit/Push-Notification-V1)、[ankitgarg10001/NotifyMe](https://github.com/ankitgarg10001/NotifyMe)、[NguyenvantuanT/fcm-custom-notification-sound](https://github.com/NguyenvantuanT/fcm-custom-notification-sound) |
| 10 | [android notification channel sound immutable](https://github.com/search?type=repositories&q=android%20notification%20channel%20sound%20immutable%20sort%3Astars-desc) | 0 | 无结果 |
| 11 | [android WAV PCM loop](https://github.com/search?type=repositories&q=android%20WAV%20PCM%20loop%20sort%3Astars-desc) | 0 | 无结果 |
| 12 | [android MediaExtractor MediaCodec audio](https://github.com/search?type=repositories&q=android%20MediaExtractor%20MediaCodec%20audio%20sort%3Astars-desc) | 3 | [ZeroOneZeroR/android-audio-mixer](https://github.com/ZeroOneZeroR/android-audio-mixer)、[l376571926/MediaCodecMediaExtractorAudioTrackDemo](https://github.com/l376571926/MediaCodecMediaExtractorAudioTrackDemo)、[showlabor/AndroidPitchPlayer](https://github.com/showlabor/AndroidPitchPlayer) |
| 13 | [android notification content provider sound](https://github.com/search?type=repositories&q=android%20notification%20content%20provider%20sound%20sort%3Astars-desc) | 1 | [cncwebandroid/android-app-development-course-in-nagpur](https://github.com/cncwebandroid/android-app-development-course-in-nagpur) |
| 14 | [flutter custom notification sound ios](https://github.com/search?type=repositories&q=flutter%20custom%20notification%20sound%20ios%20sort%3Astars-desc) | 3 | [JohannesMilke/local_notifications_ii_example](https://github.com/JohannesMilke/local_notifications_ii_example)、[ishitgami/flutter_notification_background_example](https://github.com/ishitgami/flutter_notification_background_example)、[tranthienhau/flutter-custom-notification-sounds](https://github.com/tranthienhau/flutter-custom-notification-sounds) |
| 15 | [ios notification sound 30 seconds](https://github.com/search?type=repositories&q=ios%20notification%20sound%2030%20seconds%20sort%3Astars-desc) | 1 | [Ronald106/Surviv.io](https://github.com/Ronald106/Surviv.io) |
| 16 | [UNNotificationSound custom sound](https://github.com/search?type=repositories&q=UNNotificationSound%20custom%20sound%20sort%3Astars-desc) | 0 | 无结果 |
| 17 | [ios AVAudioFile PCM loop](https://github.com/search?type=repositories&q=ios%20AVAudioFile%20PCM%20loop%20sort%3Astars-desc) | 0 | 无结果 |
| 18 | [flutter duration ringtone preview](https://github.com/search?type=repositories&q=flutter%20duration%20ringtone%20preview%20sort%3Astars-desc) | 0 | 无结果 |
| 19 | [android alarm reminder app](https://github.com/search?type=repositories&q=android%20alarm%20reminder%20app%20sort%3Astars-desc) | 3 | [saschpe/BirthdayCalendar](https://github.com/saschpe/BirthdayCalendar)、[gameappstudio-official/alarm-manager-notification](https://github.com/gameappstudio-official/alarm-manager-notification)、[jimmy90109/geo_alarm](https://github.com/jimmy90109/geo_alarm) |
| 20 | [calendar reminder local notifications](https://github.com/search?type=repositories&q=calendar%20reminder%20local%20notifications%20sort%3Astars-desc) | 3 | [jin-taiyu/SubTrack](https://github.com/jin-taiyu/SubTrack)、[raspy135/pond](https://github.com/raspy135/pond)、[istiakrahman15/reminders](https://github.com/istiakrahman15/reminders) |

## 实际查阅与取舍

| 仓库 | Star（当日API） | 最近推送（UTC） | 许可证 | 查阅内容 |
| --- | ---: | --- | --- | --- |
| [MaikuB/flutter_local_notifications](https://github.com/MaikuB/flutter_local_notifications) | 2670 | 2026-12-06T07:02:04Z | BSD-3-Clause（已核对本机锁定23.0.4的LICENSE） | [README.md](https://raw.githubusercontent.com/MaikuB/flutter_local_notifications/master/flutter_local_notifications/README.md) |
| [rafaelsetragni/awesome_notifications](https://github.com/rafaelsetragni/awesome_notifications) | 826 | 2026-12-07T02:01:17Z | Apache-2.0 | [README.md](https://raw.githubusercontent.com/rafaelsetragni/awesome_notifications/master/README.md) |
| [saschpe/BirthdayCalendar](https://github.com/saschpe/BirthdayCalendar) | 76 | 2025-06-26T11:28:09Z | GPL-3.0 | [README.md](https://raw.githubusercontent.com/saschpe/BirthdayCalendar/master/README.md) |
| [flutter/flutter](https://github.com/flutter/flutter) | 181656 | 2026-12-07T11:21:47Z | BSD-3-Clause | [time_picker.dart](https://raw.githubusercontent.com/flutter/flutter/3.50.1/packages/flutter/lib/src/material/time_picker.dart) |
| [aosp-mirror/platform_frameworks_base](https://github.com/aosp-mirror/platform_frameworks_base) | 10818 | 2025-11-12T05:57:50Z | NOASSERTION | [RingtoneManager.java](https://raw.githubusercontent.com/aosp-mirror/platform_frameworks_base/master/media/java/android/media/RingtoneManager.java) |
| [ZeroOneZeroR/android-audio-mixer](https://github.com/ZeroOneZeroR/android-audio-mixer) | 72 | 2022-08-30T13:45:11Z | API未识别；不复制源码 | [README.md](https://raw.githubusercontent.com/ZeroOneZeroR/android-audio-mixer/master/README.md) |

- 每条日子新增 reminderHour/reminderMinute，旧记录缺省为 09:00。界面把提前天数和具体时分分开，保存预览、详情和实际时区排程使用同一时分。
- 采用 Flutter 现有 Material/Cupertino 时间选择器，沿用已锁定 Flutter 3.50.1，不增加 UI 依赖。按提醒日构造 TZDateTime，保留现有提前天数、公农历与设备时区处理。
- 使用原创共享 Dart PCM16 WAV 处理把短片段重复为 29 秒，加入短间隔与边缘淡入淡出；试听与通知使用同一生成文件。依赖平台已有解码桥接，避免同时引入新音频库。
- Android 为长铃声使用新文件和新的通知渠道标识，因为既有渠道的声音不能原地修改。系统默认声通过公开 RingtoneManager 接口读取；系统静音继续保持静音。
- iOS 应用内置、导入和录音声音使用 Library/Sounds 中的 29 秒 WAV；iOS 系统默认声由系统控制，界面说明其为短提示，新增记录默认选用应用内置声音。
- 不引入 BirthdayCalendar 的 GPLv3 源码，不采用已久未更新且许可未核验的 android-audio-mixer 代码，只参考其解码、重复播放的处理机制。awesome_notifications 当前主分支结构与现有依赖不同，不替换通知框架。
- 仍使用现有 Android 非精确提醒模式；本轮聚焦可选时分与约30秒音频，不申请额外的闹钟、后台播放或媒体读取权限。

## 平台依据

- [Apple UNNotificationSound](https://developer.apple.com/documentation/usernotifications/unnotificationsound)：自定义声音必须短于30秒，因此约30秒采用29秒。
- [Android通知渠道](https://developer.android.com/develop/ui/compose/notifications/channels)：渠道建立后声音行为不能由应用直接修改。
- [RingtoneManager](https://developer.android.com/reference/android/media/RingtoneManager)：使用getActualDefaultRingtoneUri/openDefaultRingtoneUri等公开接口读取默认音频。
- [Flutter showTimePicker](https://api.flutter.dev/flutter/material/showTimePicker.html)、[CupertinoDatePicker](https://api.flutter.dev/flutter/cupertino/CupertinoDatePicker-class.html)：使用平台时间选择器。

## 验证

已运行 Flutter 静态检查，零问题；全部35项测试通过。覆盖两端时分选择的取消、确认、保存和再次编辑，真实数据库重开及旧记录默认09:00，自定义时分与夏令时/跨时区排程，旧提醒历史迁移，以及全部12个内置短声生成29秒PCM、结尾音频和缓存复用。

Android release 已通过本机编译、v2签名、ZIP完整性和版本核验，与v1.2.0/v1.2.1签名一致。Android36模拟器[原生流程](https://github.com/qnctx/suisui-youyue/actions/runs/47848733560)通过：界面设定09:17，系统待发请求确实使用09:17；系统默认、两款内置、手机系统声音、录音与导入均生成29秒PCM16单声道WAV并使用新通知渠道。关屏后触发真实待发接收器，系统发布对应声音URI的通知；重启进程后仍保留选择。验证的是实际文件、系统排程与接收器投递，未测量真机扬声器时长或非精确闹钟自然延迟。

iPhone两份最终包[云端构建](https://github.com/qnctx/suisui-youyue/actions/runs/47845366651)成功，模拟器安装启动通过。下载后核对SHA-256、ZIP完整性、1.3.0（5）、应用标识、最低iOS15和12个原始WAV；模拟器ARM64/x86_64与真机ARM64架构正确。两端包内图标逐像素匹配选定资源。真机iPhone包未签名，声音投递仍需签名后真机验收。

安装包、SHA256SUMS、界面截图和结构化验证记录保存在本机build/mobile-v1.3.0/。应用源码为607f31d；Android原生验收提交beb219d仅在此后修正CI镜像配置，应用代码相同。
