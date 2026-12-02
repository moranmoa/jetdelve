"""Summarize tester survey answers saved in reviews/*.json into reviews/SUMMARY.md.

Run from the project root:  python tools/review_summary.py
"""
import glob
import json
import os
from collections import Counter, defaultdict

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
REVIEWS = os.path.join(ROOT, "reviews")

STAGES = {"verdant": "Verdant Rim", "glowshroom": "Glowshroom Hollows", "cinder": "Cinder Depths"}
WEAPONS = {
    "blaster": "Rivet Blaster", "boomer_pick": "Boomer Pick", "orbit_drills": "Orbit Drills",
    "tumble_bombs": "Tumble Bombs", "storm_rod": "Storm Rod", "prism_laser": "Prism Laser",
    "ember_trail": "Ember Trail", "pulse_core": "Pulse Core",
}
MECHANICS = ["jetpack", "movement", "digging", "building", "controls", "readability", "darkness",
             "levelups", "chests", "visuals", "music", "sfx"]
DIFF_SCORE = {"way_easy": 1, "easy": 2, "right": 3, "hard": 4, "way_hard": 5}


def avg(values):
    values = [v for v in values if isinstance(v, (int, float)) and not isinstance(v, bool)]
    return (sum(values) / len(values), len(values)) if values else (None, 0)


def fmt(a):
    mean, n = a
    return "–" if mean is None else f"{mean:.2f} ({n})"


def stars(a):
    mean, _ = a
    return "" if mean is None else "★" * round(mean) + "☆" * (5 - round(mean))


