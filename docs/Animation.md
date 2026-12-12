# TinyShift 的二维角色动画

固定镜头保留街景里的景深和光线，角色、面包、收银道具与界面分层绘制。两张原始参考图保存在 [references](references)。[春日营业中](shots/spring.png)与[黄昏最后一单](shots/evening.png)是 SpriteKit 实际输出的场景。首版无需 Blender。

## 先看一笔订单

在主页点「试营业」，选择第一单或最后一单，再选顾客。用空格键暂停，左右方向键逐帧移动，拖动滑块回看，篮子按钮跳到夹取前。试营业使用真实订单，只裁掉营业中的长等待。关闭时不会结算。

帧率只有 4 和 12 两档。切换时检查承重脚、夹尖、托盘、袋沿和接袋时点。低帧率可以略过画面，程序仍会完整结算每次库存变动。试营业的单帧步进对应所选帧率。

## 时间与画面的分工

| 代码 | 职责 |
| --- | --- |
| `TinyShiftCore/Session.swift` | 记录有效时段、暂停、恢复与截止时刻 |
| `TinyShiftCore/Market.swift` | 依种子排出订单。给定已用秒数即可还原当前服务状态和面包归属 |
| `BakeryScene/Walk.swift` | 对每一单建立顾客走近、等候、上前、购买和离开的完整路线 |
| `BakeryScene/Visitors.swift` | 根据落脚、身体重心、视线和交易阶段选择身体、手臂、钱币与纸袋 |
| `BakeryScene/Counter.swift` | 选择两位店主的姿势，显示筐、夹子、托盘、装袋和交接 |
| `BakeryScene/MarketScene.swift` | 合成背景与招牌，复用场景节点，按遮挡关系绘制，再加轻量环境动效 |
| `TinyShift/Stage.swift` | 连接 SwiftUI 和 SpriteKit。按可见性、暂停状态和帧率调整绘制 |
| `ScenePreview` | 用相同场景和订单做离屏渲染。不会访问个人统计或发送通知 |

不要用动画完成回调增加销量。重新绘制、暂停、回放或睡眠唤醒后，应能从同一个时间点得到同样的交易结果。画面没有轮播视频。

## 角色和道具怎样接上

**番茄。** 夹取前移向当前品种的筐，低头看面包。以围裙腰线为基准，夹尖标记决定夹住的面包位置。`FoxCarry` 画了近侧手臂的六个姿势。袖口和夹子经过高高的法棍时，`Sleeves.swift` 用同一张图的局部遮罩把前臂重画到筐前。放下后，面包沿托盘稍微滑入预定位置。

**小柏。** 夹取时先和顾客互动，番茄伸手过来时让出位置。托盘齐备后切到 `BunnyService` 和 `BunnyLift`。抬手时面包跟着爪尖。手伸入袋口时再画一层袋子前沿。收钱与递袋分开，硬币只出现一次。

**顾客。** 小熊、小鸭、浣熊和小刺猬共用路线计算，各自有步幅、节奏、脚掌和肩膀的标记。承重脚钉在地面，另一只脚抬起、前摆、落地。脚下的阴影随脚掌高度变化。`Glance` 负责平视和停稳后微微抬头，`StreetGaze` 负责看路、眨眼和查看纸袋。只有在柜台站稳后才仰头看店员。离开时先看前方，稍低头看看纸袋，再继续前行。

**顾客何时离开。** 每位顾客都对应真实订单。有人提前等候时，上一位离场和下一位走近可以同屏。最后一单单独进场。倒计时到零后，收摊画面仍允许最后一位客人走出镜头。点返回可随时离开。

## 换图与坐标

1. 把可复用的 PNG 放在 `Sources/BakeryScene/Resources/Art`。保持透明底、独立轮廓和足够间距。场景平面使用 1585 × 992，原始构图和对齐为偶数像素的导出画面为 1586 × 992。
2. 在 `Frames.json` 登记每格的左、上、右、下边界，右下不含。可选的第 5、6 个值标记腰线、脚底或肩点，第 7、8 个值标记夹尖、掌心或袋口。坐标用原始像素，从左上向右下增加。
3. 换图后重新标定。特别核对 `Street.swift` 的花盆和喷泉、`Sleeves.swift` 的前臂、`Goods` 的筐沿、`BunnyLift` 的袋沿和独立木牌文字。春日与黄昏站位不同，避免整体镜像中文字。
4. 运行 `python scripts/check_assets.py` 检查 PNG、透明区、边界与锚点，再运行 `swift test`。切换四个顾客、两个场景及首尾订单。确认两种帧率都能完成交接，最后一单没有多出的路人。

## 离屏复核

在仓库根目录执行，需支持 Metal 的 Mac。下列命令分别导出春日首单、黄昏末单和真实计时的三个时刻。试营业的秒数从该段开场起算，普通场景从本轮学习开始起算。顾客编号 0–3 依次是小熊、小鸭、浣熊和小刺猬。

```sh
swift run ScenePreview --market spring --trial first --guest 0 --times 3,7.8,12.14,15.08,18.36,20 --output dist/proofs/spring
swift run ScenePreview --market evening --trial last --guest 3 --times 3,12.5,18.85,19.5,22.8 --output dist/proofs/evening
swift run ScenePreview --minutes 40 --seed 71 --times 0,2399,2400 --output dist/proofs/live
```

视频导出脚本需要开发机的 FFmpeg 支持 libx264。应用本身不需要 FFmpeg。脚本按 12 帧每秒输出无声 MP4，不覆盖已有文件。

```sh
scripts/render-preview.sh spring first 0 dist/spring.mp4
scripts/render-preview.sh evening last 3 dist/evening.mp4
```

开发机可用 `--frames` 指定连续画面数量，`--fps` 调整取样频率，`--rate` 设为 4 或 12 调整关键姿势的节奏。数据流模式 `--raw` 输出 BGRA 像素。批量帧和视频放在忽略的 `dist/`，原始概念图和代表性画面单独保留。
