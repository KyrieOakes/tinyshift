# 幸福面包房的声音

春日小镇播放《糖霜初雪》，黄昏街市播放《窗边暖灯》。两首圣诞小曲都是 6/8 拍，八音盒与弱音钢琴轮流带旋律。前者约两分钟，雪橇铃在换句时出现，后者约两分二十三秒，拨弦更疏，尾音更长。调性分别是 D 大调和降 B 大调。两首均可循环，末尾的余响已混入开头。

## 声音素材

| 类别 | 文件 | 作用 |
| --- | --- | --- |
| 背景音乐 | `SugarSnow.m4a`、`Lamplight.m4a` | 立体声 AAC，48 kHz，跟场景走 |
| 番茄 | `TomatoHum`、`TomatoHello`、`TomatoReply` | 偏低的轻哼、招呼、应答 |
| 小柏 | `BaiHello`、`BaiReply`、`BaiThanks` | 较轻亮的问好、应和与送客 |
| 动作音效 | `Tongs`、`Tray`、`Paper`、`Coin`、`HandOver` | 夹紧、落盘、装袋、硬币到手和递袋 |

短音用 48 kHz 单声道 PCM WAV。所有旋律、音色、拟声和柜台音效均在本仓库编写与合成。拟声通过音高滑动、共振峰和气息模拟两只动物交谈，没有真人录音、语音克隆或外部曲库。运行时无需网络或麦克风。

## 重做音色

`scripts/carols.py` 是两首乐曲的分句、配器和音符。`scripts/compose_audio.py` 生成声音，使用项目已有的 NumPy 与 macOS 自带的 `afconvert`。预置文件随项目提供。需要改音色时可先渲染到另一个目录比较，避免覆盖原有文件。

```sh
conda activate Tomato-Clock
python scripts/compose_audio.py --output .build/sound-candidates
python scripts/compose_audio.py --only sounds --output .build/sound-candidates
swift run ScenePreview --trial minute --market spring --soundtrack
```

不传 `--output` 会更新 `Sources/BakeryScene/Resources/Sound/`。只改乐曲时传 `--only music`。保持新音符包络起落平缓，保留不同音轨叠加的余量。检查乐曲首尾接点、左右声道和音量。试听时无需调整系统音量。

## 时间线

`Soundtrack` 用有效秒数描述每次声音。每份面包按实际夹取、放盘时间响两次，纸袋声在面包进入袋口时出现，每笔只收一次钱。首尾两单有完整的对话，较长的学习段会穿插只听见动作的订单。休息段只有配乐。嘴型与轻哼依据同一时间表，关闭声音不影响面部表情。素材和音量都不影响库存、专注时间与销量。

`ScenePreview --soundtrack` 可打印指定订单计划的声音和时间，用于离线对齐，时间从本轮开始计算。完成时的提示音仍由原有的通知与提示设置控制。
