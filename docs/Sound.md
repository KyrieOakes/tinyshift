# 幸福面包房的声音

春日小镇播放《糖霜初雪》，黄昏街市播放《窗边暖灯》。两首原创圣诞小曲都是 6/8 拍，八音盒与弱音钢琴轮流带旋律。前者约两分钟，雪橇铃在换句时出现，后者约两分二十三秒，拨弦更疏，尾音更长。调性分别是 D 大调和降 B 大调。两首均可循环，末尾的余响已混入开头。

## 小喇叭

主页、统计、学习、休息和试营业都可打开。音乐、动作音效各有一个开关，默认都开启，音量为 75%。音量条左边的喇叭可以静音或恢复原音量。仅修改面包房的音量，系统与完成提醒保持原设置。主页平时没有音乐，点「试听」能听到约 11 秒的夹取、落盘、装袋与交接，关闭面板立即停止。试听和试营业都不计入统计。

## 声音素材

| 类别 | 文件 | 作用 |
| --- | --- | --- |
| 背景音乐 | `SugarSnow.m4a`、`Lamplight.m4a` | 立体声 AAC，48 kHz，跟场景走 |
| 动作音效 | `Tongs`、`Tray`、`Paper`、`HandOver` | 夹紧、落盘、装袋和递袋 |
| 完成提示 | `Completion.wav` | 学习和休息到点共用，2.18 秒的上行三音 |

短音用 48 kHz 单声道 PCM WAV。所有旋律、音色和柜台音效均在本仓库编写与合成。运行时无需网络或麦克风。

## 到点提醒

偏好设置里的「完成时播放提示音」默认开启。点「试听」只试听一次，不更改开关。弱音钢琴配少量八音盒音色，按 G4、D5、G5 依次奏出，尾音自然淡出。学习和休息归零时，先停止面包房声音，再提示一次。关掉音乐、动作音效或调低面包房音量均不影响它。开张提醒没有提示音。

系统通知使用同一段 PCM 音频。按 [Apple 自定义通知声音要求](https://developer.apple.com/documentation/usernotifications/unnotificationsound)，构建时将该文件单独放在主应用的 `Contents/Resources/Completion.wav`，SwiftPM 直接读取 `Sound` 子目录。系统按权限成功安排的声音和横幅由系统负责。任一项无法安排时，应用在目标时间本地补上该项。窗口内卡片 7 秒后收起。点击系统通知唤回窗口，确认按钮仍由用户操作。应用退出后只有已安排的系统通知可用。

学习目标达成 3 秒后，仍在学习时从当前播放位置接回配乐。新订单沿用夹取、落盘、装袋、递袋音效。补货只更新后续音效，不重启配乐、不重复响完成音。休息归零后保持安静，直到用户确认。

## 重做音色

`scripts/carols.py` 是两首乐曲的分句、配器和音符。`scripts/compose_audio.py` 生成声音，使用项目已有的 NumPy 与 macOS 自带的 `afconvert`。预置文件随项目提供。需要改音色时可先渲染到另一个目录比较，避免覆盖原有文件。

```sh
conda activate Tomato-Clock
python scripts/compose_audio.py --output .build/sound-candidates
python scripts/compose_audio.py --only sounds --output .build/sound-candidates
python scripts/compose_audio.py --only completion --output .build/sound-candidates
swift run ScenePreview --trial minute --market spring --soundtrack
```

不传 `--output` 会更新 `Sources/BakeryScene/Resources/Sound/`。只改乐曲时传 `--only music`。保持新音符包络起落平缓，保留不同音轨叠加的余量。检查乐曲首尾接点、左右声道和音量。试听时无需调整系统音量。

## 时间线

`Soundtrack` 用有效秒数描述每次声音。每份面包在夹起和放盘时各有一次轻响，纸袋声在面包进入袋口时出现。店主用动作招呼客人，收钱时只显示硬币交接，柜台铃保持安静。休息段只有配乐。素材和音量都不影响库存、专注时间与销量。

`ScenePreview --soundtrack` 可打印指定订单计划的声音和时间，用于离线对齐，时间从本轮开始计算。完成时的提示音仍由原有的通知与提示设置控制。

`ShopAudio` 只预约下一个音效或配乐淡出的时间。切换帧率不会重启音轨，关掉两项或静音会取消声音定时器。暂停、提前结束和关闭试营业立即停声。继续、唤醒或跳转时从有效秒数恢复配乐，不补播已经错过的声音。最后一次交接不增加计时时长。

开发时可用 `swift run ScenePreview --market spring --trial minute --whole --audio .build/order.wav` 导出单独的混音，也可以按[预览说明](Animation.md)导出含声音的 MP4。离线工具一次最多混合三分钟，以限制临时缓冲区大小。实时计时不受该限制。
