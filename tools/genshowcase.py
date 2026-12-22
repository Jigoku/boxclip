#!/usr/bin/env python3
# SPDX-License-Identifier: Zlib
# Copyright (C) 2015 - 2026 Ricky Thomson and the Boxclip development team
"""showcase.lua ("Crossroads Canyon") and its bonus room, showcase_bonus.lua.

Every entity type, rectangles and slopes together, and two routes through
most of it: a low one on the ground and a high one on background (one-way)
platforms, reached by springs. Things that fall (coins, pickups) and
things drawn standing (props, checkpoints, springs, enemies) are seated on
the surface under them, so nothing drops when the map loads.

    python3 tools/genshowcase.py [maps dir]   (default: src/maps)

The Map class (rect, land, seat, coins, walker, ...) is the reusable part:
start a new generated map from it.
"""
import math, os, re, sys

# the default output: src/maps, found from this script, wherever it's run
MAPSDIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "src", "maps")

STEP = 40
MAXSLOPE = math.tan(math.radians(50))
PW, PH = 60, 80          # the player
JUMPH = 780 ** 2 / 4000  # 152: how high a jump reaches

SIZES = {  # w, h of what gets seated
    "coin": (30, 30), "gem": (30, 30), "life": (40, 40), "magnet": (40, 40),
    "shield": (40, 40), "star": (73, 75), "crate": (50, 50), "spring": (60, 30),
    "checkpoint": (90, 100), "spawn": (60, 80), "goal": (70, 60), "door": (80, 120),
    "walker": (50, 50), "hopper": (66, 70), "blob": (139, 103), "goblin": (75, 71),
    "shadow": (60, 80), "spike": (80, 50), "spike_large": (160, 50),
    "spike_timer": (80, 50), "turret": (44, 32),
    "tree": (350, 350), "tree2": (590, 500), "tree3": (400, 320), "bush": (152, 92),
    "flower": (30, 75), "flower2": (60, 150), "fern": (124, 104), "grass": (40, 40),
    "rock": (80, 50), "mushrooms": (92, 72), "lantern": (100, 112), "column": (84, 244),
    "pillar": (40, 160), "arch3": (300, 250), "barrel": (66, 82), "crystals": (92, 92),
    "log_fence": (160, 100), "cattails": (76, 118), "roots": (150, 120),
}


def theme(name):
    """a theme's colours (src/data/themes.lua) as the lines a map has for them"""
    text = open(os.path.join(MAPSDIR, "..", "data", "themes.lua"), encoding="utf-8").read()
    body = re.search(r"^\t" + name + r" = \{(.*?)^\t\}", text, re.M | re.S).group(1)
    lines = ["world.nostars = true"] if "nostars = true" in body else []
    return lines + [f'world:setcolour("{key}", "{colour}")'
                    for key, colour in re.findall(r'(\w+) = "(#\w+)"', body)]


def platform(x, y, w, h, clip=False, movex=False, movey=False, speed=0, dist=0,
             swing=False, angle=0, tex=1, surf=2, fall=False, points=None):
    """a platforms:add line as the editor saves one: only what isn't the default"""
    t = [f"x={x}", f"y={y}", f"w={w}", f"h={h}"]
    t += [f"{n}=true" for n, v in (("clip", clip), ("movex", movex), ("movey", movey),
                                   ("swing", swing), ("fall", fall)) if v]
    if movex or movey or swing:
        t += [f"movespeed={speed}", f"movedist={dist}"]
    if swing:
        t.append(f"angleorigin={angle}")
    if tex != 1:
        t.append(f"texture={tex}")
    if surf != 2:
        t.append(f"surface={surf}")
    if points:
        t.append("points={" + ",".join(str(round(v)) for v in points) + "}")
    return "platforms:add({" + ",".join(t) + "})"


