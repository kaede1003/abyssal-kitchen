---
name: "深渊厨房：地心美食"
description: "胡椒号的 Godot 4 桌面界面，涵盖地表整备、下井、营业和航行。"
colors:
  amber: "#ffc363"
  gold: "#ffda80"
  mint: "#6ee6c2"
  red: "#ff7766"
  cream: "#fff1d5"
  dim: "#afc3d6"
  ink: "#101728"
  button: "#253753"
  button-ink: "#301f22"
  mint-ink: "#102435"
  danger: "#692f40"
  quiet: "#152338d9"
  selected: "#303d4d"
  disabled: "#1a273a"
  disabled-text: "#8496a8"
  workshop: "#181e2b"
  slider: "#344760"
  tooltip: "#101520fc"
  enamel: "#ffcb71"
  enamel-ink: "#281a25"
  coral: "#e6433b"
  ivory: "#fff2d1"
  oxygen: "#69d3fb"
  alert: "#ff7057"
  copper: "#b96239"
  paper: "#ffe8bb"
  print: "#45272a"
  leaf: "#236649"
  oxide: "#ae392d"
  till: "#c23c29"
  milk: "#ffedce"
typography:
  display: {fontFamily: "Ark Pixel 12px Prop zh-Hans", fontSize: "132px", fontWeight: 400}
  headline: {fontFamily: "Ark Pixel 12px Prop zh-Hans", fontSize: "36px", fontWeight: 400}
  instrument: {fontFamily: "Ark Pixel 12px Prop zh-Hans", fontSize: "24px", fontWeight: 400}
  title: {fontFamily: "Noto Sans CJK SC", fontSize: "32px", fontWeight: 700}
  body: {fontFamily: "Noto Sans CJK SC", fontSize: "21px", fontWeight: 700}
  label: {fontFamily: "Noto Sans CJK SC", fontSize: "18px", fontWeight: 700}
  status: {fontFamily: "Noto Sans CJK SC", fontSize: "19px", fontWeight: 700}
  ticket: {fontFamily: "Noto Sans CJK SC", fontSize: "24px", fontWeight: 700}
  till: {fontFamily: "Noto Sans CJK SC", fontSize: "31px", fontWeight: 700}
rounded:
  meter: "3px"
  chip: "5px"
  tooltip: "5px"
  button: "7px"
  panel: "8px"
spacing:
  tooltip-y: "7px"
  tooltip-x: "13px"
  popup-margin: "12px"
  workshop-row-gap: "8px"
  toolbar-gap: "13px"
  ticket-inset: "24px"
components:
  button-default: {backgroundColor: "{colors.button}", textColor: "{colors.cream}", typography: "{typography.body}", rounded: "{rounded.button}"}
  button-primary: {backgroundColor: "{colors.amber}", textColor: "{colors.button-ink}", typography: "{typography.body}", rounded: "{rounded.button}"}
  button-mint: {backgroundColor: "{colors.mint}", textColor: "{colors.mint-ink}", typography: "{typography.body}", rounded: "{rounded.button}"}
  button-danger: {backgroundColor: "{colors.danger}", textColor: "{colors.cream}", typography: "{typography.body}", rounded: "{rounded.button}"}
  button-quiet: {backgroundColor: "{colors.quiet}", textColor: "{colors.cream}", typography: "{typography.status}", rounded: "{rounded.button}"}
  button-selected: {backgroundColor: "{colors.selected}", textColor: "{colors.gold}", typography: "{typography.status}", rounded: "{rounded.button}"}
  button-disabled: {backgroundColor: "{colors.disabled}", textColor: "{colors.disabled-text}", rounded: "{rounded.button}"}
  workshop-tab: {textColor: "{colors.dim}", typography: "{typography.instrument}", width: "157px", height: "55px"}
  workshop-tab-selected: {textColor: "{colors.gold}", typography: "{typography.instrument}", width: "157px", height: "55px"}
  clue-chip: {textColor: "{colors.amber}", typography: "{typography.status}", rounded: "{rounded.chip}", width: "53px", height: "45px"}
  volume-slider: {backgroundColor: "{colors.slider}", width: "405px", height: "47px"}
  tooltip: {backgroundColor: "{colors.tooltip}", textColor: "{colors.cream}", typography: "{typography.label}", rounded: "{rounded.tooltip}", padding: "7px 13px"}
  land: {backgroundColor: "{colors.enamel}", textColor: "{colors.enamel-ink}", typography: "{typography.instrument}", width: "196px", height: "67px"}
  order-slip: {backgroundColor: "{colors.paper}", textColor: "{colors.print}", typography: "{typography.ticket}", width: "216px", height: "168px"}
  order-slip-five: {width: "194px", height: "168px"}
  till: {backgroundColor: "{colors.till}", textColor: "{colors.milk}", typography: "{typography.till}", width: "250px", height: "99px"}
