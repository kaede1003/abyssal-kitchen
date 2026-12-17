# 胡椒号桌面端 · 第二版候选

试玩中的玩家需要看到位置、物资和紧迫状态，迅速在场景中行动。模式为 Experience。产品希望我先做一版看效果，已明确只在鼠标悬停时显示操作提示。

## Direction contract

**THESIS** 让玩家看着星球、井口和食客做决定。提示只在悬停时出现。紧急事件使用短时状态和声音。

**OWN-WORLD** 飞船外壳上的珊瑚红、奶白搪瓷和铜接点，井下的独立量表、夜间的铜夹纸单、航行的光学准线，各自贴合场景。

**STORY** 在星球上读到航耗，点选后出现飞行轨迹。抵达时，准线变成环绕轨迹，右下出现降落指令。

**FIRST VIEWPORT** 星图铺满视野。五个公转天体以细线连到名称，左上为星系，右上为燃料。角落操作只保留小型仪器，中央留给恒星和船。

**FORM** seed: none (pinned) “只在鼠标悬停时显示”。采用 Godot 实时界面和可操作状态直接验证。参考星系轨道、舰桥仪表与港口菜单的功能层级，所有造型和素材独立绘制。

**FINISH** "unreviewed and undocumented is unfinished; this build ends with the finish review, the verdict, DESIGN.md, and every shipping raster carrying its provenance"