class Map:
    def __init__(self):
        self.out = []
        self.tops = []   # surfaces things can rest on: polylines [(x, y), ...]

    def emit(self, s):
        self.out.append(s)

    def b(self, v):
        return "true" if v else "false"

    # -- platforms -------------------------------------------------------
    def rect(self, x, y, w, h, tex=1, surf=2, clip=True, fall=False):
        """a platform; clip false is a one-way platform, drawn behind"""
        self.emit(platform(x, y, w, h, clip=clip, tex=tex, surf=surf, fall=fall))
        self.tops.append([(x, y), (x + w, y)])

    def back(self, x, y, w, h=30, tex=20, surf=0):
        self.rect(x, y, w, h, tex, surf, clip=False)

    def movingx(self, x, y, w, dist, speed=120, tex=1):
        self.emit(platform(x, y, w, 30, movex=True, speed=speed, dist=dist, tex=tex, surf=0))

    def movingy(self, x, y, w, dist, speed=100, tex=1):
        self.emit(platform(x, y, w, 30, movey=True, speed=speed, dist=dist, tex=tex, surf=0))

    def swing(self, px, py, angle=0, tex=1):
        """pivot at px, py: the platform swings below it, 200 px out"""
        self.emit(platform(px, py, 100, 20, swing=True, speed=1.5, dist=0, angle=angle, tex=tex, surf=0))

    def land(self, name, ctrl, bot, tex=1, surf=2):
        """a shaped platform whose top follows ctrl, down to bot"""
        top = profile(ctrl)
        worst = max(abs(by - ay) / (bx - ax) for (ax, ay), (bx, by) in zip(top, top[1:]))
        assert worst <= MAXSLOPE * 0.97, f"{name}: {math.degrees(math.atan(worst)):.0f} deg"
        x0, y0 = round(top[0][0]), round(min(y for _, y in top))
        pts = []
        for x, y in top:
            p = (round(x) - x0, round(y) - y0)
            if not pts or pts[-1] != p:
                pts.append(p)
        x1 = round(top[-1][0]) - x0
        pts += [(x1, bot - y0), (0, bot - y0)]
        w, h = max(p[0] for p in pts), max(p[1] for p in pts)
        self.emit(f"-- {name}: steepest {math.degrees(math.atan(worst)):.0f} degrees")
        self.emit(platform(x0, y0, w, h, clip=True, tex=tex, surf=surf, points=[v for p in pts for v in p]))
        self.tops.append([(round(x), round(y)) for x, y in top])
        return top

    # -- seating -----------------------------------------------------------
    def ground(self, x, above):
        """the highest surface at x at or below the height above"""
        best = None
        for line in self.tops:
            for (ax, ay), (bx, by) in zip(line, line[1:]):
                if ax <= x <= bx and bx > ax:
                    y = ay + (by - ay) * (x - ax) / (bx - ax)
                    if y >= above - 0.5 and (best is None or y < best):
                        best = y
        assert best is not None, f"nothing under x {x} below {above}"
        return best

    def seat(self, kind, x, above, sink=0):
        """the y that puts kind at x on the surface below above, on the
        highest of its bottom corners and middle"""
        w, h = SIZES[kind]
        xs = (x + 1, x + w / 2, x + w - 1)
        g = min(self.ground(px, above) for px in xs)
        return round(g - h + sink)

    def rest(self, kind, x, above):
        """x, y for something that falls (coins, pickups): physics rests
        it on the surface under its middle, but maps save whole pixels, so
        on a slope move it along a little to where it rests on one"""
        w, h = SIZES[kind]
        best = min(range(x, x + 9), key=lambda px: abs(
            (y := self.ground(px + w / 2, above) - h) - round(y)))
        return best, round(self.ground(best + w / 2, above) - h)

    # -- entities ----------------------------------------------------------
    def coins(self, x0, x1, n, above):
        for k in range(n):
            x = round(x0 + (x1 - x0) * k / max(1, n - 1))
            self.emit("coins:add(%d,%d)" % self.rest('coin', x, above))

    def pickup(self, x, above, kind):
        self.emit('pickups:add(%d,%d,"%s")' % (*self.rest(kind, x, above), kind))

    def crate(self, x, y, kind="gem"):
        self.emit(f'crates:add({x},{y},"{kind}")')
        self.tops.append([(x, y), (x + 50, y)])

    def crates_on(self, x, above, kinds):
        """a stack, from the ground up"""
        y = self.seat("crate", x, above)
        for kind in kinds:
            self.crate(x, y, kind)
            y -= 50

    def spring(self, x, above, kind="spring_s", dir=0):
        # on its side (dir 1 or 3) it is 30 wide and 60 tall
        y = self.seat("spring", x, above) - (30 if dir in (1, 3) else 0)
        self.emit(f'springs:add({x},{y},{dir},"{kind}")')

    def walker(self, kind, x, above, dist, speed=100, dir=0):
        # it starts anywhere along its patrol, at this height: above the
        # highest ground on the way, or it starts inside a slope
        w = SIZES[kind][0]
        y = min(self.seat(kind, px, above) for px in range(x, x + dist + 1, 10)) - 2
        self.emit(f'enemies:add({x},{y},{speed},{dist},{dir},"{kind}")')

    def spikes(self, kind, x, above, dir=0):
        self.emit(f'enemies:add({x},{self.seat(kind, x, above)},0,0,{dir},"{kind}")')

    def enemy(self, kind, x, y, speed=0, dist=0, dir=0, angle=None):
        a = f",{angle}" if angle is not None else ""
        self.emit(f'enemies:add({x},{y},{speed},{dist},{dir},"{kind}"{a})')

    def prop(self, kind, x, above, sink=4, flip=False):
        self.emit(f'props:add({x},{self.seat(kind, x, above, sink)},0,{self.b(flip)},"{kind}",0)')

    def checkpoint(self, x, above):
        self.emit(f"checkpoints:add({x},{self.seat('checkpoint', x, above)})")

    def tip(self, x, y, text):
        self.emit(f'tips:add({x},{y},"{text}")')

    def save(self, path):
        open(path, "w").write("\n".join(self.out) + "\n")


