#!/usr/bin/env python3
"""Level design aid: searches for Lockstep puzzles with simulated annealing.

This is a dev-only *proposal* tool. It mirrors the rules in scripts/core/rules.gd
so it can evaluate thousands of candidates quickly; the GDScript solver stays the
single authority (tests/verify_levels.gd re-checks every shipped level).
See docs/decisions/0004-level-design-pipeline.md.

Usage:
  python3 tools/gen/levelgen.py --world 2 --count 6 --out tmp/gen/w2.txt
  python3 tools/gen/levelgen.py --metrics data/levels/world1.txt
"""
import argparse
import math
import multiprocessing
import random
import sys
from collections import deque

VOID, FLOOR, WALL, PIT, SWAP, PLATE, DOOR = range(7)
LEGEND = {
    "#": (WALL, 0), ".": (FLOOR, 0), " ": (VOID, 0),
    "A": (FLOOR, 0), "B": (FLOOR, 0), "a": (FLOOR, 0), "b": (FLOOR, 0),
    "x": (PIT, 0), "s": (SWAP, 0),
    "p": (PLATE, 1), "q": (PLATE, 2), "P": (DOOR, 1), "Q": (DOOR, 2),
}
UP, RIGHT, DOWN, LEFT = range(4)
DV = [(0, -1), (1, 0), (0, 1), (-1, 0)]
LETTERS = "URDL"
PASSABLE = (FLOOR, PIT, SWAP, PLATE)


class Level:
    def __init__(self, rows, mirror=False, ident="?", title=""):
        self.ident, self.title, self.mirror = ident, title, mirror
        self.h = len(rows)
        self.w = max(len(r) for r in rows)
        self.tiles, self.groups = [], []
        self.sa = self.sb = self.ga = self.gb = -1
        for y, row in enumerate(rows):
            for x in range(self.w):
                ch = row[x] if x < len(row) else " "
                t, g = LEGEND[ch]
                self.tiles.append(t)
                self.groups.append(g)
                i = y * self.w + x
                if ch == "A": self.sa = i
                elif ch == "B": self.sb = i
                elif ch == "a": self.ga = i
                elif ch == "b": self.gb = i
        self.finish()

    def finish(self):
        n = self.w * self.h
        self.n = n
        self.plates = [i for i in range(n) if self.tiles[i] == PLATE]
        self.nb = []
        for i in range(n):
            x, y = i % self.w, i // self.w
            row = []
            for dx, dy in DV:
                nx, ny = x + dx, y + dy
                row.append(ny * self.w + nx if 0 <= nx < self.w and 0 <= ny < self.h else -1)
            self.nb.append(row)

    def copy(self):
        c = Level.__new__(Level)
        c.__dict__.update(self.__dict__)
        c.tiles = list(self.tiles)
        c.groups = list(self.groups)
        return c

    def rows(self):
        out = []
        for y in range(self.h):
            line = ""
            for x in range(self.w):
                i = y * self.w + x
                t, g = self.tiles[i], self.groups[i]
                if i == self.sa: ch = "A"
                elif i == self.sb: ch = "B"
                elif i == self.ga: ch = "a"
                elif i == self.gb: ch = "b"
                elif t == WALL: ch = "#"
                elif t == FLOOR: ch = "."
                elif t == VOID: ch = " "
                elif t == PIT: ch = "x"
                elif t == SWAP: ch = "s"
                elif t == PLATE: ch = "p" if g == 1 else "q"
                elif t == DOOR: ch = "P" if g == 1 else "Q"
                line += ch
            out.append(line.rstrip())
        return out


# ---------------------------------------------------------------- rules (mirror of rules.gd)

def pressed(l, a, b):
    m = 0
    for p in l.plates:
        if p == a or p == b:
            m |= 1 << l.groups[p]
    return m


def enterable(l, c, a, b, mask):
    if c < 0:
        return False
    t = l.tiles[c]
    if t in PASSABLE:
        return True
    if t == DOOR:
        return c == a or c == b or (mask >> l.groups[c]) & 1 == 1
    return False


