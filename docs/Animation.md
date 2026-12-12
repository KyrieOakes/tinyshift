# TinyShift 的二维角色动画

固定镜头保留街景里的景深和光线，角色、面包、收银道具与界面分层绘制。两张原始参考图保存在 [references](references)。[春日营业中](shots/spring.png)与[黄昏最后一单](shots/evening.png)是 SpriteKit 实际输出的场景。首版无需 Blender。

## 先看一笔订单

运行 `swift run TinyShift --demo` 可直接预览。在主页点「试营业」。「街市一分钟」从开张起按实际速度播放，春日默认小鸭，黄昏默认小刺猬。「第一单」和「最后一单」从顾客开始走近时播放。三个片段都用真实的订单规则，播放到顾客走出画面为止，不记入统计。

空格键暂停或继续，左右方向键逐帧移动，拖动滑块回看，篮子按钮跳到夹取前。

帧率只有 4 和 24 两档，默认正常模式 24 帧。切换时检查承重脚、夹尖、托盘、袋沿和接袋时点。低帧率可以略过画面，程序仍会完整结算每次库存变动。试营业的单帧步进对应所选帧率。

## 时间与画面的分工

| 代码 | 职责 |
| --- | --- |
| `TinyShiftCore/Session.swift` | 记录有效时段、暂停、恢复与截止时刻 |
| `TinyShiftCore/Market.swift` | 依种子排出订单。给定已用秒数即可还原当前服务状态和面包归属 |
| `BakeryScene/Walk.swift` | 从服务时间倒推走近、挑选、上前、购买和离开的时点，计算脚掌接地位置 |
| `BakeryScene/StreetLife.swift` | 预排街坊的近路、远路、结伴和挥手，用相同的步态算法绘制 |
| `BakeryScene/Street.swift` | 按街景裁出摊角、前景植物、树木和桥栏等遮挡层 |
| `BakeryScene/Visitors.swift` | 根据落脚、身体重心、视线和交易阶段选择身体、手臂、钱币与纸袋 |
| `BakeryScene/Counter.swift` | 共用筐和托盘、茶歇姿势与低能耗版店主 |
| `BakeryScene/BakerMotion.swift` | 正常模式按订单时刻计算头、尾巴、手腕、夹尖、袋口与硬币位置 |
| `BakeryScene/BakerArt.swift`、`BakerStage.swift` | 原画表情、袖子、夹子与袋口的裁片和柜台前后遮挡 |
| `BakeryScene/MarketScene.swift` | 合成背景与招牌，复用场景节点，按遮挡关系绘制，再加轻量环境动效 |
| `TinyShift/Stage.swift` | 连接 SwiftUI 和 SpriteKit。按可见性、暂停状态和帧率调整绘制 |
| `ScenePreview` | 用相同场景和订单做离屏渲染。不会访问个人统计或发送通知 |

不要用动画完成回调增加销量。重新绘制、暂停、回放或睡眠唤醒后，应能从同一个时间点得到同样的交易结果。画面没有轮播视频。

## 角色和道具怎样接上

**番茄** 先点头，再低头选面包。自然摆尾和重心移动略微错开。正常模式用原图的头部、闭眼与嘴型，配合 `Aprons` 的围裙、尾巴、袖子和爪子，在每个时刻计算姿势。夹子两片共用铰链。将夹尖到达面包筐和托盘的时刻固定，再沿弧线反推手腕。面包在两片夹头之间，前臂随伸手动作越过筐沿。

**小柏** 在收款前先打招呼。番茄把面包放下时，小柏让出托盘边的位置，伸手装袋。绘制时让面包和爪子进入纸袋前沿的遮挡区。硬币到手后跟随手腕，到递袋时再由顾客接稳。同一只爪子不会又拿硬币又装袋。

**帧率** 只影响采样和取图。正常模式默认每秒 24 帧，头、袖口、手腕和尾巴在相邻两帧间有独立的位移和旋转。低能耗保持每秒 4 帧，用原来的 `FoxCarry`、`BunnyService`、`BunnyLift` 等完整关键姿势。两档使用同一笔订单和同一时间线，切换时不会加速、跳单或重播。不同姿势在同一事件上允许有细微的美术差异。

**顾客。** 小熊、小鸭、浣熊和小刺猬共用路线计算，各自有步幅、节奏、脚掌和肩膀的标记。承重脚钉在地面，另一只脚抬起、前摆、落地。脚下的阴影随脚掌高度变化。`Glance` 负责平视和停稳后微微抬头，`StreetGaze` 负责看路、眨眼和查看纸袋。只有在柜台站稳后才仰头看店员。离开时先看前方，稍低头看看纸袋，再继续前行。

