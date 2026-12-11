import argparse
import json
import math
import re
from pathlib import Path


def decode(path):
    raw = path.read_text(encoding="utf-8-sig")
    replacements = {"inf": "Infinity", "-inf": "-Infinity", "nan": "NaN", "-nan": "NaN"}
    normalized = re.sub(
        r"(?P<prefix>[:,\[]\s*)(?P<number>-?(?:inf|nan))(?=\s*[,}\]])",
        lambda match: match["prefix"] + replacements[match["number"]],
        raw,
    )
    return json.loads(normalized)


def lua(value):
    if value is None:
        return "nil"
    if isinstance(value, bool):
        return str(value).lower()
    if isinstance(value, (float, int)):
        if math.isnan(value):
            return "(0/0)"
        if math.isinf(value):
            return "-math.huge" if value < 0 else "math.huge"
        return repr(value)
    if isinstance(value, str):
        return json.dumps(value)
    if isinstance(value, list):
        return "{" + ",".join(map(lua, value)) + "}"
    if isinstance(value, dict):
        return "{" + ",".join(f"[{lua(key)}]={lua(item)}" for key, item in value.items()) + "}"
    raise TypeError(type(value))


def body_by_id(snapshot, body_id):
    return next((body for body in snapshot["bodies"] if body["id"] == body_id), None)


def box_extents(frame):
    statics = [body["aabb"] for body in frame["before"]["bodies"][:4]]
    left, right, floor, top = statics
    return (left[2], right[0], floor[3], top[1]), (left[0], right[2], floor[1], top[3])


def inside(body, bounds):
    left, right, bottom, top = bounds
    return left <= body["x"] <= right and bottom <= body["y"] <= top


def wholly_outside(body, bounds):
    left, right, bottom, top = bounds
    x1, y1, x2, y2 = body["aabb"]
    return x2 < left or x1 > right or y2 < bottom or y1 > top


def active_bodies(frame):
    return [b for b in frame["after"]["bodies"] if b["bodyType"] == 2 and not b.get("_to_remove_")]


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("input", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    data = decode(args.input)
    frames = data["frames"]
    print("frame_range", frames[0]["frame"], frames[-1]["frame"], "frame_count", len(frames),
          "first_outer_signal", data.get("firstOuterFrame"))
    print("native_dt_range", min(f["rawDt"] for f in frames), max(f["rawDt"] for f in frames),
          "solver_dt_range", min(f["solverDt"] for f in frames if f["solverCalls"]), max(f["solverDt"] for f in frames))
    inner, outer = box_extents(frames[0])
    if "geometry" not in data:
        data["geometry"] = dict(clampMin=[5.3851690292358, -9.6551141738892],
                                clampMax=[12.407925605774, -1.2461462020874])
    last_interior = {}
    reported = set()
    replay_positions = set()
    for index, frame in enumerate(frames):
        for body in active_bodies(frame):
            body_id = body["id"]
            if inside(body, inner):
                last_interior[body_id] = index
            if body_id in reported or not wholly_outside(body, outer):
                continue
            reported.add(body_id)
            cross = last_interior.get(body_id)
            print("confirmed_escape", body_id, "last_inside_center", None if cross is None else frames[cross]["frame"],
                  "first_complete_outer", frame["frame"], "radius", body["radius"])
            first = max((cross if cross is not None else index - 20) - 3, 0)
            for row_index in range(first, min(index + 4, len(frames))):
                row = frames[row_index]
                before, after = (body_by_id(row[key], body_id) for key in ("before", "after"))
                if not before or not after:
                    continue
                replay_positions.add(row_index)
                related = []
                for contact in row["after"]["arbiters"]:
                    if body_id in (contact["bodyA"], contact["bodyB"]):
                        related.append((contact["key"], contact["normal"][:2], [c["normalImpulse"] for c in contact["contacts"]]))
                print(row["frame"], "dt", row["solverDt"], "pos", (before["x"], before["y"]), "->",
                      (after["x"], after["y"]), "vel", (after["velX"], after["velY"]), "arbiters", related)
    if not replay_positions:
        replay_positions.update(range(max(0, len(frames) - 8), len(frames)))
    fixture = dict(world=data["world"], geometry=data["geometry"], frames=[frames[i] for i in sorted(replay_positions)])
    args.output.write_text("return " + lua(fixture) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