def step(l, a, b, d):
    """Returns (a, b) after the move, or None if the move is invalid."""
    db = d
    if l.mirror and (d == LEFT or d == RIGHT):
        db = RIGHT if d == LEFT else LEFT
    ta, tb = l.nb[a][d], l.nb[b][db]
    mask = pressed(l, a, b) if l.plates else 0
    oka, okb = enterable(l, ta, a, b, mask), enterable(l, tb, a, b, mask)
    if oka and okb and (ta == tb or (ta == b and tb == a)):
        oka = okb = False
    else:
        if oka and ta == b and not okb:
            oka = False
        if okb and tb == a and not oka:
            okb = False
    fa = ta if oka else a
    fb = tb if okb else b
    fella = oka and l.tiles[fa] == PIT
    fellb = okb and l.tiles[fb] == PIT
    if fella: fa = l.sa
    if fellb: fb = l.sb
    if fa == fb:
        return None
    swa = oka and not fella and l.tiles[fa] == SWAP
    swb = okb and not fellb and l.tiles[fb] == SWAP
    if swa or swb:
        fa, fb = fb, fa
    return fa, fb


def solve(l, limit=200000):
    """BFS. Returns optimal move count or -1."""
    n = l.n
    start = l.sa * n + l.sb
    goal = l.ga * n + l.gb
    if start == goal:
        return 0
    dist = {start: 0}
    q = deque([start])
    while q:
        s = q.popleft()
        a, b = divmod(s, n)
        ds = dist[s] + 1
        for d in range(4):
            r = step(l, a, b, d)
            if r is None:
                continue
            t = r[0] * n + r[1]
            if t not in dist:
                if t == goal:
                    return ds
                dist[t] = ds
                q.append(t)
                if len(dist) > limit:
                    return -1
    return -1