---

# Design System: 深渊厨房：地心美食

## Overview

**Creative North Star: "胡椒号的舷窗与柜台"**

在地表，玩家能从船外看见吧台。夜里船身占据更大画幅，脚架、建成的接驳平台和候餐队伍仍留在画面里。柜台上的横菜单换成订单，打烊时再换成账单。

下井看绞盘和氧气表，航行看星名旁的燃料数。场景中央留给矿工、食客和公转的行星。飞船收舱与展开、像素星图、地表餐厅均为可玩候选，仍待产品方单独确认美术。

**Key Characteristics:**

- 珊瑚红船壳和奶白条纹贯穿着陆、营业与启航。
- 金色标目标，薄荷绿标当前位置，纸单以秒数和颜色一起显示紧迫程度。
- 游戏场景中的操作提示和快捷键只在鼠标悬停时显示。

### 图像出处

`game/art/vista/` 内的四张原始图集由 [Godot 烘焙脚本](tests/vista_bake.gd) 和 [像素绘制工具](tests/vista_paint.gd) 生成。

| 图集 | 绘制源与用途 |
| --- | --- |
| `land0.png`、`land1.png`、`land2.png` | [天空](tests/vista_sky.gd) 与 [地形](tests/vista_terrain.gd) 分别绘制赤色台地、菌林湿地和极光冰原。每张 960 × 1960，上下各 980 像素存放昼夜图层，近景崖壁经 1px 岩层精修并写入 `tEXt Source` 出处。 |
| `spacecraft.png` | [船体图集](tests/vista_ship.gd) 以 768 × 352 存放船身及活动部件，经 1px 高清轮廓精修。[船体装配](game/art/vista_craft.gd) 让上下舱门分开滑动，机库建成后伸出接驳平台。 |
| `diners_hd.png`、`beasts_hd.png`、`icons_hd.png` | 位于 `game/art/cast/` 的 4× 高清像素图集，分别承载 10 名食客/员工的分层骨架、5 种洞穴战斗怪物（含首领）的分层骨架及 58 个 48 × 48 菜品/工具/系统图标，布局见 [hd_layout.gd](game/art/cast/hd_layout.gd) 与 [icons_layout.gd](game/art/cast/icons_layout.gd)，并由 [atlas_origin.py](tools/atlas_origin.py) 写入出处元数据。 |

[角色和食物](game/art/cast_rig.gd) 保留原始像素字模回退与校验契约，实机由 [cast_diners.gd](game/art/cast_diners.gd)、[cast_beasts.gd](game/art/cast_beasts.gd) 与 [cast.gd](game/art/cast.gd) 驱动 4× 高清图集。[pixel_crisp.gdshader](game/art/pixel_crisp.gdshader) 为 1440p/2560p/4K 提供分辨率自适应锐化双线性缩放。[矿层](game/world/cavern_atlas.gd) 运行时绘制，[行星](game/space/planet.gdshader) 由着色器生成，[星云](game/space/cosmos.gd) 缓存为 960 × 540 高清纹理。[应用图标](game/assets/mark.svg) 使用矢量路径。实机截图仅供复核。

## Colors

船壳沿用珊瑚红和象牙白。操作区根据底材分别使用深色仪表与浅色纸张。色值以页首为准。

| 位置 | 颜色与用法 |
| --- | --- |
| 地表和星图 | `enamel` 配 `enamel-ink` 标出下井和降落。星图用 `amber` 圈定目标，`mint` 配三角标识当前行星，航耗超出余量时数字变为 `red`。 |
| 井下 | 氧气通常为 `oxygen`。氧气剩余不超过 25 秒、生命不超过 20% 或绳长达到上限的 97% 时，对应读数转为 `alert`。 |
| 餐厅 | `copper` 夹住 `paper`，菜名用 `print`。等餐用 `leaf`，急客用 `copper`，不足 5 秒转为 `oxide`。右侧餐铃用 `till` 配 `milk`。 |
| 整备与设置 | `cream` 写正文，`dim` 写辅助信息，`gold` 标当前页。缺少的材料标红，安装按钮同时置灰。 |