def main():
    files = sorted(glob.glob(os.path.join(REVIEWS, "*.json")))
    data = []
    for f in files:
        try:
            with open(f, encoding="utf-8") as fh:
                data.append(json.load(fh))
        except (OSError, json.JSONDecodeError):
            print("skipped unreadable", f)
    out = ["# Jetdelve tester feedback", "", f"**{len(data)} responses**", ""]
    if not data:
        out.append("No reviews yet.")
        write(out)
        return

    g = lambda d, *path: _get(d, path)
    first = min(g(d, "_meta", "received_at") or "" for d in data)
    last = max(g(d, "_meta", "received_at") or "" for d in data)
    out += [f"From {first[:10]} to {last[:10]}", ""]

    # overall
    nps = [g(d, "overall", "nps") for d in data if isinstance(g(d, "overall", "nps"), int)]
    nps_score = None
    if nps:
        promoters = sum(1 for v in nps if v >= 9)
        detractors = sum(1 for v in nps if v <= 6)
        nps_score = round((promoters - detractors) / len(nps) * 100)
    out += ["## Overall", "", "| | average (answers) |", "|---|---|",
            f"| Overall rating | {fmt(avg([g(d, 'overall', 'rating') for d in data]))} |",
            f"| Fun | {fmt(avg([g(d, 'overall', 'fun') for d in data]))} |",
            f"| Recommend (0–10) | {fmt(avg(nps))} |",
            f"| NPS | {nps_score if nps_score is not None else '–'} |", ""]
    again = Counter(g(d, "overall", "play_again") for d in data if g(d, "overall", "play_again"))
    if again:
        out += ["Play another run: " + ", ".join(f"{k} {v}" for k, v in again.most_common()), ""]
    perf = Counter(g(d, "performance") for d in data if g(d, "performance"))
    if perf:
        out += ["Performance: " + ", ".join(f"{k} {v}" for k, v in perf.most_common()), ""]

    # stages
    out += ["## Stages", "", "| Stage | played | cleared | difficulty 1–5 (3 = right) | fun | looks | boss | too short / good / too long |",
            "|---|---|---|---|---|---|---|---|"]
    for sid, name in STAGES.items():
        st = [g(d, "stages", sid) or {} for d in data]
        played = sum(1 for s in st if s.get("reached") in ("played", "cleared"))
        cleared = sum(1 for s in st if s.get("reached") == "cleared")
        diff = avg([DIFF_SCORE.get(s.get("difficulty")) for s in st])
        length = Counter(s.get("length") for s in st if s.get("length"))
        out.append(f"| {name} | {played} | {cleared} | {fmt(diff)} | {fmt(avg([s.get('fun') for s in st]))} | "
                   f"{fmt(avg([s.get('looks') for s in st]))} | {fmt(avg([s.get('boss') for s in st]))} | "
                   f"{length.get('short', 0)} / {length.get('right', 0)} / {length.get('long', 0)} |")
    out.append("")

    # weapons
    fav = Counter(g(d, "weapon", "favorite") for d in data if g(d, "weapon", "favorite"))
    weak = Counter(g(d, "weapon", "weakest") for d in data if g(d, "weapon", "weakest"))
    out += ["## Weapons", "", "| Weapon | rating | | tried | favorite | weakest |", "|---|---|---|---|---|---|"]
    rows = []
    for wid, name in WEAPONS.items():
        vals = [g(d, "weapons", wid) for d in data]
        a = avg(vals)
        tried = sum(1 for v in vals if isinstance(v, int))
        rows.append((a[0] or 0, f"| {name} | {fmt(a)} | {stars(a)} | {tried} | {fav.get(wid, 0)} | {weak.get(wid, 0)} |"))
    out += [r for _, r in sorted(rows, reverse=True)] + [""]

    # mechanics
    out += ["## Gameplay feel", "", "| Aspect | rating | |", "|---|---|---|"]
    rows = []
    for m in MECHANICS:
        a = avg([g(d, "mechanics", m) for d in data])
        rows.append((a[0] or 0, f"| {m} | {fmt(a)} | {stars(a)} |"))
    out += [r for _, r in sorted(rows, reverse=True)]
    out += ["", f"Skill tree: {fmt(avg([g(d, 'progression', 'skill_tree') for d in data]))} · "
                f"Starting loadout: {fmt(avg([g(d, 'progression', 'loadout') for d in data]))}"]
    for key, label in (("gold_pace", "Gold pace"), ("understood", "Understood the game")):
        c = Counter(g(d, "progression", key) for d in data if g(d, "progression", key))
        if c:
            out.append(f"{label}: " + ", ".join(f"{k} {v}" for k, v in c.most_common()))
    out.append("")

    # comments
    comments = defaultdict(list)
    for d in data:
        who = g(d, "player", "nickname") or g(d, "_meta", "id") or "?"
        for key, label in (("best", "Best moments"), ("frustrating", "Most frustrating"),
                           ("add_or_change", "Add or change"), ("bugs", "Bugs")):
            v = g(d, "open", key)
            if v:
                comments[label].append((who, v))
        for sid, name in STAGES.items():
            v = g(d, "stages", sid, "comment")
            if v:
                comments[f"Stage: {name}"].append((who, v))
        for key, label in (("weapon", "Weapon notes"), ("progression", "Progression notes")):
            v = g(d, key, "comment")
            if v:
                comments[label].append((who, v))
    out.append("## Comments")
    for label in ["Bugs", "Most frustrating", "Add or change", "Best moments"] + \
                 [f"Stage: {n}" for n in STAGES.values()] + ["Weapon notes", "Progression notes"]:
        if comments.get(label):
            out += ["", f"### {label}"]
            out += [f"- **{who}**: {text.strip().replace(chr(10), ' ')}" for who, text in comments[label]]
    contacts = [(g(d, "player", "nickname") or "?", d.get("contact")) for d in data if d.get("contact")]
    if contacts:
        out += ["", "## Testers open to follow-up", ""] + [f"- {n}: {c}" for n, c in contacts]
    write(out)


def _get(d, path):
    for k in path:
        if not isinstance(d, dict):
            return None
        d = d.get(k)
    return d


def write(lines):
    os.makedirs(REVIEWS, exist_ok=True)
    path = os.path.join(REVIEWS, "SUMMARY.md")
    with open(path, "w", encoding="utf-8") as fh:
        fh.write("\n".join(lines) + "\n")
    print("wrote", path)


if __name__ == "__main__":
    main()