def ease(kind, t):
    if kind == "cos": return (1 - math.cos(t * math.pi)) / 2
    if kind == "in": return 1 - math.cos(t * math.pi / 2)
    if kind == "out": return math.sin(t * math.pi / 2)
    return t


def profile(ctrl):
    pts = [(ctrl[0][0], ctrl[0][1])]
    for a, b in zip(ctrl, ctrl[1:]):
        kind = b[2] if len(b) > 2 else "cos"
        n = max(1, round((b[0] - a[0]) / STEP))
        for k in range(1, n + 1):
            t = k / n
            pts.append((a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * ease(kind, t)))
    return pts


def gap(name, a, b, drop=0):
    """a jump from a ledge's end at a to one starting at b, landing drop
    px lower (negative: higher): must be within a running jump"""
    rise = -drop
    assert rise <= JUMPH - 20, f"{name}: {rise} up is too high"
    # time in the air to come down to the landing, at 500 px/s
    t = (780 + math.sqrt(780 ** 2 - 4 * 1000 * rise)) / 2000
    assert b - a <= 500 * t - PW, f"{name}: {b - a} px gap, reach {500 * t - PW:.0f}"


def main(outdir):
    m = Map()
    m.emit('world.gravity = 2000')
    m.emit('world.mapmusic = "sounds/music/exploration.ogg"')
    m.emit('world.mapambient = 0')
    m.emit('world.maptitle = "Crossroads Canyon"')
    m.emit('world.mapdescription = "Two roads through the canyon: the low road over the hills and through the ruins, or the high road across the treetops and rooftops. Springs take you up; find the doorway to the hidden vault."')
    m.emit('world.nextmap = "title"')
    m.emit('world.deadzone = 2000')
    m.emit('world:setbackground("mountains")')
    m.out += theme("autumn")

    # ---- A: the meadow (-800 .. 800) -------------------------------------
    m.rect(-800, -1400, 200, 2000)                  # the wall at the start
    m.rect(-600, 0, 1400, 600)                      # the meadow
    m.emit('decals:add(-560,-700,160,700,100,1)')   # a waterfall down the wall
    m.prop("tree2", -560, 0, 10)
    m.prop("bush", -180, 0)
    m.prop("flower", 100, 0)
    m.prop("flower2", 260, 0)
    m.prop("log_fence", 330, 0)
    m.emit('portals:add(-60,-80,"spawn")')
    m.tip(80, -300, "Two roads lead on: springs take you up to the high road")
    m.coins(-300, -100, 4, 0)
    m.crates_on(150, 0, ["gem", "gem"])
    m.crates_on(200, 0, ["gem"])
    m.walker("walker", 420, 0, 200)
    # up: a spring to the high road, the start of its background platforms
    m.spring(700, 0, "spring_s")
    m.prop("lantern", 590, 0)

    # ---- B: the hills, and the treetops over them (800 .. 3600) ----------
    L1 = m.land("the rolling hills, to a kicker over the spike pit", [
        (800, 0), (1100, -60), (1400, 40), (1700, -80), (2000, 40), (2150, 60),
        (2400, -20, "in")], 600)
    # the spike pit: jump it, or slide off the kicker
    m.rect(2400, 420, 330, 180, tex=3, surf=0)
    for x in (2410, 2490, 2570, 2650):
        m.spikes("spike", x, 420)
    L2 = m.land("the far side of the pit, up to the ruins", [
        (2730, 120), (3000, 120), (3300, 40), (3600, 0)], 600)
    gap("spike pit (jumping)", 2400, 2730, 140)
    # or run across the crumbling bridge over it, before it falls
    for x in range(2400, 2730, 30):
        m.emit(f'traps:add({x},0,"bridge")')
    m.coins(1060, 1140, 3, -200)
    m.coins(1660, 1740, 3, -200)
    m.coins(2200, 2340, 3, -200)
    m.walker("hopper", 1250, -100, 300)
    m.walker("walker", 3050, -100, 250)
    m.prop("fern", 1500, -100)
    m.prop("rock", 1950, -100)
    m.prop("mushrooms", 2880, 0)
    m.prop("tree3", 3150, -100, 10)

    # the high road: treetop ledges (one-way), a bumper over a gap
    m.back(650, -330, 400)
    m.back(1250, -400, 350)
    gap("high 1", 1050, 1250, -70)
    m.back(1800, -350, 320)
    gap("high 2", 1600, 1800, 50)
    # logs across it: they drop when stood on
    for k, x in enumerate(range(1600, 1800, 30)):
        m.emit(f'traps:add({x},-400,"log",{k % 4 + 1})')
    m.back(2300, -470, 450)
    m.emit('bumpers:add(2600,-700)')                # a bounce, jumping under it
    gap("high 3", 2120, 2300, -120)
    m.back(2900, -400, 400)
    gap("high 4", 2750, 2900, 70)
    # a turret at the high road's end, watching both roads: jump on it
    m.spikes("turret", 3230, -500)
    m.coins(700, 1000, 4, -400)
    m.coins(1300, 1550, 3, -500)
    m.crates_on(1500, -500, ["magnet"])
    m.coins(2350, 2700, 5, -600)
    m.coins(2950, 3250, 4, -500)
    m.enemy("bird", 1830, -530, 100, 230)
    m.enemy("bee", 2320, -660, 120, 160)
    m.crates_on(2650, -600, ["shield"])

    # ---- C: the ruins (3600 .. 6500) ---------------------------------------
    m.rect(3600, 0, 2900, 600, tex=4, surf=0)       # the floor, low road
    m.checkpoint(3680, 0)
    m.prop("column", 3850, 0)
    # the rooftop: a mass over the tunnel, the high road on top of it.
    # The tunnel's roof is 200 up; a cap over a shaft for the crusher
    m.rect(4400, -560, 1100, 360, tex=4, surf=1)
    m.rect(5500, -560, 160, 100, tex=4, surf=1)
    m.rect(5660, -560, 440, 360, tex=4, surf=1)
    for x in (4600, 4900, 5200, 5850):        # windows
        m.emit(f"holes:add({x},-440,90,140)")
    # up: a big spring before the ruins
    m.spring(4200, 0, "spring_l")
    m.tip(4050, -260, "Springs: the bigger, the higher")
    m.prop("barrel", 4300, 0)

    # the low road, the tunnel: a claw, icicles, a crusher, timed spikes
    m.enemy("claw", 4720, -200, 0, 200)
    for x in (5100, 5160, 5220):
        m.enemy("icicle", x, -200)
    m.enemy("crusher", 5515, -460, -100, 210)
    m.spikes("spike_timer", 5850, 0)
    m.coins(4550, 4650, 3, 0)
    m.coins(4950, 5350, 5, 0)
    m.coins(5700, 5800, 2, 0)
    m.coins(6150, 6300, 3, 0)
    m.emit('enemies:add(6040,-32,0,0,0,"turret")')  # at the tunnel's end

    # the high road, the rooftop: a spikeball, bricks with coins on them
    # (bump them from below), a goblin
    m.enemy("spikeball", 4880, -830, 0, 0, 0, 0)
    for x in range(5280, 5460, 30):
        m.emit(f'traps:add({x},-760,"brick")')
        m.tops.append([(x, -760), (x + 30, -760)])
    m.coins(5290, 5420, 4, -800)
    m.walker("goblin", 5680, -600, 220, 180)
    m.prop("pillar", 5960, -600)
    m.pickup(6010, -600, "star")

    # the roads meet: a blob in the open, then the second checkpoint
    m.walker("blob", 6150, 0, 180, 140)

    # ---- D: the lava lake (6500 .. 8600) -------------------------------
    m.rect(6500, 0, 500, 600, tex=4, surf=0)
    m.checkpoint(6560, 0)
    m.rect(7000, 300, 1600, 300, tex=3, surf=0)     # the lake's bed
    m.emit('materials:add(7000,110,1600,190,"lava")')
    m.prop("crystals", 6700, 0)
    m.spikes("spike_large", 6840, 0)
    # the low road: a moving platform, a swinging one, a falling one
    m.movingx(7150, 0, 160, 330)
    m.swing(7950, -260)
    m.rect(8250, 0, 160, 30, tex=2, surf=0, fall=True)
    m.tops.pop()  # nothing rests on it
    gap("falling to the shore", 8410, 8600, 0)

    # the high road: a big spring up, a lift, a life, and a long running
    # jump down to the shore
    m.spring(6600, 0, "spring_l")
    m.back(6900, -760, 300)
    m.enemy("bee", 6930, -960, 100, 220)
    m.movingy(7330, -860, 140, 260)
    m.back(7600, -700, 650)
    m.pickup(7700, -700, "life")
    m.coins(7780, 8000, 4, -700)
    gap("high road to the shore", 8250, 8600, 700)

    # ---- E: the climb to the goal (8600 .. 10400) ------------------------
    L3 = m.land("the shore and the last climb", [
        (8600, 0), (8900, 0), (9150, -80), (9450, -300), (9650, -300)], 600)
    # the gap at the top: a bottomless drop (the death material, unseen)
    m.emit('materials:add(9650,560,180,40,"death")')
    m.rect(9830, -300, 700, 900)
    gap("to the goal", 9650, 9830, 0)
    m.rect(10530, -1400, 200, 2000)                 # the wall at the end
    m.prop("cattails", 8650, 0)
    m.emit(f'portals:add(8760,{m.seat("door", 8760, 0)},"doorway","showcase_bonus.lua")')
    m.prop("arch3", 8650, -50, 0)
    m.tip(8800, -330, "A vault, behind the arch: press up")
    m.walker("shadow", 9000, -400, 300, 60)
    m.coins(9200, 9400, 4, -400)
    # a turret under an overhang, looking down on the climb
    m.rect(9150, -620, 300, 40, tex=5, surf=0)
    m.emit('enemies:add(9278,-580,0,0,2,"turret")')
    m.prop("tree", 10000, -300, 10)
    m.emit(f'portals:add(10250,{m.seat("goal", 10250, -300)},"goal")')
    m.coins(9900, 10100, 4, -300)
    m.save(os.path.join(outdir, "showcase.lua"))

    # ---- the vault: a doorway back, treasure, a bumper and springs, in
    # the vault theme: blue bricks (texture 2) in the dark
    v = Map()
    v.emit('world.gravity = 2000')
    v.emit('world.mapmusic = "sounds/music/paradise.ogg"')
    v.emit('world.mapambient = 0')
    v.emit('world.maptitle = "Crossroads Canyon: the vault"')
    v.emit('world.mapdescription = "A hidden vault under the canyon."')
    v.emit('world.nextmap = "title"')
    v.emit('world.deadzone = 2000')
    v.emit('world:setbackground("none")')
    v.out += theme("vault")
    B = 2  # brick
    v.rect(-500, -1000, 100, 1600, tex=B, surf=0)
    v.rect(1400, -1000, 100, 1600, tex=B, surf=0)
    v.rect(-500, -1100, 2000, 100, tex=B, surf=0)
    v.rect(-400, 0, 1800, 600, tex=B, surf=0)
    v.emit('portals:add(-300,-80,"spawn")')
    v.emit(f'portals:add(-310,{v.seat("door", -310, 0)},"doorway","back")')
    for x in (-150, 1220):
        v.prop("lantern", x, 0)
    for x in (100, 560, 1050):
        v.emit(f'props:add({x},-1000,0,false,"chain",0)')
    v.back(150, -300, 300, tex=B)
    v.back(600, -500, 450, tex=B)
    v.back(1150, -300, 200, tex=B)
    v.spring(500, 0, "spring_m")
    v.spring(-390, 0, "spring_m", dir=1)   # a fling along the floor
    v.emit('bumpers:add(900,-700)')
    v.coins(0, 1240, 14, 0)
    v.coins(180, 420, 5, -400)
    for x in range(700, 920, 40):
        v.pickup(x, -600, "gem")
    v.crates_on(1200, -400, ["gem", "life"])
    v.crates_on(1300, 0, ["gem", "gem", "gem"])
    v.save(os.path.join(outdir, "showcase_bonus.lua"))


if __name__ == "__main__":
    outdir = sys.argv[1] if len(sys.argv) > 1 else MAPSDIR
    os.makedirs(outdir, exist_ok=True)
    main(outdir)