## Typography

[方舟像素字体](game/assets/fonts/ArkPixel12.ttf) 用于标题字、星名和仪表。[Noto Sans CJK SC](game/assets/fonts/NotoSC-Bold.otf) 用于说明、数值和纸单。两者随游戏打包，授权见 [Ark Pixel](game/assets/legal/ArkPixel-OFL.txt) 与 [Noto](game/assets/legal/Noto-OFL.txt)。

- [标题字](game/art/wordmark.gd) 逐字绘制，字心相隔 140 像素，八层描边叠出红色底边。日期、星系名和标题菜单使用 `headline`，页签与星名使用 `instrument`。
- [通用标签](game/ui/ui.gd) 的额外行距为 2 像素，自动折行的段落为 5 像素。[自定位提示](game/ui/hover.gd) 用 3 像素行距。纸单突出菜名，下一行放状态或秒数。

## Layout

[逻辑画布](project.godot) 为 1440 × 810，按 16∶9 等比缩放，启用 HiDPI 和像素对齐。最小窗口为 960 × 540。[分辨率选项](game/core/game.gd) 随桌面可用面积筛选，最高 3840 × 2160。界面坐标使用逻辑像素，地表和洞穴用 480 × 270 美术坐标，文字另绘。

| 场景 | 固定位置与间距 |
| --- | --- |
| [地表](game/screen/camp.gd) | 日期和星名靠左上，资源靠右上。左下五个工具键各 76 × 77，横向间隔 13。右下主键随昼夜切换。 |
| [整备](game/screen/workshop.gd) | 窗体从 (100, 50) 起，占 1240 × 710。装备与设施共用左列，行距 8。右侧保留模型、材料和操作。 |
| [井下](game/world/dive_hud.gd) | 左上生命与氧气，右上深度与绞盘，底部工具带 516 × 66。背包分开显示负重与容量。 |
| [餐厅](game/food/dinner.gd) | 地面在 y = 570，木柜台从 y = 582 起，高 228。六道菜各占 156 宽。三、四、五座的订单中心距分别为 269、252、211。 |
| [星图](game/screen/chart.gd) | 左上星系、右上十二格燃料、左下缩放、右下降落。天体缩放范围为 0.8 至 2.35 倍，角落仪表保持原尺寸。 |

## Elevation & Depth

[地表](game/art/vista.gd) 以不同速度移动云、山脊与近岸。通用面板关闭阴影，靠轮廓和下沿区分按压状态。井下仪表向下投影 4 像素。餐厅纸单向右下投影 (5, 9)，悬停时纸张上移 5 像素，铜夹固定。

## Shapes

通用按钮用 2 像素描边，主色与薄荷色按钮下沿厚 5 像素，其余有框按钮厚 3 像素。[仪表](game/ui/instruments.gd) 用阶梯切角，[纸单](game/food/counter.gd) 用 2 像素台阶和不齐的撕边。星图用细引线和四段圆弧标识目标。

## Components

- **整备与设置**　页签以金色短线标记当前页，空日志只留图标和「暂无航行记录」。常规按钮悬停时底色提亮 12%，按下时压暗 15%。音量滑杆按 1% 步进。游戏通过场景按键处理快捷操作，通用按钮关闭原生焦点。
- **悬停提示**　系统提示延迟 0.25 秒。柜台提示的底边贴近 y = 576，井下提示避开矿工，开凿或射击时收起。星图的地貌和物资详情也随指针离开而消失。关闭悬停提示后只保留名称、航耗和目标标记。完整键位可在玩家主动打开的操作手册中查询。
- **订单**　[纸单](game/food/ticket.gd) 与对应食客联动高亮。等待时可点任一处接单，空座只留夹子。右侧主键依次为「开张」「接单」「收摊」。
- **星图**　五颗行星持续公转。单击可达行星或星名后，弧形点线显示航程。抵达后胡椒号绕行，右下出现独立的「降落」指令。

[配套预览](.impeccable/design.json) 用 HTML 和 CSS 示意组件。八级色阶与键盘焦点样式仅供预览，游戏实际绘制以 Godot 源码为准。

## Do's and Don'ts

### Do:

- **Do** 让鼠标离开后，名称、数量和状态仍能独立读懂。
- **Do** 在五座满员时核对餐位号、纸单号与对应高亮。

### Don't:

- **Don't** 在井口、敌人或菜单旁常驻操作说明和快捷键。
- **Don't** 把飞抵行星和降落合并为一次操作。