def manhattan(l, i, j):
    return abs(i % l.w - j % l.w) + abs(i // l.w - j // l.w)


def metrics(l):
    """Full exploration. Returns dict or None if unsolvable."""
    n = l.n
    start = l.sa * n + l.sb
    goal = l.ga * n + l.gb
    succ = {}
    order = [start]
    seen = {start}
    k = 0
    while k < len(order):
        s = order[k]
        k += 1
        a, b = divmod(s, n)
        row = []
        for d in range(4):
            r = step(l, a, b, d)
            t = s if r is None else r[0] * n + r[1]
            row.append(t)
            if t not in seen:
                seen.add(t)
                order.append(t)
        succ[s] = row
    if goal not in seen:
        return None
    preds = {s: [] for s in order}
    for s in order:
        for t in succ[s]:
            if t != s:
                preds[t].append(s)
    dist = {goal: 0}
    q = deque([goal])
    while q:
        t = q.popleft()
        for s in preds[t]:
            if s not in dist:
                dist[s] = dist[t] + 1
                q.append(s)
    par = dist[start]
    dead = sum(1 for s in order if s not in dist)
    branch_total = 0
    branch_states = 0
    for s in order:
        if s == goal:
            continue
        distinct = {t for t in succ[s] if t != s}
        branch_total += len(distinct)
        branch_states += 1

    def h(s):
        a, b = divmod(s, n)
        return manhattan(l, a, l.ga) + manhattan(l, b, l.gb)

    # traps: min over optimal paths of moves that a greedy player would not pick.
    # solutions: number of distinct optimal move sequences.
    by_dist = sorted((s for s in dist), key=lambda s: dist[s])
    trap = {goal: 0}
    sols = {goal: 1}
    for s in by_dist:
        if s == goal:
            continue
        moves = succ[s]
        best_h = min(h(t) for t in moves if t != s) if any(t != s for t in moves) else 0
        greedy = {d for d in range(4) if moves[d] != s and h(moves[d]) == best_h}
        tbest = None
        count = 0
        for d in range(4):
            t = moves[d]
            if t != s and dist.get(t, -1) == dist[s] - 1:
                c = trap[t] + (0 if d in greedy else 1)
                tbest = c if tbest is None else min(tbest, c)
                count += sols[t]
        trap[s] = tbest
        sols[s] = count
    visited = set()
    for st in order:
        a, b = divmod(st, n)
        visited.add(a)
        visited.add(b)
    unreachable = sum(1 for i in range(n) if l.tiles[i] in PASSABLE + (DOOR,) and i not in visited)
    return {
        "unreachable": unreachable,
        "par": par,
        "states": len(order),
        "dead": dead,
        "dead_ratio": dead / len(order),
        "branching": branch_total / max(1, branch_states),
        "traps": trap[start],
        "solutions": sols[start],
    }


def difficulty(m):
    """Heuristic difficulty score (same formula as scripts/core/level_metrics.gd).
    traps = moves a greedy player would not pick; they dominate."""
    return round(2.5 * m["traps"] + 0.25 * m["par"] + 0.3 * math.log2(m["states"])
                 + 1.0 * m["dead_ratio"] - 0.5 * math.log10(m["solutions"]), 2)


# ---------------------------------------------------------------- necessity

def neutralised(l, mech):
    out = []
    if mech == "doors":
        c = l.copy()
        for i, t in enumerate(c.tiles):
            if t == DOOR:
                c.tiles[i] = WALL
        c.finish()
        out.append(c)
    elif mech == "mirror":
        c = l.copy()
        c.mirror = False
        out.append(c)
    elif mech == "swap":
        c = l.copy()
        c.tiles = [FLOOR if t == SWAP else t for t in c.tiles]
        c.finish()
        out.append(c)
    elif mech == "pits":
        for repl in (FLOOR, WALL):
            c = l.copy()
            c.tiles = [repl if t == PIT else t for t in c.tiles]
            c.finish()
            out.append(c)
    return out


def needs(l, mech):
    return all(solve(v) < 0 for v in neutralised(l, mech))


# ---------------------------------------------------------------- search

WORLD_SPECS = {
    1: dict(mechs=[], w=(6, 9), h=(4, 6), walls=(0.05, 0.3)),
    2: dict(mechs=["doors"], w=(6, 9), h=(4, 6), walls=(0.05, 0.3), plates=(1, 2), doors=(1, 3)),
    3: dict(mechs=["mirror"], w=(6, 9), h=(4, 6), walls=(0.05, 0.3), mirror=True),
    4: dict(mechs=["swap"], w=(6, 9), h=(4, 6), walls=(0.05, 0.3), swaps=(1, 2)),
    5: dict(mechs=["pits"], w=(6, 9), h=(4, 6), walls=(0.05, 0.3), pits=(1, 3)),
}


def interior(l):
    return [i for i in range(l.n) if 0 < i % l.w < l.w - 1 and 0 < i // l.w < l.h - 1]


def divider_x(l):
    return l.w // 2


def side_ok(l, spec, which, i):
    """In a rooms layout, A starts left and B right; goals too unless free_goals."""
    if not spec.get("rooms"):
        return True
    x = i % l.w
    if x == divider_x(l):
        return False
    if which in ("ga", "gb") and spec.get("free_goals"):
        return True
    return (x < divider_x(l)) == (which in ("sa", "ga"))


def random_level(spec, rng, w=None, h=None):
    w = w or rng.randint(*spec["w"])
    h = h or rng.randint(*spec["h"])
    if spec.get("rooms"):
        w = w * 2 + 1
    rows = []
    for y in range(h + 2):
        if y in (0, h + 1):
            rows.append("#" * (w + 2))
        else:
            rows.append("#" + "." * w + "#")
    l = Level(rows, mirror=spec.get("mirror", False))
    cells = interior(l)
    if spec.get("rooms"):
        for i in cells:
            if i % l.w == divider_x(l):
                l.tiles[i] = WALL
        cells = [i for i in cells if i % l.w != divider_x(l)]
    rng.shuffle(cells)
    for which in ("sa", "sb", "ga", "gb"):
        for i in cells:
            if side_ok(l, spec, which, i) and i not in (l.sa, l.sb, l.ga, l.gb):
                setattr(l, which, i)
                break
    free = [i for i in cells if i not in (l.sa, l.sb, l.ga, l.gb)]
    nwall = int(len(cells) * rng.uniform(*spec["walls"]))
    for i in free[:nwall]:
        l.tiles[i] = WALL
    rest = free[nwall:]
    k = 0
    def place(tile, group, count):
        nonlocal k
        for _ in range(count):
            if k < len(rest):
                l.tiles[rest[k]] = tile
                l.groups[rest[k]] = group
                k += 1
    if "plates" in spec:
        place(PLATE, 1, rng.randint(*spec["plates"]))
        place(DOOR, 1, rng.randint(*spec["doors"]))
        if spec.get("groups", 1) > 1:
            place(PLATE, 2, 1)
            place(DOOR, 2, rng.randint(*spec["doors"]))
    if "swaps" in spec:
        place(SWAP, 0, rng.randint(*spec["swaps"]))
    if "pits" in spec:
        place(PIT, 0, rng.randint(*spec["pits"]))
    l.finish()
    return l


def mutate(l, spec, rng):
    c = l.copy()
    cells = interior(c)
    if spec.get("rooms"):
        cells = [i for i in cells if i % c.w != divider_x(c)]
    r = rng.random()
    if r < 0.5:
        # toggle a wall
        i = rng.choice(cells)
        if i in (c.sa, c.sb, c.ga, c.gb):
            return c
        if c.tiles[i] == WALL:
            c.tiles[i] = FLOOR
        elif c.tiles[i] == FLOOR:
            c.tiles[i] = WALL
    elif r < 0.75:
        # move a start or goal
        which = rng.choice(["sa", "sb", "ga", "gb"])
        i = rng.choice(cells)
        if c.tiles[i] == FLOOR and i not in (c.sa, c.sb, c.ga, c.gb) and side_ok(c, spec, which, i):
            setattr(c, which, i)
    else:
        # move a special tile
        specials = [i for i in cells if c.tiles[i] in (PIT, SWAP, PLATE, DOOR)]
        if specials:
            i = rng.choice(specials)
            j = rng.choice(cells)
            if c.tiles[j] in (FLOOR, WALL) and j not in (c.sa, c.sb, c.ga, c.gb):
                c.tiles[i], c.tiles[j] = c.tiles[j], c.tiles[i]
                c.groups[i], c.groups[j] = c.groups[j], c.groups[i]
    c.finish()
    return c


def evaluate(l, spec, target):
    if solve(l) < 0:
        return -1e9, None
    for mech in spec["mechs"] + spec.get("extra", []):
        if not needs(l, mech):
            return -1e8, None
    m = metrics(l)
    if m is None:
        return -1e9, None
    return fitness(l, m, target), m


MIN_PAR = [0]


def fitness(l, m, target):
    d = difficulty(m)
    lo, hi = target
    pen = max(0, MIN_PAR[0] - m["par"]) * 2.0
    if d < lo:
        pen += (lo - d) * 3
    if d > hi:
        pen += (d - hi) * 3
    cells = interior(l)
    walls = sum(1 for i in cells if l.tiles[i] == WALL)
    specials = sum(1 for i in cells if l.tiles[i] in (PIT, SWAP, PLATE, DOOR))
    pen += 0.4 * m["unreachable"]
    return (-pen - 0.04 * walls - 0.05 * specials - 0.01 * len(cells)
            - 0.3 * math.log10(m["solutions"]) + 0.1 * m["traps"] - max(0, m["par"] - 30) * 0.5)


def prune(l, spec, m0, target):
    """Remove interior walls and specials while the level stays valid and in the band."""
    f0 = fitness(l, m0, target)
    changed = True
    while changed:
        changed = False
        for i in interior(l):
            if l.tiles[i] == FLOOR or i in (l.sa, l.sb, l.ga, l.gb):
                continue
            if spec.get("rooms") and i % l.w == divider_x(l):
                continue
            if l.tiles[i] in (PLATE,) and sum(1 for t in l.tiles if t == PLATE) <= 1:
                continue
            c = l.copy()
            c.tiles[i] = FLOOR
            c.groups[i] = 0
            c.finish()
            if solve(c) < 0 or any(not needs(c, mech) for mech in spec["mechs"] + spec.get("extra", [])):
                continue
            m = metrics(c)
            if m and fitness(c, m, target) >= f0 - 0.02:
                l, m0, f0 = c, m, fitness(c, m, target)
                changed = True
    return l, m0


def anneal(args):
    world, seed, target, iters, size, overrides = args
    MIN_PAR[0] = overrides.pop("minpar", 0) if "minpar" in overrides else 0
    spec = dict(WORLD_SPECS[world])
    spec.update(overrides)
    rng = random.Random(seed)
    w, h = size if size else (None, None)
    cur = random_level(spec, rng, w, h)
    cur_s, cur_m = evaluate(cur, spec, target)
    best, best_s, best_m = cur, cur_s, cur_m
    for it in range(iters):
        temp = max(0.02, 1.0 - it / iters)
        cand = mutate(cur, spec, rng)
        s, m = evaluate(cand, spec, target)
        if s >= cur_s or rng.random() < math.exp((s - cur_s) / temp) if s > -1e7 else False:
            cur, cur_s, cur_m = cand, s, m
            if s > best_s:
                best, best_s, best_m = cand, s, m
        if cur_s < -1e7 and it % 50 == 0:
            cur = random_level(spec, rng, w, h)
            cur_s, cur_m = evaluate(cur, spec, target)
    if best_m is None:
        return None
    best, best_m = prune(best, spec, best_m, target)
    return best_s, best.rows(), best_m, seed


def format_level(rows, m, ident="?", title="", mirror=False):
    lines = [f"; score {difficulty(m)}  par {m['par']}  states {m['states']}  dead {m['dead_ratio']:.2f}"
             f"  branch {m['branching']:.2f}  traps {m['traps']}  solutions {m['solutions']}"]
    lines.append(f"level {ident} {title}".rstrip())
    if mirror:
        lines.append("mirror")
    lines.extend(rows)
    return "\n".join(lines)


def parse_file(path):
    levels = []
    cur = None
    for raw in open(path).read().split("\n"):
        line = raw.rstrip()
        s = line.strip()
        if s.startswith("level "):
            parts = s.split(" ", 2)
            cur = {"id": parts[1], "title": parts[2] if len(parts) > 2 else "", "mirror": False, "rows": []}
            levels.append(cur)
        elif cur is None or not s or s.startswith(";"):
            if cur and cur["rows"]:
                cur = None
        elif s == "mirror":
            cur["mirror"] = True
        elif s.startswith("par "):
            pass
        else:
            cur["rows"].append(line)
    return [Level(c["rows"], c["mirror"], c["id"], c["title"]) for c in levels]


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--world", type=int)
    ap.add_argument("--count", type=int, default=8)
    ap.add_argument("--seeds", type=int, default=30)
    ap.add_argument("--iters", type=int, default=3000)
    ap.add_argument("--target", type=str, default="6,12", help="difficulty range lo,hi")
    ap.add_argument("--size", type=str, default="", help="WxH interior size")
    ap.add_argument("--seed0", type=int, default=1)
    ap.add_argument("--out", type=str, default="")
    ap.add_argument("--metrics", type=str, default="", help="print metrics for a level file")
    ap.add_argument("--spec", type=str, default="", help="python dict merged into the world spec")
    a = ap.parse_args()
    if a.metrics:
        for l in parse_file(a.metrics):
            m = metrics(l)
            if m is None:
                print(f"{l.ident:5} UNSOLVABLE")
                continue
            need = {mech: needs(l, mech) for mech in ("doors", "mirror", "swap", "pits")
                    if (mech == "mirror" and l.mirror) or (mech == "doors" and DOOR in l.tiles)
                    or (mech == "swap" and SWAP in l.tiles) or (mech == "pits" and PIT in l.tiles)}
            print(f"{l.ident:5} {l.title[:18]:18} score {difficulty(m):5.2f} par {m['par']:3} states {m['states']:5} "
                  f"dead {m['dead_ratio']:.2f} branch {m['branching']:.2f} traps {m['traps']:2} sols {m['solutions']:4} needs {need}")
        return
    lo, hi = (float(x) for x in a.target.split(","))
    size = tuple(int(x) for x in a.size.split("x")) if a.size else None
    overrides = eval(a.spec) if a.spec else {}
    jobs = [(a.world, a.seed0 + k, (lo, hi), a.iters, size, overrides) for k in range(a.seeds)]
    with multiprocessing.Pool() as pool:
        results = [r for r in pool.map(anneal, jobs) if r]
    results.sort(key=lambda r: -r[0])
    seen = set()
    out = []
    for s, rows, m, seed in results:
        key = "\n".join(rows)
        if key in seen:
            continue
        seen.add(key)
        mirror = overrides.get("mirror", WORLD_SPECS[a.world].get("mirror", False))
        out.append(f"; seed {seed}\n" + format_level(rows, m, f"g{seed}", "", mirror))
        if len(out) >= a.count:
            break
    text = "\n\n".join(out) + "\n"
    if a.out:
        with open(a.out, "w") as f:
            f.write(text)
    print(text)


if __name__ == "__main__":
    main()
