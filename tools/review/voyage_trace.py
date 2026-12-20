"""Join complete story_trace directories, keeping every actual save and input.

Only the numeric prefix on the *filename* changes. Check time, delivery,
planet identity and day continuity across independently resumed runs.
"""
import argparse
import json
from pathlib import Path
import shutil


def join(inputs, output, prefix=False):
    if output.exists():
        raise ValueError(f"Use a new output directory: {output}")
    queue = []
    counts = {}
    journey = []
    seed = None
    last = None
    for folder in inputs:
        files = sorted(folder.glob("*.json"))
        if not files:
            raise ValueError(f"No recordings: {folder}")
        for index, file in enumerate(files):
            if not file.name.startswith(f"{index:04d}-"):
                raise ValueError(f"Missing step before {file}")
            part = json.loads(file.read_bytes())
            s = part["state"]
            phase = part["phase"]
            if phase != s["phase"] or file.stem[5:] != phase:
                raise ValueError(f"Scene identity: {file}")
            if not queue:
                if phase != "intro" or s["mode"] != "story" or s["day"] != 1:
                    raise ValueError("Start at the crash landing")
                seed = s["world"]["continent"]["relief"]
            if s["mode"] == "story":
                if s["seed_id"] != 42 or s["world"]["continent"]["relief"] != seed:
                    raise ValueError(f"Different story terrain: {file}")
            if last:
                prev = last["state"]
                diff = int(last["phase"] == "dinner")
                if s["total_days"] != prev["total_days"] + diff:
                    raise ValueError(f"Day discontinuity: {file}")
                if last["phase"] == "dive" and s["debrief"].get("haul") != last["extra"]["haul"]:
                    raise ValueError(f"Missing dive receipt: {file}")
                for key in ("dives", "nights", "kills", "mined", "upgrades", "served"):
                    if s["stats"].get(key, 0) < prev["stats"].get(key, 0):
                        raise ValueError(f"Progress lost ({key}): {file}")
                if index == 0 and last["phase"] != "dinner":
                    raise ValueError(f"Resume at the next morning: {file}")
            if phase in ("intro", "ending", "credits", "space", "landing"):
                journey.append(phase)
            counts[phase] = counts.get(phase, 0) + 1
            queue.append(file)
            last = part
    if not prefix:
        if journey != ["intro", "ending", "credits", "space", "landing"]:
            raise ValueError(f"Missing story scenes: {journey}")
        if (counts["dive"] != counts["dinner"] or last["phase"] != "base"
                or s["mode"] != "endless" or s["day"] != 2 or not s["story_complete"]):
            raise ValueError("Complete the first night on the next planet")
    output.mkdir(parents=True)
    for i, file in enumerate(queue):
        shutil.copyfile(file, output / f"{i:04d}{file.name[4:]}")
    print(f"{len(queue)} scenes · relief {seed} · {counts}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path)
    parser.add_argument("inputs", type=Path, nargs="+")
    parser.add_argument("--prefix", action="store_true", help="Check an in-progress recording")
    args = parser.parse_args()
    join(args.inputs, args.output, args.prefix)