**到店时刻。** 从交袋时刻减掉服务、招呼、上前、挑选和走近所需的时间。按角色和场景的实际步距计算两段步行。首单和末单挑选 1 秒，到柜台站稳后 0.75 秒开始服务。其他单挑选 0.64–1.42 秒。只有一单时同样处理。最后交袋时停止计时和记账，客人稍停后走完离场路线。点返回可随时离开。

## 街坊的两条路

[春日的挥手](shots/street-spring.jpg)和[黄昏的结伴散步](shots/street-evening.jpg)取自「街市一分钟」。街坊不进入交易状态。近路通常一两位同行，远路至多一位。近路在每次顾客入场前留空。远路上的街坊能沿石板路走进树后，或踏上拱桥从栏杆后经过。临近收摊时，每位街坊都能沿原路走到遮挡处或画面外。

- `Strollers`、`Neighbors` 每行一位街坊，三格依次是身体、袖子和鞋。身体上登记髋部和肩缝，袖子的旋转中心固定在肩缝。手臂与脚步反向摆动，挥手时单独控制近侧手臂。店主空闲时偶尔回礼。
- 营业开始时用订单种子派生独立的散步路线。按每 12 秒分段存放途经该时段的行程，绘制时只查询当前时段。切换帧率、暂停、快进和读档均不重排。旧存档缺少种子时保留原订单，用固定种子安排街坊。
- 休息时没有街坊。打开「减少环境动效」或系统的减弱动态效果后，街坊隐藏，顾客的购买、交袋和离场仍照常完成。

## 换图与坐标

1. 把可复用的 PNG 放在 `Sources/BakeryScene/Resources/Art`。保持透明底、独立轮廓和足够间距。场景平面使用 1585 × 992，原始构图和对齐为偶数像素的导出画面为 1586 × 992。
2. 在 `Frames.json` 登记每格的左、上、右、下边界，右下不含。可选的第 5、6 个值标记腰线、脚底或肩点，第 7、8 个值标记夹尖、掌心或袋口。坐标用原始像素，从左上向右下增加。
3. 换图后重新标定。特别核对 `Street.swift` 的花盆和喷泉、`Sleeves.swift` 的前臂、`Goods` 的筐沿、`BunnyLift` 的袋沿和独立木牌文字。春日与黄昏站位不同，避免整体镜像中文字。
4. 运行 `python scripts/check_assets.py` 检查 PNG、透明区、边界与锚点，再运行 `swift test`。切换四位顾客、两个场景及三个片段。确认两档帧率都能完成交接，街坊不会半路消失，售罄后没有下一位买家。

## 离屏复核

在仓库根目录执行，需支持 Metal 的 Mac。下列命令依次导出春日首单、黄昏末单、街市一分钟和 40 分钟营业的三个时刻。试营业的秒数从该段开场起算，普通场景从本轮学习开始起算。顾客编号 0–3 依次是小熊、小鸭、浣熊和小刺猬。

```sh
swift run ScenePreview --market spring --trial first --guest 0 --times 3,7.8,12.14,15.08,18.36,20 --output dist/proofs/spring
swift run ScenePreview --market evening --trial last --guest 3 --times 3,12.5,18.85,19.5,22.8 --output dist/proofs/evening
swift run ScenePreview --market spring --trial minute --times 0,13,44,49.25,60,66 --output dist/proofs/minute
swift run ScenePreview --minutes 40 --seed 71 --times 0,2399,2400 --output dist/proofs/live
```

视频导出脚本需要开发机的 FFmpeg 支持 libx264。应用本身不需要 FFmpeg。脚本以每秒 24 帧导出带圣诞配乐与柜台音效的 MP4，省略 SwiftUI 计时与控制层，不覆盖已有文件。离线音轨和实时播放共用订单时间、素材与默认音量，详见[声音说明](Sound.md)。

```sh
scripts/render-preview.sh spring first 0 dist/spring.mp4
scripts/render-preview.sh evening last 3 dist/evening.mp4
scripts/render-preview.sh spring minute 1 dist/spring-minute.mp4
scripts/render-preview.sh evening minute 3 dist/evening-minute.mp4
```

`ScenePreview` 可加 `--reduced-motion` 检查减少动效的画面，或加 `--whole` 取样整个试营业片段。可用 `--frames` 指定连续画面数量，`--fps` 调整取样频率，`--rate` 设为 4 或 24 选择低能耗或正常模式。数据流模式 `--raw` 输出 BGRA 像素。批量帧和视频放在忽略的 `dist/`，原始概念图和代表性画面单独保留。
