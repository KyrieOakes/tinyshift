# TinyShift 协作说明

## 开始前

- 先读 [首版设计](docs/MVP.md)。产品名为 TinyShift，店名按「番茄 小柏的面包房」保留中间空格。狐狸叫番茄，兔子叫小柏。仓库文档和面向用户的说明以简体中文为主。
- 处理仓库代码时，如果根目录已有 `.codegraph/`，先用 `codegraph_explore` 或 `codegraph explore` 定位代码，再按需要读文件或搜索。未建立索引则跳过 CodeGraph，不自行创建索引。
- 首版使用 SwiftUI、SpriteKit 和二维关键姿势。改动画时先读 [逐帧美术规范](docs/Animation.md)。后续变动请同步更新设计稿中的默认值、统计规则和验收清单。

## 开发环境

使用 Miniconda 的 `Tomato-Clock` 环境。Conda 环境名不能包含空格，故用连字符。Python 3.12 用于素材与数据检查，Pillow 读取图片，NumPy 核对像素数组。原生应用的技术路线与 Python 工具环境分开。

已有环境时，在仓库根目录执行以下命令。

```sh
conda activate Tomato-Clock
python -V
python -m pip check
python -c "from pathlib import Path; from PIL import Image; import numpy as np; files=sorted(Path('docs/references').glob('*.png')); assert len(files)==2; [Image.open(p).verify() for p in files]; print([(p.name, np.asarray(Image.open(p)).shape) for p in files])"
```

两张原图均应可读，原始大小为 1586 × 992。非交互终端可使用 `conda run -n Tomato-Clock python -V`。新机器首次安装使用 `conda env create -f environment.yml`。已有 Python 3.12 虚拟环境可改用 `python -m pip install -r requirements.txt`，两种方法任选其一。更新依赖时同步维护两份环境清单，避免把本机绝对路径、环境目录、缓存或凭据写进版本库。

## 交互与画面

- 每轮先选场景和时长，再手动启动。春日优先，黄昏同样拥有完整的营业与休息流程。学习与休息都不自动续轮。
- 番茄只负责夹取、放到衬纸托盘。小柏在夹取期间招呼并回应客人，待番茄松夹后装袋、收钱、递袋。不能同时让同一只手做两件事。客人接稳纸袋才更新售出份数。
- 以有效计时决定状态，避免依赖帧数或动画回调结算。测试库存守恒、暂停、提前结束、唤醒校时、最后一份、重复通知与跨周统计。
- `docs/references/` 保存两张未经修改的美术参考图。成品木牌使用中文店名。对照两图检查角色比例、毛绒质感、近远景虚化、遮挡与光影。动作应有清晰的重心、关节和道具接触。先验证短片段，再扩展动作与客人。
