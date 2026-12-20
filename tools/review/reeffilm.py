"""Cut the real M12 recordings into a silent, labelled review reel."""
import argparse
from pathlib import Path
import subprocess
import tempfile

from tidefilm import FF, shot


SHOTS = (
    ("reef0.mp4", "112 m", "盐藻牧场", "围网拦住盐螺，收获软藻", "地层考察    ·    1.15×"),
    ("fire.mp4", "125 m", "熔瓷窑港", "引流调温，横钻成镜，趁热淬火", "地层考察    ·    1.8×"),
    ("ui4pics/craft.png", "工坊", "装配潮铳", "藻芯与瓷环可以单独使用，也可以组合", "配装测试    ·    截图"),
    ("cuts/1.mp4", "三级枪", "镜藻网", "软藻与釉镜把侧翼敌人拉向命中点", "实验室    ·    0.6×"),
    ("cuts/2.mp4", "三级枪", "潮汐环", "软藻与鸣腔拖慢附近敌人的反攻", "实验室    ·    0.6×"),
    ("cuts/3.mp4", "三级枪", "棱刺叉", "刺种与釉镜向两侧分叉", "实验室    ·    0.6×"),
    ("cuts/4.mp4", "三级枪", "连爆刺", "刺种与鸣腔先刺穿，再跳向邻敌", "实验室    ·    0.6×"),
    ("pics/s4.jpg", "96 m", "晶翼巢", "东井可选遭遇，惊巢后击退两群晶翼蝠", "第 29 日    ·    截图"),
    ("ui4pics/imprint.png", "工坊", "复刻部件", "用晶翅和一枚甲核复刻错过的部件", "配装测试    ·    截图"),
    ("reef2.mp4", "139 m", "千门沉城", "只带刺种入城，寻回配重，救出潮灵", "私房菜    ·    1.8×"),
    ("rescue.mp4", "153 m", "负城巨螯", "借潮灵抵挡攻击，躲开投石，破核取材", "私房菜    ·    1.0×"),
    ("duel.mp4", "153 m", "王印路线", "敲响城钟，借助弩炮破甲，放生巨螯", "主动委托    ·    1.0×"),
)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    args.output.parent.mkdir(exist_ok=True, parents=True)
    with tempfile.TemporaryDirectory() as tmp:
        work = Path(tmp)
        parts = [shot(work, args.source / name, *notes, still=not name.endswith(".mp4"))
                 for name, *notes in SHOTS]
        listing = work / "parts.txt"
        listing.write_text("".join("file '" + str(p) + "'\n" for p in parts))
        subprocess.run(FF + ["-f", "concat", "-safe", "0", "-i", str(listing), "-c", "copy",
                             "-movflags", "+faststart", str(args.output)], check=True)


if __name__ == "__main__":
    main()
