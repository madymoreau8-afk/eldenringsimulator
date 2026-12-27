--!nonstrict
-- Bibliothèque de mouvements. Chaque clip porte ses fenêtres de frappe : l'image EST la hitbox.
local Skeleton = require(script.Parent.Skeleton)
local Clip = require(script.Parent.Clip)

export type Hit = { t0: number, t1: number, arc: number, rm: number, mv: number, ring: number?, at: number?, stag: number? }
export type Move = { t0: number, t1: number, d: number }
export type Meta = {
	clip: Clip.Clip,
	dur: number,
	hits: { Hit },
	moves: { Move },
	cancel: number,
	fade: number,
	two: boolean,
	air: number?,
	leap: boolean, -- vise la cible sans la dépasser
	through: boolean, -- traverse la cible
}
type Spec = {
	hits: { any }?,
	moves: { any }?,
	cancel: number?,
	fade: number?,
	two: boolean?,
	loop: boolean?,
	air: number?,
	leap: boolean?,
	through: boolean?,
}

local Clips: { [string]: Meta } = {}

local function def(name: string, skel: any, dur: number, spec: any, keys: any)
	local hits: { Hit } = {}
	for _, h in spec.hits or {} do
		table.insert(hits, {
			t0 = h[1], t1 = h[2], arc = h.arc or 150, rm = h.rm or 1, mv = h.mv or 1,
			ring = h.ring, at = h.at, stag = h.stag,
		})
	end
	local moves: { Move } = {}
	for _, m in spec.moves or {} do
		table.insert(moves, { t0 = m[1], t1 = m[2], d = m[3] })
	end
	Clips[name] = {
		clip = Clip.compile(name, skel, dur, keys, spec.loop),
		dur = dur,
		hits = hits,
		moves = moves,
		cancel = spec.cancel or dur,
		fade = spec.fade or 0.09,
		two = spec.two == true,
		air = spec.air,
		leap = spec.leap == true,
		through = spec.through == true,
	}
end

local B = Skeleton.biped
local function bi(name: string, dur: number, spec: Spec, keys: { any })
	def(name, B, dur, spec, keys)
end

-- Postures de repos par famille d'arme (utilisées aussi par la locomotion).
local stances: { [string]: { [string]: { number } } } = {
	none = { AR = { 6, 0, 9 }, FR = { 18, 0, 0 }, HR = { 0, 0, 0 }, AL = { 6, 0, -9 }, FL = { 18, 0, 0 }, HL = { 0, 0, 0 } },
	sword = { AR = { 14, -14, 14 }, FR = { 42, 0, 0 }, HR = { -22, 0, 0 }, AL = { 22, 18, -16 }, FL = { 58, 0, 0 }, HL = { 0, 0, 0 } },
	great = { AR = { 34, -16, 12 }, FR = { 112, 0, 0 }, HR = { 34, 0, 0 }, AL = { 14, 0, -14 }, FL = { 26, 0, 0 }, HL = { 0, 0, 0 } },
	twin = { AR = { 12, -10, 22 }, FR = { 68, 20, 0 }, HR = { -8, 0, 0 }, AL = { 12, 10, -22 }, FL = { 68, -20, 0 }, HL = { -8, 0, 0 } },
	scythe = { AR = { 18, -22, 18 }, FR = { 64, 0, 0 }, HR = { 26, 0, 0 }, AL = { 30, 22, -8 }, FL = { 70, 0, 0 }, HL = { 0, 0, 0 } },
	spear = { AR = { 4, -14, 16 }, FR = { 74, 0, 0 }, HR = { 6, 0, 0 }, AL = { 34, 20, -8 }, FL = { 62, 0, 0 }, HL = { 0, 0, 0 } },
	hammer = { AR = { 30, -14, 12 }, FR = { 116, 0, 0 }, HR = { 40, 0, 0 }, AL = { 24, 14, -10 }, FL = { 60, 0, 0 }, HL = { 0, 0, 0 } },
	curve = { AR = { -14, -8, 14 }, FR = { 24, 0, 0 }, HR = { -30, 0, 0 }, AL = { 26, 34, -8 }, FL = { 72, 0, 0 }, HL = { 0, 0, 0 } },
	staff = { AR = { 20, -16, 14 }, FR = { 76, 0, 0 }, HR = { 78, 0, 0 }, AL = { 20, 10, -14 }, FL = { 46, 0, 0 }, HL = { 0, 0, 0 } },
}

-- Générateur de frappes : armement -> gel -> coupe explosive -> suivi -> retour en garde.
type Swing = {
	t0: number, t1: number, dur: number,
	y: { number }, p: { number }, z: { number }?,
	tw: number?, bend: { number }?, wrist: { number }?,
	st: string, body: number?, lean: number?, drop: number?, foot: number?, mirror: boolean?,
}
local function swing(o: Swing): { any }
	local y0, y1, p0, p1 = o.y[1], o.y[2], o.p[1], o.p[2]
	local tw = o.tw or 90
	local bend = o.bend or { 60, 6 }
	local wrist = o.wrist or { -30, -78 }
	local z = o.z or { 0, 0 }
	local body = o.body or 0.46
	local lean = o.lean or 10
	local drop = o.drop or 0.35
	local f = o.foot or 1
	local st = stances[o.st]
	local wind = {
		AR = { p0, y0, z[1] }, FR = { bend[1], tw, 0 }, HR = { wrist[1], 0, 0 },
		AL = { 34, 30, -34 }, FL = { 62, 0, 0 },
		S = { -lean * 0.2, y0 * body, 0 }, P = { 0, y0 * body * 0.42, 0 }, H = { 0, -y0 * body * 0.9, 0 },
		LR = { -22 * f, 0, 6 }, KR = { -26, 0, 0 }, TR = { 14, 0, 0 },
		LL = { 26 * f, 0, -6 }, KL = { -34, 0, 0 }, TL = { 6, 0, 0 },
		off = { 0, -drop * 0.7, 0.16 },
	}
	local over = {
		AR = { p0 + (p0 - p1) * 0.07, y0 + (y0 - y1) * 0.07, z[1] }, FR = { bend[1] + 10, tw, 0 }, HR = { wrist[1] + 8, 0, 0 },
		S = { -lean * 0.1, y0 * body * 1.14, 0 }, off = { 0, -drop * 0.8, 0.22 },
	}
	local hit = {
		AR = { p1, y1, z[2] }, FR = { bend[2], tw, 0 }, HR = { wrist[2], 0, 0 },
		AL = { -22, 10, -46 }, FL = { 30, 0, 0 },
		S = { -lean, y1 * body, 0 }, P = { 0, y1 * body * 0.42, 0 }, H = { lean * 0.6, -y1 * body * 0.85, 0 },
		LR = { -34 * f, 0, 6 }, KR = { -14, 0, 0 }, TR = { 22, 0, 0 },
		LL = { 44 * f, 0, -5 }, KL = { -46, 0, 0 }, TL = { 6, 0, 0 },
		off = { 0, -drop, -0.34 },
	}
	local follow = {
		AR = { p1 + (p1 - p0) * 0.08, y1 + (y1 - y0) * 0.1, z[2] }, S = { -lean * 1.1, y1 * body * 1.12, 0 },
		off = { 0, -drop * 1.05, -0.36 },
	}
	local rest = {
		AR = st.AR, FR = st.FR, HR = st.HR, AL = st.AL, FL = st.FL,
		S = { -2, 0, 0 }, P = { 0, 0, 0 }, H = { 0, 0, 0 },
		LR = { 0, 0, 4 }, KR = { -6, 0, 0 }, TR = { 4, 0, 0 }, LL = { 4, 0, -4 }, KL = { -8, 0, 0 }, TL = { 4, 0, 0 },
		off = { 0, -0.08, 0 },
	}
	return {
		{ o.t0 * 0.66, "o", wind },
		{ o.t0, "l", over },
		{ o.t1, "x", hit },
		{ math.min(o.t1 + 0.14, o.dur - 0.05), "o", follow },
		{ o.dur, "s", rest },
	}
end

local function strike(name: string, o: Swing, spec: Spec)
	if not spec.hits then
		spec.hits = { { o.t0, o.t1 + 0.05 } }
	end
	bi(name, o.dur, spec, swing(o))
end

-- Combos : un léger ralenti d'armement puis une coupe sèche. `cancel` = instant où l'on peut enchaîner.
local function chain(st: string, k: number, two: boolean, reach: number)
	-- k = facteur de lourdeur
	local function T(x: number)
		return x * k
	end
	strike(st .. "_l1", { t0 = T(0.2), t1 = T(0.32), dur = T(0.74), y = { -104, 74 }, p = { 78, 74 }, st = st },
		{ cancel = T(0.42), two = two, moves = { { T(0.12), T(0.32), 3.4 } }, hits = { { T(0.2), T(0.34), arc = 160, rm = reach } } })
	strike(st .. "_l2", { t0 = T(0.18), t1 = T(0.3), dur = T(0.72), y = { 96, -78 }, p = { 82, 84 }, tw = -90, st = st, bend = { 74, 8 }, foot = -1 },
		{ cancel = T(0.4), two = two, moves = { { T(0.1), T(0.3), 3.2 } }, hits = { { T(0.18), T(0.32), arc = 160, rm = reach, mv = 1.05 } } })
	strike(st .. "_l3", { t0 = T(0.26), t1 = T(0.38), dur = T(0.9), y = { -26, 26 }, p = { 196, 34 }, tw = 0, st = st, body = 0.8, lean = 24, drop = 0.6 },
		{ cancel = T(0.52), two = two, moves = { { T(0.18), T(0.38), 4.6 } }, hits = { { T(0.26), T(0.42), arc = 100, rm = reach * 1.05, mv = 1.35, stag = 1.4 } } })
	strike(st .. "_h1", { t0 = T(0.46), t1 = T(0.58), dur = T(1.16), y = { -34, 22 }, p = { 214, 22 }, tw = 0, st = st, body = 0.8, lean = 30, drop = 0.8 },
		{ cancel = T(0.76), two = two, fade = 0.2, moves = { { T(0.34), T(0.58), 5.2 } }, hits = { { T(0.46), T(0.62), arc = 110, rm = reach * 1.1, mv = 1.9, stag = 2.4 } } })
	strike(st .. "_h2", { t0 = T(0.4), t1 = T(0.56), dur = T(1.1), y = { -140, 112 }, p = { 70, 66 }, st = st, body = 0.6, lean = 16, drop = 0.6 },
		{ cancel = T(0.74), two = two, fade = 0.16, moves = { { T(0.3), T(0.54), 4.4 } }, hits = { { T(0.4), T(0.58), arc = 230, rm = reach * 1.1, mv = 1.8, stag = 2.2 } } })
	strike(st .. "_run", { t0 = T(0.22), t1 = T(0.36), dur = T(0.9), y = { -118, 92 }, p = { 60, 80 }, st = st, lean = 22, drop = 0.7 },
		{ cancel = T(0.56), two = two, moves = { { 0, T(0.4), 11 } }, hits = { { T(0.22), T(0.38), arc = 170, rm = reach * 1.1, mv = 1.3, stag = 1.5 } } })
	strike(st .. "_roll", { t0 = T(0.16), t1 = T(0.28), dur = T(0.72), y = { 84, -60 }, p = { 30, 110 }, tw = -60, st = st, lean = 14, drop = 0.7 },
		{ cancel = T(0.42), two = two, moves = { { 0, T(0.3), 6 } }, hits = { { T(0.16), T(0.3), arc = 150, rm = reach, mv = 1.1 } } })
end
chain("sword", 1, false, 1)
chain("curve", 0.94, true, 1)
chain("great", 1.34, true, 1)
chain("scythe", 1.22, true, 1)
chain("hammer", 1.5, true, 1)
chain("staff", 1.02, false, 1)

-- Attaque finale spécifique de la lame courbe : dégainé fulgurant.
strike("curve_l4", { t0 = 0.22, t1 = 0.32, dur = 0.86, y = { 118, -96 }, p = { 50, 88 }, tw = -90, st = "curve", lean = 20, drop = 0.8 },
	{ two = true, cancel = 0.5, moves = { { 0.14, 0.32, 7 } }, hits = { { 0.22, 0.36, arc = 180, rm = 1.1, mv = 1.35, stag = 1.4 } } })
strike("sword_l4", { t0 = 0.26, t1 = 0.4, dur = 0.92, y = { -150, 130 }, p = { 78, 70 }, st = "sword", body = 0.62, lean = 14 },
	{ cancel = 0.56, moves = { { 0.14, 0.38, 4.4 } }, hits = { { 0.26, 0.42, arc = 240, rm = 1.05, mv = 1.4, stag = 1.5 } } })

-- Lances : estocs.
local function thrust(name: string, t0: number, t1: number, dur: number, st: string, spec: any, deep: number?)
	local d = deep or 1
	local r = stances[st]
	spec.hits = spec.hits or { { t0, t1 + 0.08, arc = 46, rm = 1.15 } }
	bi(name, dur, spec, {
		{ t0 * 0.7, "o", {
			AR = { -46, -18, 10 }, FR = { 118, 0, 0 }, HR = { -66, 0, 0 }, AL = { 64, 24, 0 }, FL = { 30, 0, 0 },
			S = { -6, -42, 0 }, P = { 0, -20, 0 }, H = { 0, 52, 0 }, LR = { -26, 0, 6 }, KR = { -32, 0, 0 }, TR = { 16, 0, 0 },
			LL = { 24, 0, -4 }, KL = { -40, 0, 0 }, TL = { 10, 0, 0 }, off = { 0, -0.4, 0.3 },
		} },
		{ t0, "l", { AR = { -54, -20, 10 }, FR = { 124, 0, 0 }, S = { -4, -48, 0 }, off = { 0, -0.45, 0.4 } } },
		{ t1, "x", {
			AR = { 88, 14, 0 }, FR = { 3, 0, 0 }, HR = { -88, 0, 0 }, AL = { -30, 0, -40 }, FL = { 40, 0, 0 },
			S = { -16 * d, 38, 0 }, P = { 0, 16, 0 }, H = { 12, -46, 0 }, LR = { -44, 0, 6 }, KR = { -10, 0, 0 }, TR = { 30, 0, 0 },
			LL = { 56, 0, -4 }, KL = { -58, 0, 0 }, TL = { 6, 0, 0 }, off = { 0, -0.7 * d, -0.6 },
		} },
		{ t1 + 0.12, "o", { AR = { 90, 16, 0 }, off = { 0, -0.74 * d, -0.64 } } },
		{ dur, "s", {
			AR = r.AR, FR = r.FR, HR = r.HR, AL = r.AL, FL = r.FL, S = { -2, 0, 0 }, P = { 0, 0, 0 }, H = { 0, 0, 0 },
			LR = { 0, 0, 4 }, KR = { -6, 0, 0 }, TR = { 4, 0, 0 }, LL = { 4, 0, -4 }, KL = { -8, 0, 0 }, TL = { 4, 0, 0 }, off = { 0, -0.08, 0 },
		} },
	})
end
thrust("spear_l1", 0.2, 0.3, 0.72, "spear", { two = true, cancel = 0.4, moves = { { 0.1, 0.3, 3.4 } } })
thrust("spear_l2", 0.18, 0.28, 0.7, "spear", { two = true, cancel = 0.38, moves = { { 0.08, 0.28, 3.4 } } })
strike("spear_l3", { t0 = 0.24, t1 = 0.4, dur = 0.9, y = { -120, 100 }, p = { 72, 66 }, st = "spear", lean = 14 },
	{ two = true, cancel = 0.54, moves = { { 0.14, 0.36, 3 } }, hits = { { 0.24, 0.42, arc = 220, rm = 1, mv = 1.3, stag = 1.4 } } })
thrust("spear_h1", 0.44, 0.54, 1.08, "spear", { two = true, cancel = 0.72, fade = 0.2, moves = { { 0.34, 0.54, 8 } }, hits = { { 0.44, 0.62, arc = 54, rm = 1.25, mv = 2, stag = 2.2 } } }, 1.2)
strike("spear_h2", { t0 = 0.42, t1 = 0.6, dur = 1.12, y = { -165, 150 }, p = { 66, 60 }, st = "spear", body = 0.7, drop = 0.7 },
	{ two = true, cancel = 0.76, fade = 0.16, moves = { { 0.3, 0.56, 3 } }, hits = { { 0.42, 0.62, arc = 300, rm = 1.05, mv = 1.7, stag = 2 } } })
thrust("spear_run", 0.2, 0.32, 0.86, "spear", { two = true, cancel = 0.54, moves = { { 0, 0.36, 13 } }, hits = { { 0.2, 0.4, arc = 56, rm = 1.2, mv = 1.35, stag = 1.6 } } }, 1.15)
thrust("spear_roll", 0.14, 0.24, 0.66, "spear", { two = true, cancel = 0.4, moves = { { 0, 0.26, 6 } }, hits = { { 0.14, 0.3, arc = 50, rm = 1.15, mv = 1.1 } } })

-- Dagues jumelles : coups alternés droite / gauche, hits multiples.
local function twin(name: string, t0: number, t1: number, dur: number, spec: any, a: any, b: any)
	bi(name, dur, spec, {
		{ t0 * 0.7, "o", {
			AR = a[1], FR = { 70, 60, 0 }, HR = { -20, 0, 0 }, AL = b[1], FL = { 70, -60, 0 }, HL = { -20, 0, 0 },
			S = { -8, a[3], 0 }, P = { 0, a[3] * 0.4, 0 }, H = { 4, -a[3], 0 }, LR = { -26, 0, 8 }, KR = { -34, 0, 0 }, TR = { 16, 0, 0 },
			LL = { 32, 0, -8 }, KL = { -44, 0, 0 }, TL = { 8, 0, 0 }, off = { 0, -0.5, 0.1 },
		} },
		{ t1, "x", {
			AR = a[2], FR = { 10, 70, 0 }, HR = { -70, 0, 0 }, AL = b[2], FL = { 10, -70, 0 }, HL = { -70, 0, 0 },
			S = { -20, -a[3] * 0.9, 0 }, P = { 0, -a[3] * 0.35, 0 }, H = { 12, a[3] * 0.8, 0 }, LR = { -38, 0, 8 }, KR = { -20, 0, 0 }, TR = { 24, 0, 0 },
			LL = { 48, 0, -8 }, KL = { -52, 0, 0 }, TL = { 6, 0, 0 }, off = { 0, -0.65, -0.35 },
		} },
		{ t1 + 0.1, "o", { S = { -22, -a[3], 0 }, off = { 0, -0.68, -0.38 } } },
		{ dur, "s", {
			AR = stances.twin.AR, FR = stances.twin.FR, HR = stances.twin.HR, AL = stances.twin.AL, FL = stances.twin.FL, HL = stances.twin.HL,
			S = { -4, 0, 0 }, P = { 0, 0, 0 }, H = { 0, 0, 0 }, LR = { 0, 0, 6 }, KR = { -10, 0, 0 }, TR = { 6, 0, 0 }, LL = { 6, 0, -6 }, KL = { -12, 0, 0 }, TL = { 4, 0, 0 },
			off = { 0, -0.15, 0 },
		} },
	})
end
twin("twin_l1", 0.13, 0.22, 0.54, { cancel = 0.28, moves = { { 0.06, 0.2, 2.8 } }, hits = { { 0.13, 0.24, arc = 140 } } },
	{ { 84, -100, 0 }, { 80, 70, 0 }, -34 }, { { 20, 20, -40 }, { 40, 40, -30 } })
twin("twin_l2", 0.12, 0.2, 0.52, { cancel = 0.26, moves = { { 0.04, 0.2, 2.8 } }, hits = { { 0.12, 0.22, arc = 140 } } },
	{ { 30, -20, 30 }, { 20, -30, 40 }, 34 }, { { 84, 100, 0 }, { 80, -70, 0 } })
twin("twin_l3", 0.14, 0.24, 0.58, { cancel = 0.32, moves = { { 0.06, 0.22, 3.4 } }, hits = { { 0.14, 0.2, arc = 150, mv = 0.7 }, { 0.2, 0.28, arc = 150, mv = 0.7 } } },
	{ { 90, -110, 0 }, { 70, 60, 0 }, -16 }, { { 90, 110, 0 }, { 70, -60, 0 } })
twin("twin_l4", 0.2, 0.32, 0.76, { cancel = 0.46, moves = { { 0.1, 0.3, 5.4 } }, hits = { { 0.2, 0.27, arc = 160, mv = 0.85 }, { 0.27, 0.36, arc = 160, mv = 0.95, stag = 1.4 } } },
	{ { 190, -30, 0 }, { 30, 30, 0 }, -20 }, { { 190, 30, 0 }, { 30, -30, 0 } })
twin("twin_h1", 0.32, 0.44, 0.94, { cancel = 0.6, fade = 0.16, moves = { { 0.22, 0.42, 7 } }, hits = { { 0.32, 0.38, arc = 130, mv = 1.05, stag = 1.2 }, { 0.38, 0.5, arc = 130, mv = 1.05, stag = 1.2 } } },
	{ { 200, -40, 0 }, { 20, 24, 0 }, -26 }, { { 200, 40, 0 }, { 20, -24, 0 } })
twin("twin_h2", 0.3, 0.42, 0.92, { cancel = 0.58, fade = 0.14, moves = { { 0.2, 0.4, 4 } }, hits = { { 0.3, 0.36, arc = 220, mv = 0.95 }, { 0.36, 0.48, arc = 220, mv = 1, stag = 1.3 } } },
	{ { 80, 110, 0 }, { 80, -80, 0 }, 44 }, { { 80, -110, 0 }, { 80, 80, 0 } })
twin("twin_run", 0.18, 0.3, 0.74, { cancel = 0.46, moves = { { 0, 0.32, 12 } }, hits = { { 0.18, 0.24, arc = 140, mv = 0.8 }, { 0.24, 0.34, arc = 140, mv = 0.8, stag = 1.3 } } },
	{ { 90, -120, 0 }, { 76, 50, 0 }, -20 }, { { 90, 120, 0 }, { 76, -50, 0 } })
twin("twin_roll", 0.12, 0.2, 0.56, { cancel = 0.32, moves = { { 0, 0.24, 6 } }, hits = { { 0.12, 0.24, arc = 150, mv = 1.15 } } },
	{ { 30, -80, 0 }, { 110, 50, 0 }, -30 }, { { 30, 80, 0 }, { 110, -50, 0 } })

-- Le quatrième coup des armes lourdes reprend le balayage ample.
for _, st in { "great", "scythe", "hammer", "staff", "spear" } do
	Clips[st .. "_l4"] = Clips[st .. "_h2"]
end

-- Compétences et mouvements communs -------------------------------------------------------------
local two = stances.great
bi("sk_dash", 0.86, { cancel = 0.56, moves = { { 0.2, 0.36, 24 } }, hits = { { 0.2, 0.42, arc = 200, rm = 1.25, mv = 2.3, stag = 2.4 } } },
	swing({ t0 = 0.22, t1 = 0.36, dur = 0.86, y = { -130, 110 }, p = { 70, 82 }, st = "sword", lean = 26, drop = 0.95 }))
bi("sk_wave", 1.24, { two = true, cancel = 0.86, fade = 0.18, moves = { { 0.4, 0.56, 3 } }, hits = { { 0.5, 0.64, arc = 120, rm = 1.1, mv = 1.7, stag = 2.6 } } },
	swing({ t0 = 0.5, t1 = 0.6, dur = 1.24, y = { -20, 14 }, p = { 216, 16 }, tw = 0, st = "great", body = 0.8, lean = 36, drop = 1.05 }))
bi("sk_flurry", 1.12, {
	cancel = 0.9, moves = { { 0.1, 0.8, 6 } },
	hits = {
		{ 0.14, 0.2, arc = 140, mv = 0.55 }, { 0.26, 0.32, arc = 140, mv = 0.55 }, { 0.38, 0.44, arc = 140, mv = 0.55 },
		{ 0.5, 0.56, arc = 140, mv = 0.55 }, { 0.62, 0.68, arc = 140, mv = 0.6 }, { 0.76, 0.86, arc = 180, mv = 1.2, stag = 2 },
	},
}, (function()
	local keys = {}
	for i = 0, 4 do
		local s = if i % 2 == 0 then 1 else -1
		table.insert(keys, { 0.1 + i * 0.12, "o", {
			AR = { 90, if s > 0 then -90 else 50, 0 }, FR = { if s > 0 then 80 else 8, 70, 0 }, HR = { -60, 0, 0 },
			AL = { 90, if s > 0 then -50 else 90, 0 }, FL = { if s > 0 then 8 else 80, -70, 0 }, HL = { -60, 0, 0 },
			S = { -18, -30 * s, 0 }, H = { 10, 26 * s, 0 }, LR = { -30, 0, 8 }, KR = { -30, 0, 0 }, LL = { 44, 0, -8 }, KL = { -50, 0, 0 }, off = { 0, -0.6, -0.2 },
		} })
	end
	table.insert(keys, { 0.74, "o", { AR = { 190, -60, 0 }, FR = { 60, 0, 0 }, AL = { 190, 60, 0 }, FL = { 60, 0, 0 }, S = { 10, 0, 0 }, off = { 0, -0.2, 0 } } })
	table.insert(keys, { 0.82, "x", { AR = { 30, 40, 0 }, FR = { 6, 0, 0 }, AL = { 30, -40, 0 }, FL = { 6, 0, 0 }, S = { -34, 0, 0 }, H = { 20, 0, 0 }, off = { 0, -0.9, -0.4 } } })
	table.insert(keys, { 1.12, "s", {
		AR = stances.twin.AR, FR = stances.twin.FR, HR = stances.twin.HR, AL = stances.twin.AL, FL = stances.twin.FL, HL = stances.twin.HL,
		S = { -4, 0, 0 }, H = { 0, 0, 0 }, LR = { 0, 0, 6 }, KR = { -10, 0, 0 }, LL = { 6, 0, -6 }, KL = { -12, 0, 0 }, off = { 0, -0.15, 0 },
	} })
	return keys
end)())
local function spinKeys(st: string, t0: number, t1: number, dur: number, turns: number): { any }
	local r = stances[st]
	return {
		{ t0, "o", { P = { 0, -70, 0 }, S = { -8, -30, 0 }, AR = { 78, -60, 0 }, FR = { 20, 90, 0 }, HR = { -72, 0, 0 }, AL = { 50, 40, -20 }, FL = { 40, 0, 0 },
			LR = { -20, 0, 12 }, KR = { -40, 0, 0 }, LL = { 26, 0, -12 }, KL = { -46, 0, 0 }, off = { 0, -0.6, 0 } } },
		{ t1, "s", { P = { 0, 360 * turns, 0 }, S = { -14, 20, 0 }, AR = { 80, -20, 0 }, FR = { 6, 90, 0 }, HR = { -80, 0, 0 }, AL = { 60, 30, -30 }, FL = { 20, 0, 0 },
			LR = { -20, 0, 14 }, KR = { -36, 0, 0 }, LL = { 26, 0, -14 }, KL = { -40, 0, 0 }, off = { 0, -0.7, 0 } } },
		{ dur, "s", { P = { 0, 360 * turns, 0 }, S = { -2, 0, 0 }, AR = r.AR, FR = r.FR, HR = r.HR, AL = r.AL, FL = r.FL,
			LR = { 0, 0, 4 }, KR = { -6, 0, 0 }, LL = { 4, 0, -4 }, KL = { -8, 0, 0 }, off = { 0, -0.08, 0 } } },
	}
end
bi("sk_spin", 1.3, { two = true, cancel = 0.98, fade = 0.14, moves = { { 0.24, 0.9, 9 } },
	hits = { { 0.26, 0.46, arc = 360, rm = 1.05, mv = 0.95 }, { 0.5, 0.68, arc = 360, rm = 1.05, mv = 0.95 }, { 0.72, 0.92, arc = 360, rm = 1.1, mv = 1.2, stag = 2 } } },
	spinKeys("scythe", 0.2, 0.92, 1.3, 3))
bi("sk_lance", 1.1, { two = true, cancel = 0.74, fade = 0.16, moves = { { 0.34, 0.5, 16 } }, hits = { { 0.36, 0.56, arc = 60, rm = 1.6, mv = 2.6, stag = 2.6 } } },
	(function()
		local k = {}
		for _, key in { { 0.26, "o" }, { 0.36, "l" }, { 0.46, "x" }, { 0.62, "o" }, { 1.1, "s" } } do
			table.insert(k, key)
		end
		local r = stances.spear
		k[1][3] = { AR = { -60, -20, 14 }, FR = { 126, 0, 0 }, HR = { -62, 0, 0 }, AL = { 70, 24, 0 }, FL = { 20, 0, 0 }, S = { 4, -56, 0 }, P = { 0, -30, 0 }, H = { 0, 70, 0 }, LR = { -34, 0, 6 }, KR = { -50, 0, 0 }, LL = { 40, 0, -4 }, KL = { -50, 0, 0 }, off = { 0, -0.8, 0.5 } }
		k[2][3] = { S = { 6, -60, 0 }, off = { 0, -0.85, 0.6 } }
		k[3][3] = { AR = { 90, 14, 0 }, FR = { 2, 0, 0 }, HR = { -90, 0, 0 }, AL = { -40, 0, -50 }, FL = { 20, 0, 0 }, S = { -26, 46, 0 }, P = { 0, 20, 0 }, H = { 22, -56, 0 }, LR = { -58, 0, 6 }, KR = { -6, 0, 0 }, LL = { 70, 0, -4 }, KL = { -74, 0, 0 }, off = { 0, -1, -0.8 } }
		k[4][3] = { off = { 0, -1, -0.85 } }
		k[5][3] = { AR = r.AR, FR = r.FR, HR = r.HR, AL = r.AL, FL = r.FL, S = { -2, 0, 0 }, P = { 0, 0, 0 }, H = { 0, 0, 0 }, LR = { 0, 0, 4 }, KR = { -6, 0, 0 }, LL = { 4, 0, -4 }, KL = { -8, 0, 0 }, off = { 0, -0.08, 0 } }
		return k
	end)())
bi("sk_quake", 1.62, { leap = true, two = true, cancel = 1.2, fade = 0.24, air = 5, moves = { { 0.4, 0.76, 9 } }, hits = { { 0.76, 0.9, arc = 360, rm = 1.5, mv = 2.7, stag = 4, ring = 1 } } }, {
	{ 0.4, "o", { AR = { 150, -20, 0 }, FR = { 60, 0, 0 }, HR = { 10, 0, 0 }, S = { 16, -10, 0 }, H = { -10, 0, 0 }, LR = { 10, 0, 6 }, KR = { -50, 0, 0 }, LL = { 20, 0, -6 }, KL = { -60, 0, 0 }, off = { 0, -0.9, 0 } } },
	{ 0.6, "o", { AR = { 205, 0, 0 }, FR = { 50, 0, 0 }, HR = { 0, 0, 0 }, S = { 20, 0, 0 }, LR = { 50, 0, 6 }, KR = { -80, 0, 0 }, LL = { 30, 0, -6 }, KL = { -90, 0, 0 }, off = { 0, 0, 0 } } },
	{ 0.78, "i", { AR = { 24, 0, 0 }, FR = { 6, 0, 0 }, HR = { -76, 0, 0 }, S = { -44, 0, 0 }, H = { 26, 0, 0 }, LR = { -20, 0, 14 }, KR = { -50, 0, 0 }, LL = { 60, 0, -14 }, KL = { -80, 0, 0 }, off = { 0, -1.2, -0.3 } } },
	{ 1.1, "o", { S = { -46, 0, 0 }, off = { 0, -1.25, -0.3 } } },
	{ 1.62, "s", { AR = two.AR, FR = two.FR, HR = two.HR, S = { -2, 0, 0 }, H = { 0, 0, 0 }, LR = { 0, 0, 4 }, KR = { -6, 0, 0 }, LL = { 4, 0, -4 }, KL = { -8, 0, 0 }, off = { 0, -0.08, 0 } } },
})
bi("sk_iai", 1.05, { two = true, cancel = 0.72, fade = 0.14, moves = { { 0.42, 0.52, 20 } }, hits = { { 0.42, 0.58, arc = 260, rm = 1.5, mv = 2.8, stag = 2.4 } } },
	swing({ t0 = 0.42, t1 = 0.5, dur = 1.05, y = { 128, -118 }, p = { 34, 86 }, tw = -90, st = "curve", lean = 24, drop = 1.1 }))
bi("sk_orbs", 1.2, { cancel = 0.86, fade = 0.18 }, {
	{ 0.36, "o", { AR = { 170, -14, 10 }, FR = { 20, 0, 0 }, HR = { 60, 0, 0 }, AL = { 90, 30, -30 }, FL = { 30, 0, 0 }, S = { 14, -20, 0 }, H = { -14, 10, 0 }, off = { 0, 0.1, 0.1 } } },
	{ 0.5, "x", { AR = { 100, 10, 0 }, FR = { 8, 0, 0 }, HR = { 40, 0, 0 }, AL = { 20, 0, -40 }, FL = { 40, 0, 0 }, S = { -18, 20, 0 }, H = { 8, -16, 0 }, off = { 0, -0.4, -0.3 } } },
	{ 1.2, "s", { AR = stances.staff.AR, FR = stances.staff.FR, HR = stances.staff.HR, AL = stances.staff.AL, FL = stances.staff.FL, S = { -2, 0, 0 }, H = { 0, 0, 0 }, off = { 0, -0.08, 0 } } },
})

local function limp(t: number, drop: number): any
	return { t, "s", { S = { -4, 0, 0 }, H = { 0, 0, 0 }, P = { 0, 0, 0 }, off = { 0, drop, 0 } } }
end

bi("roll", 0.56, { cancel = 0.44, fade = 0.05 }, {
	{ 0.0, "l", { P = { 0, 0, 0 }, off = { 0, -0.4, 0 } } },
	{ 0.12, "o", { P = { -60, 0, 0 }, S = { -50, 0, 0 }, H = { -40, 0, 0 }, AR = { 80, 10, 20 }, FR = { 90, 0, 0 }, AL = { 80, -10, -20 }, FL = { 90, 0, 0 }, LR = { 95, 0, 6 }, KR = { -120, 0, 0 }, LL = { 105, 0, -6 }, KL = { -125, 0, 0 }, off = { 0, -1.35, 0 } } },
	{ 0.42, "l", { P = { -330, 0, 0 }, S = { -56, 0, 0 }, H = { -40, 0, 0 }, AR = { 80, 10, 20 }, AL = { 80, -10, -20 }, LR = { 100, 0, 6 }, KR = { -120, 0, 0 }, LL = { 100, 0, -6 }, KL = { -120, 0, 0 }, off = { 0, -1.3, 0 } } },
	{ 0.56, "o", { P = { -360, 0, 0 }, S = { -14, 0, 0 }, H = { 6, 0, 0 }, AR = { 20, -10, 14 }, FR = { 40, 0, 0 }, AL = { 20, 10, -14 }, FL = { 40, 0, 0 }, LR = { -20, 0, 6 }, KR = { -40, 0, 0 }, LL = { 50, 0, -6 }, KL = { -60, 0, 0 }, off = { 0, -0.5, 0 } } },
})
bi("backstep", 0.46, { cancel = 0.34, fade = 0.04 }, {
	{ 0.1, "o", { S = { -22, 0, 0 }, H = { 14, 0, 0 }, LR = { 40, 0, 6 }, KR = { -60, 0, 0 }, LL = { 60, 0, -6 }, KL = { -50, 0, 0 }, AL = { 30, 30, -50 }, FL = { 30, 0, 0 }, off = { 0, -0.1, 0.1 } } },
	{ 0.3, "s", { S = { -30, 0, 0 }, LR = { -30, 0, 6 }, KR = { -40, 0, 0 }, LL = { 50, 0, -6 }, KL = { -60, 0, 0 }, off = { 0, -0.6, 0.1 } } },
	{ 0.46, "s", { S = { -6, 0, 0 }, H = { 0, 0, 0 }, LR = { 0, 0, 4 }, KR = { -8, 0, 0 }, LL = { 6, 0, -4 }, KL = { -10, 0, 0 }, off = { 0, -0.1, 0 } } },
})
bi("guard", 1, { loop = true, fade = 0.07 }, {
	{ 0, "l", { AR = { 74, 34, 0 }, FR = { 64, -40, 0 }, HR = { -6, 40, 0 }, AL = { 66, -22, 0 }, FL = { 70, 30, 0 }, S = { -8, 14, 0 }, H = { 4, -12, 0 } } },
	{ 1, "l", { AR = { 74, 34, 0 }, FR = { 64, -40, 0 }, HR = { -6, 40, 0 }, AL = { 66, -22, 0 }, FL = { 70, 30, 0 }, S = { -8, 14, 0 }, H = { 4, -12, 0 } } },
})
bi("parry", 0.42, { cancel = 0.12, fade = 0.02 }, {
	{ 0.05, "x", { AR = { 100, -20, 0 }, FR = { 40, -40, 0 }, HR = { -20, 30, 0 }, AL = { 70, -30, 0 }, FL = { 50, 20, 0 }, S = { 6, -18, 0 }, H = { 0, 14, 0 }, off = { 0, 0.05, 0.2 } } },
	{ 0.42, "s", { AR = { 74, 34, 0 }, FR = { 64, -40, 0 }, HR = { -6, 40, 0 }, AL = { 66, -22, 0 }, FL = { 70, 30, 0 }, S = { -8, 14, 0 }, H = { 4, -12, 0 }, off = { 0, 0, 0 } } },
})
bi("blocked", 0.36, { cancel = 0.2, fade = 0.02 }, {
	{ 0.06, "x", { AR = { 50, 40, 0 }, FR = { 100, -40, 0 }, S = { 16, 10, 0 }, H = { -10, 0, 0 }, off = { 0, -0.2, 0.4 } } },
	{ 0.36, "s", { AR = { 74, 34, 0 }, FR = { 64, -40, 0 }, S = { -8, 14, 0 }, H = { 4, -12, 0 }, off = { 0, 0, 0 } } },
})
bi("hurt", 0.5, { cancel = 0.36, fade = 0.02 }, {
	{ 0.07, "x", { S = { 24, 16, 6 }, H = { 18, 10, 0 }, AR = { -20, -20, 30 }, FR = { 50, 0, 0 }, AL = { -10, 20, -40 }, FL = { 50, 0, 0 }, LR = { -26, 0, 6 }, KR = { -30, 0, 0 }, LL = { 20, 0, -6 }, KL = { -16, 0, 0 }, off = { 0, -0.3, 0.4 } } },
	{ 0.5, "s", { S = { -4, 0, 0 }, H = { 0, 0, 0 }, LR = { 0, 0, 4 }, KR = { -8, 0, 0 }, LL = { 4, 0, -4 }, KL = { -10, 0, 0 }, off = { 0, -0.1, 0 } } },
})
bi("knock", 1.5, { cancel = 1.3, fade = 0.03, moves = { { 0, 0.4, -12 } } }, {
	{ 0.12, "o", { P = { 40, 0, 0 }, S = { 20, 0, 0 }, H = { 20, 0, 0 }, AR = { 60, -30, 50 }, AL = { 60, 30, -50 }, LR = { 50, 0, 10 }, KR = { -30, 0, 0 }, LL = { 60, 0, -10 }, KL = { -40, 0, 0 }, off = { 0, -0.6, 0.4 } } },
	{ 0.42, "i", { P = { 88, 0, 0 }, S = { 0, 0, 0 }, H = { -10, 0, 0 }, AR = { 20, 0, 60 }, FR = { 20, 0, 0 }, AL = { 20, 0, -60 }, FL = { 20, 0, 0 }, LR = { 10, 0, 10 }, KR = { -20, 0, 0 }, LL = { 26, 0, -10 }, KL = { -40, 0, 0 }, off = { 0, -2.45, 0.6 } } },
	{ 0.86, "l", { P = { 88, 0, 0 }, off = { 0, -2.45, 0.6 } } },
	{ 1.2, "s", { P = { 10, 0, 0 }, S = { -40, 0, 0 }, H = { 10, 0, 0 }, AR = { 10, 0, 20 }, AL = { 40, 0, -20 }, LR = { 80, 0, 6 }, KR = { -100, 0, 0 }, LL = { 10, 0, -6 }, KL = { -110, 0, 0 }, off = { 0, -1.4, 0 } } },
	{ 1.5, "s", { P = { 0, 0, 0 }, S = { -4, 0, 0 }, H = { 0, 0, 0 }, LR = { 0, 0, 4 }, KR = { -8, 0, 0 }, LL = { 4, 0, -4 }, KL = { -10, 0, 0 }, off = { 0, -0.1, 0 } } },
})
bi("broken", 2.4, { cancel = 2.2, fade = 0.06 }, {
	{ 0.2, "o", { S = { 22, 0, 0 }, H = { 16, 0, 0 }, AR = { -10, 0, 40 }, FR = { 20, 0, 0 }, AL = { -10, 0, -40 }, FL = { 20, 0, 0 }, off = { 0, -0.2, 0.3 } } },
	{ 0.6, "s", { S = { -38, 0, 0 }, H = { -26, 0, 0 }, AR = { 34, 0, 14 }, FR = { 14, 0, 0 }, AL = { 34, 0, -14 }, FL = { 14, 0, 0 }, LR = { 74, 0, 8 }, KR = { -92, 0, 0 }, LL = { -6, 0, -8 }, KL = { -100, 0, 0 }, off = { 0, -1.45, 0 } } },
	{ 1.9, "s", { S = { -44, 0, 0 }, H = { -30, 0, 0 }, off = { 0, -1.5, 0 } } },
	limp(2.4, -0.1),
})
bi("death", 2.2, { fade = 0.08 }, {
	{ 0.24, "o", { S = { 18, 10, 0 }, H = { 20, 0, 0 }, AR = { -20, 0, 40 }, FR = { 20, 0, 0 }, AL = { -20, 0, -40 }, FL = { 20, 0, 0 }, off = { 0, -0.2, 0.2 } } },
	{ 0.8, "i", { P = { 0, 0, 0 }, S = { -20, 0, 0 }, H = { -30, 0, 0 }, AR = { 14, 0, 14 }, AL = { 14, 0, -14 }, LR = { 4, 0, 6 }, KR = { -96, 0, 0 }, TR = { -40, 0, 0 }, LL = { 8, 0, -6 }, KL = { -100, 0, 0 }, TL = { -40, 0, 0 }, off = { 0, -1.5, 0 } } },
	{ 1.15, "s", { S = { -26, 0, 0 }, H = { -36, 0, 0 }, off = { 0, -1.52, 0 } } },
	{ 1.6, "i", { P = { -84, 14, 0 }, S = { -6, 0, 0 }, H = { 10, 40, 0 }, AR = { 60, 0, 40 }, FR = { 30, 0, 0 }, AL = { 100, 0, -30 }, FL = { 40, 0, 0 }, LR = { 0, 0, 8 }, KR = { -10, 0, 0 }, LL = { 6, 0, -8 }, KL = { -20, 0, 0 }, off = { 0, -2.45, -0.6 } } },
	{ 2.2, "l", { P = { -84, 14, 0 }, off = { 0, -2.5, -0.6 } } },
})
bi("drink", 1.05, { cancel = 0.86, fade = 0.12 }, {
	{ 0.3, "o", { AL = { 96, -34, 0 }, FL = { 124, 0, 0 }, HL = { 30, 0, 0 }, S = { 8, 6, 0 }, H = { 22, 0, 0 } } },
	{ 0.7, "s", { AL = { 108, -30, 0 }, FL = { 128, 0, 0 }, HL = { 50, 0, 0 }, S = { 12, 6, 0 }, H = { 30, 0, 0 } } },
	{ 1.05, "s", { AL = { 20, 10, -14 }, FL = { 46, 0, 0 }, HL = { 0, 0, 0 }, S = { -2, 0, 0 }, H = { 0, 0, 0 } } },
})
bi("rest", 2, { loop = true, fade = 0.45 }, {
	{ 0, "s", { S = { -24, 0, 0 }, H = { -22, 0, 0 }, AR = { 52, -6, 6 }, FR = { 34, 0, 0 }, HR = { -80, 0, 0 }, AL = { 40, 10, -8 }, FL = { 60, 0, 0 }, LR = { 84, 0, 8 }, KR = { -88, 0, 0 }, TR = { 4, 0, 0 }, LL = { -4, 0, -6 }, KL = { -92, 0, 0 }, TL = { -50, 0, 0 }, off = { 0, -1.42, 0 } } },
	{ 1, "s", { S = { -27, 0, 0 }, H = { -24, 0, 0 }, off = { 0, -1.46, 0 } } },
	{ 2, "s", { S = { -24, 0, 0 }, H = { -22, 0, 0 }, off = { 0, -1.42, 0 } } },
})
bi("cast", 0.78, { cancel = 0.5, fade = 0.12 }, {
	{ 0.28, "o", { AL = { 60, 60, -20 }, FL = { 90, 0, 0 }, S = { 4, 24, 0 }, H = { 0, -20, 0 }, off = { 0, -0.1, 0.1 } } },
	{ 0.38, "x", { AL = { 96, -4, 0 }, FL = { 4, 0, 0 }, HL = { 60, 0, 0 }, S = { -10, -26, 0 }, H = { 4, 22, 0 }, off = { 0, -0.3, -0.2 } } },
	{ 0.78, "s", { AL = { 20, 10, -14 }, FL = { 46, 0, 0 }, HL = { 0, 0, 0 }, S = { -2, 0, 0 }, H = { 0, 0, 0 }, off = { 0, -0.08, 0 } } },
})
bi("toll", 1.7, { cancel = 1.35, fade = 0.2, hits = { { 0.72, 0.9, arc = 360, rm = 1, mv = 4.2, stag = 6, ring = 1 } } }, {
	{ 0.5, "o", { AR = { 178, -10, 14 }, FR = { 14, 0, 0 }, HR = { -60, 0, 0 }, AL = { 178, 10, -14 }, FL = { 14, 0, 0 }, S = { 18, 0, 0 }, H = { 24, 0, 0 }, LR = { 0, 0, 6 }, KR = { -4, 0, 0 }, LL = { 4, 0, -6 }, KL = { -6, 0, 0 }, off = { 0, 0.5, 0 } } },
	{ 0.62, "l", { off = { 0, 0.6, 0 } } },
	{ 0.74, "i", { AR = { 40, 0, 10 }, FR = { 10, 0, 0 }, AL = { 40, 0, -10 }, FL = { 10, 0, 0 }, S = { -46, 0, 0 }, H = { 20, 0, 0 }, LR = { 70, 0, 12 }, KR = { -90, 0, 0 }, LL = { -4, 0, -12 }, KL = { -90, 0, 0 }, off = { 0, -1.45, 0 } } },
	{ 1.2, "l", { off = { 0, -1.45, 0 } } },
	{ 1.7, "s", { AR = { 14, -14, 14 }, FR = { 42, 0, 0 }, HR = { -22, 0, 0 }, AL = { 22, 18, -16 }, FL = { 58, 0, 0 }, S = { -2, 0, 0 }, H = { 0, 0, 0 }, LR = { 0, 0, 4 }, KR = { -6, 0, 0 }, LL = { 4, 0, -4 }, KL = { -8, 0, 0 }, off = { 0, -0.08, 0 } } },
})
bi("gesture", 0.8, { cancel = 0.5, fade = 0.14 }, {
	{ 0.3, "o", { AR = { 78, 10, 0 }, FR = { 20, 0, 0 }, HR = { 0, 0, 0 }, S = { -12, 10, 0 }, H = { 4, -8, 0 } } },
	{ 0.8, "s", { AR = { 14, -14, 14 }, FR = { 42, 0, 0 }, HR = { -22, 0, 0 }, S = { -2, 0, 0 }, H = { 0, 0, 0 } } },
})
bi("ride", 1, { loop = true, fade = 0.15 }, {
	{ 0, "l", { S = { -14, 0, 0 }, H = { 8, 0, 0 }, AL = { 46, -14, -4 }, FL = { 30, 0, 0 }, LR = { 62, 0, 34 }, KR = { -70, 0, 0 }, TR = { 10, 0, 0 }, LL = { 62, 0, -34 }, KL = { -70, 0, 0 }, TL = { 10, 0, 0 }, off = { 0, 0, 0 } } },
	{ 1, "l", { S = { -14, 0, 0 }, H = { 8, 0, 0 }, AL = { 46, -14, -4 }, FL = { 30, 0, 0 }, LR = { 62, 0, 34 }, KR = { -70, 0, 0 }, TR = { 10, 0, 0 }, LL = { 62, 0, -34 }, KL = { -70, 0, 0 }, TL = { 10, 0, 0 }, off = { 0, 0, 0 } } },
})
bi("rideslash", 0.7, { cancel = 0.42, fade = 0.08, hits = { { 0.18, 0.34, arc = 200, rm = 1.35, mv = 1.2, stag = 1.3 } } }, {
	{ 0.15, "o", { AR = { 100, -120, 0 }, FR = { 50, 90, 0 }, HR = { -40, 0, 0 }, S = { -6, -40, 0 } } },
	{ 0.3, "x", { AR = { 50, 30, 10 }, FR = { 6, 90, 0 }, HR = { -80, 0, 0 }, S = { -24, 26, 10 } } },
	{ 0.7, "s", { AR = { 14, -14, 14 }, FR = { 42, 0, 0 }, HR = { -22, 0, 0 }, S = { -14, 0, 0 } } },
})

-- Ennemis ----------------------------------------------------------------------------------------
bi("e_lunge", 1.0, { moves = { { 0.3, 0.52, 13 } }, hits = { { 0.34, 0.54, arc = 100, mv = 1.2 } } }, swing({ t0 = 0.34, t1 = 0.48, dur = 1.0, y = { -40, 30 }, p = { 180, 40 }, tw = 0, st = "sword", lean = 34, drop = 0.7 }))
bi("e_leap", 1.4, { leap = true, two = true, air = 9, moves = { { 0.3, 0.72, 24 } }, hits = { { 0.7, 0.84, arc = 360, rm = 1.15, mv = 1.7, ring = 1 } } }, {
	{ 0.28, "o", { AR = { -20, -20, 20 }, FR = { 60, 0, 0 }, S = { -30, 0, 0 }, H = { 20, 0, 0 }, LR = { 60, 0, 8 }, KR = { -100, 0, 0 }, LL = { 60, 0, -8 }, KL = { -100, 0, 0 }, off = { 0, -1.3, 0 } } },
	{ 0.5, "o", { AR = { 205, 0, 0 }, FR = { 50, 0, 0 }, HR = { 0, 0, 0 }, S = { 18, 0, 0 }, H = { 0, 0, 0 }, LR = { 60, 0, 8 }, KR = { -90, 0, 0 }, LL = { 20, 0, -8 }, KL = { -70, 0, 0 }, off = { 0, 0, 0 } } },
	{ 0.72, "i", { AR = { 20, 0, 0 }, FR = { 6, 0, 0 }, HR = { -76, 0, 0 }, S = { -48, 0, 0 }, H = { 30, 0, 0 }, LR = { -20, 0, 14 }, KR = { -50, 0, 0 }, LL = { 60, 0, -14 }, KL = { -80, 0, 0 }, off = { 0, -1.2, -0.3 } } },
	{ 1, "o", { S = { -50, 0, 0 }, off = { 0, -1.25, -0.3 } } },
	{ 1.4, "s", { AR = two.AR, FR = two.FR, HR = two.HR, S = { -2, 0, 0 }, H = { 0, 0, 0 }, LR = { 0, 0, 4 }, KR = { -6, 0, 0 }, LL = { 4, 0, -4 }, KL = { -8, 0, 0 }, off = { 0, -0.08, 0 } } },
})
bi("e_shoot", 1.1, { hits = {} }, {
	{ 0.3, "o", { AR = { 88, 24, 0 }, FR = { 40, 0, 0 }, HR = { -40, 0, 0 }, AL = { 84, -24, 0 }, FL = { 30, 0, 0 }, S = { 0, -18, 0 }, H = { 0, 16, 0 } } },
	{ 0.52, "l", { AR = { 88, 24, 0 } } },
	{ 0.58, "x", { AR = { 104, 24, 0 }, S = { 8, -20, 0 } } },
	{ 1.1, "s", { AR = stances.none.AR, FR = stances.none.FR, HR = stances.none.HR, AL = stances.none.AL, FL = stances.none.FL, S = { 0, 0, 0 }, H = { 0, 0, 0 } } },
})
bi("e_cast", 1.4, { hits = {} }, {
	{ 0.5, "o", { AR = { 150, -20, 20 }, FR = { 30, 0, 0 }, HR = { 50, 0, 0 }, AL = { 150, 20, -20 }, FL = { 30, 0, 0 }, S = { 16, 0, 0 }, H = { 16, 0, 0 }, off = { 0, 0.4, 0 } } },
	{ 0.66, "x", { AR = { 90, 10, 0 }, FR = { 6, 0, 0 }, AL = { 90, -10, 0 }, FL = { 6, 0, 0 }, S = { -18, 0, 0 }, H = { 8, 0, 0 }, off = { 0, -0.2, -0.2 } } },
	{ 1.4, "s", { AR = stances.staff.AR, FR = stances.staff.FR, HR = stances.staff.HR, AL = stances.staff.AL, FL = stances.staff.FL, S = { 0, 0, 0 }, H = { 0, 0, 0 }, off = { 0, 0, 0 } } },
})
bi("e_roar", 1.9, { fade = 0.2, hits = { { 0.75, 0.95, arc = 360, rm = 1.5, mv = 0.6, ring = 1 } } }, {
	{ 0.55, "s", { S = { -36, 0, 0 }, H = { -30, 0, 0 }, AR = { 40, 40, 0 }, FR = { 90, 0, 0 }, AL = { 40, -40, 0 }, FL = { 90, 0, 0 }, LR = { 30, 0, 14 }, KR = { -60, 0, 0 }, LL = { 30, 0, -14 }, KL = { -60, 0, 0 }, off = { 0, -0.9, 0 } } },
	{ 0.75, "b", { S = { 26, 0, 0 }, H = { 34, 0, 0 }, AR = { 30, -40, 80 }, FR = { 40, 0, 0 }, AL = { 30, 40, -80 }, FL = { 40, 0, 0 }, LR = { -10, 0, 16 }, KR = { -10, 0, 0 }, LL = { 16, 0, -16 }, KL = { -20, 0, 0 }, off = { 0, 0, 0 } } },
	{ 1.4, "l", { S = { 28, 0, 0 }, H = { 36, 0, 0 } } },
	{ 1.9, "s", { S = { 0, 0, 0 }, H = { 0, 0, 0 }, AR = two.AR, FR = two.FR, AL = two.AL, FL = two.FL, LR = { 0, 0, 4 }, KR = { -6, 0, 0 }, LL = { 4, 0, -4 }, KL = { -8, 0, 0 }, off = { 0, 0, 0 } } },
})
bi("e_kick", 0.95, { moves = { { 0.26, 0.42, 5 } }, hits = { { 0.34, 0.46, arc = 70, rm = 0.7, mv = 0.6, stag = 3 } } }, {
	{ 0.28, "o", { S = { 14, 0, 0 }, LR = { 80, 0, 0 }, KR = { -110, 0, 0 }, LL = { -4, 0, -4 }, KL = { -14, 0, 0 }, off = { 0, -0.1, 0.2 } } },
	{ 0.4, "x", { S = { 20, 0, 0 }, LR = { 92, 0, 0 }, KR = { -4, 0, 0 }, LL = { -16, 0, -4 }, off = { 0, -0.1, -0.3 } } },
	{ 0.95, "s", { S = { 0, 0, 0 }, LR = { 0, 0, 4 }, KR = { -6, 0, 0 }, LL = { 4, 0, -4 }, KL = { -8, 0, 0 }, off = { 0, 0, 0 } } },
})
bi("e_spin2", 1.5, { two = true, fade = 0.16, moves = { { 0.4, 1.0, 14 } }, hits = { { 0.4, 0.66, arc = 360, mv = 1 }, { 0.72, 1.0, arc = 360, mv = 1.2 } } }, spinKeys("scythe", 0.36, 1.02, 1.5, 2))
bi("e_combo3", 1.9, {
	moves = { { 0.24, 0.42, 4 }, { 0.62, 0.8, 4 }, { 1.05, 1.24, 6 } },
	hits = { { 0.34, 0.46, arc = 160 }, { 0.72, 0.84, arc = 160 }, { 1.18, 1.32, arc = 110, mv = 1.4, stag = 1.5 } },
}, (function()
	local a = swing({ t0 = 0.34, t1 = 0.44, dur = 0.6, y = { -104, 74 }, p = { 78, 74 }, st = "sword" })
	local b = swing({ t0 = 0.36, t1 = 0.46, dur = 0.6, y = { 96, -78 }, p = { 82, 84 }, tw = -90, st = "sword", bend = { 74, 8 }, foot = -1 })
	local c = swing({ t0 = 0.42, t1 = 0.54, dur = 1.14, y = { -26, 26 }, p = { 196, 34 }, tw = 0, st = "sword", body = 0.8, lean = 28, drop = 0.7 })
	local keys = { a[1], a[2], a[3] }
	for i = 1, 3 do
		b[i][1] += 0.36
		table.insert(keys, b[i])
	end
	for i = 1, 5 do
		c[i][1] += 0.76
		table.insert(keys, c[i])
	end
	return keys
end)())

-- Bêtes (loups, cerf, cloportes, monture) --------------------------------------------------------
local Q = Skeleton.beast
def("q_bite", Q, 0.9, { moves = { { 0.26, 0.44, 9 } }, hits = { { 0.3, 0.46, arc = 90 } } }, {
	{ 0.24, "o", { P = { 0, 0, 0 }, S = { 0, 0, 0 }, N = { 26, 0, 0 }, H = { -20, 0, 0 }, J = { -4, 0, 0 }, AR = { -20, 0, 0 }, FR = { -30, 0, 0 }, AL = { -14, 0, 0 }, FL = { -30, 0, 0 }, LR = { 30, 0, 0 }, KR = { -50, 0, 0 }, LL = { 30, 0, 0 }, KL = { -50, 0, 0 }, off = { 0, -0.5, 0.5 } } },
	{ 0.34, "x", { P = { 6, 0, 0 }, N = { -30, 0, 0 }, H = { 20, 0, 0 }, J = { -40, 0, 0 }, AR = { 50, 0, 0 }, FR = { -10, 0, 0 }, AL = { 60, 0, 0 }, FL = { -10, 0, 0 }, LR = { -40, 0, 0 }, KR = { -10, 0, 0 }, LL = { -40, 0, 0 }, KL = { -10, 0, 0 }, off = { 0, 0, -0.5 } } },
	{ 0.44, "x", { J = { 0, 0, 0 }, H = { -10, 20, 0 }, N = { -34, 10, 0 } } },
	{ 0.9, "s", { P = { 0, 0, 0 }, N = { 0, 0, 0 }, H = { 0, 0, 0 }, J = { 0, 0, 0 }, AR = { 0, 0, 0 }, FR = { 0, 0, 0 }, AL = { 0, 0, 0 }, FL = { 0, 0, 0 }, LR = { 0, 0, 0 }, KR = { 0, 0, 0 }, LL = { 0, 0, 0 }, KL = { 0, 0, 0 }, off = { 0, 0, 0 } } },
})
def("q_leap", Q, 1.2, { leap = true, air = 6, moves = { { 0.36, 0.76, 22 } }, hits = { { 0.5, 0.8, arc = 140, rm = 0.9, mv = 1.3 } } }, {
	{ 0.34, "o", { P = { -4, 0, 0 }, N = { 20, 0, 0 }, H = { -16, 0, 0 }, J = { 0, 0, 0 }, AR = { 20, 0, 0 }, FR = { -60, 0, 0 }, AL = { 20, 0, 0 }, FL = { -60, 0, 0 }, LR = { 50, 0, 0 }, KR = { -80, 0, 0 }, LL = { 50, 0, 0 }, KL = { -80, 0, 0 }, off = { 0, -1, 0.4 } } },
	{ 0.52, "o", { P = { 18, 0, 0 }, N = { -20, 0, 0 }, H = { 20, 0, 0 }, J = { -40, 0, 0 }, AR = { 80, 0, 0 }, FR = { -10, 0, 0 }, AL = { 70, 0, 0 }, FL = { -10, 0, 0 }, LR = { -70, 0, 0 }, KR = { -6, 0, 0 }, LL = { -76, 0, 0 }, KL = { -6, 0, 0 }, off = { 0, 0, 0 } } },
	{ 0.78, "i", { P = { -14, 0, 0 }, N = { -20, 0, 0 }, J = { 0, 0, 0 }, AR = { 20, 0, 0 }, FR = { -50, 0, 0 }, AL = { 30, 0, 0 }, FL = { -50, 0, 0 }, LR = { 40, 0, 0 }, KR = { -40, 0, 0 }, LL = { 50, 0, 0 }, KL = { -50, 0, 0 }, off = { 0, -0.7, 0 } } },
	{ 1.2, "s", { P = { 0, 0, 0 }, N = { 0, 0, 0 }, H = { 0, 0, 0 }, AR = { 0, 0, 0 }, FR = { 0, 0, 0 }, AL = { 0, 0, 0 }, FL = { 0, 0, 0 }, LR = { 0, 0, 0 }, KR = { 0, 0, 0 }, LL = { 0, 0, 0 }, KL = { 0, 0, 0 }, off = { 0, 0, 0 } } },
})
def("q_sweep", Q, 1.3, { moves = { { 0.4, 0.6, 7 } }, hits = { { 0.46, 0.64, arc = 200, rm = 1.1, mv = 1.2, stag = 1.6 } } }, {
	{ 0.42, "o", { S = { 0, -26, 0 }, N = { -40, -50, 0 }, H = { -10, -30, 20 }, AR = { 10, 0, 0 }, FR = { -20, 0, 0 }, AL = { 30, 0, 0 }, FL = { -50, 0, 0 }, LR = { 10, 0, 0 }, KR = { -20, 0, 0 }, LL = { -10, 0, 0 }, KL = { -10, 0, 0 }, off = { 0, -0.5, 0.2 } } },
	{ 0.6, "x", { S = { 0, 28, 0 }, N = { -44, 56, 0 }, H = { -6, 36, -20 }, AR = { 36, 0, 0 }, FR = { -50, 0, 0 }, AL = { 4, 0, 0 }, FL = { -10, 0, 0 }, off = { 0, -0.6, -0.5 } } },
	{ 1.3, "s", { S = { 0, 0, 0 }, N = { 0, 0, 0 }, H = { 0, 0, 0 }, AR = { 0, 0, 0 }, FR = { 0, 0, 0 }, AL = { 0, 0, 0 }, FL = { 0, 0, 0 }, LR = { 0, 0, 0 }, KR = { 0, 0, 0 }, LL = { 0, 0, 0 }, KL = { 0, 0, 0 }, off = { 0, 0, 0 } } },
})
def("q_stomp", Q, 1.6, { fade = 0.2, hits = { { 0.78, 0.92, arc = 360, rm = 1.2, mv = 1.5, stag = 2, ring = 1 } } }, {
	{ 0.6, "o", { P = { 38, 0, 0 }, S = { 10, 0, 0 }, N = { 10, 0, 0 }, H = { -30, 0, 0 }, AR = { 80, 0, 0 }, FR = { -100, 0, 0 }, AL = { 60, 0, 0 }, FL = { -90, 0, 0 }, LR = { -36, 0, 0 }, KR = { -10, 0, 0 }, LL = { -36, 0, 0 }, KL = { -10, 0, 0 }, off = { 0, 0.9, 0.6 } } },
	{ 0.8, "i", { P = { -8, 0, 0 }, S = { -6, 0, 0 }, N = { -30, 0, 0 }, H = { 10, 0, 0 }, AR = { 10, 0, 0 }, FR = { 0, 0, 0 }, AL = { 14, 0, 0 }, FL = { 0, 0, 0 }, LR = { 20, 0, 0 }, KR = { -20, 0, 0 }, LL = { 20, 0, 0 }, KL = { -20, 0, 0 }, off = { 0, -0.5, 0 } } },
	{ 1.6, "s", { P = { 0, 0, 0 }, S = { 0, 0, 0 }, N = { 0, 0, 0 }, H = { 0, 0, 0 }, AR = { 0, 0, 0 }, AL = { 0, 0, 0 }, LR = { 0, 0, 0 }, KR = { 0, 0, 0 }, LL = { 0, 0, 0 }, KL = { 0, 0, 0 }, off = { 0, 0, 0 } } },
})
def("q_charge", Q, 1.8, { through = true, moves = { { 0.5, 1.3, 46 } }, hits = { { 0.5, 1.3, arc = 120, rm = 0.85, mv = 1.5, stag = 3 } } }, (function()
	local keys: { any } = { { 0.45, "o", { N = { -50, 0, 0 }, H = { -10, 0, 0 }, P = { 0, 0, 0 }, AR = { -20, 0, 0 }, FR = { 0, 0, 0 }, AL = { 40, 0, 0 }, FL = { -60, 0, 0 }, LR = { 10, 0, 0 }, KR = { -20, 0, 0 }, LL = { 10, 0, 0 }, KL = { -20, 0, 0 }, off = { 0, -0.4, 0.6 } } } }
	for i = 0, 5 do
		local s = if i % 2 == 0 then 1 else -1
		table.insert(keys, { 0.55 + i * 0.14, "s", { N = { -56, 0, 0 }, P = { 4 * s, 0, 0 }, AR = { 55 * s, 0, 0 }, FR = { -20 - 20 * s, 0, 0 }, AL = { 45 * s, 0, 0 }, FL = { -20 - 20 * s, 0, 0 }, LR = { -55 * s, 0, 0 }, KR = { -30, 0, 0 }, LL = { -45 * s, 0, 0 }, KL = { -30, 0, 0 }, off = { 0, 0.2 * s, 0 } } })
	end
	table.insert(keys, { 1.8, "s", { N = { 0, 0, 0 }, H = { 0, 0, 0 }, P = { 0, 0, 0 }, AR = { 0, 0, 0 }, FR = { 0, 0, 0 }, AL = { 0, 0, 0 }, FL = { 0, 0, 0 }, LR = { 0, 0, 0 }, KR = { 0, 0, 0 }, LL = { 0, 0, 0 }, KL = { 0, 0, 0 }, off = { 0, 0, 0 } } })
	return keys
end)())
def("q_roar", Q, 1.8, { fade = 0.2, hits = { { 0.7, 0.9, arc = 360, rm = 1.4, mv = 0.5, ring = 1 } } }, {
	{ 0.5, "s", { N = { -30, 0, 0 }, H = { -20, 0, 0 }, P = { -4, 0, 0 }, off = { 0, -0.5, 0.3 } } },
	{ 0.72, "b", { N = { 34, 0, 0 }, H = { 30, 0, 0 }, J = { -44, 0, 0 }, P = { 8, 0, 0 }, off = { 0, 0, 0 } } },
	{ 1.4, "l", { N = { 36, 0, 0 }, J = { -40, 0, 0 } } },
	{ 1.8, "s", { N = { 0, 0, 0 }, H = { 0, 0, 0 }, J = { 0, 0, 0 }, P = { 0, 0, 0 }, off = { 0, 0, 0 } } },
})
def("q_hurt", Q, 0.5, { cancel = 0.36, fade = 0.02 }, {
	{ 0.08, "x", { N = { 24, 20, 0 }, H = { 10, 10, 0 }, P = { 4, 6, 0 }, off = { 0, -0.3, 0.5 } } },
	{ 0.5, "s", { N = { 0, 0, 0 }, H = { 0, 0, 0 }, P = { 0, 0, 0 }, off = { 0, 0, 0 } } },
})
def("q_broken", Q, 2.4, { cancel = 2.2, fade = 0.06 }, {
	{ 0.4, "s", { N = { -40, 14, 0 }, H = { -20, 0, 0 }, P = { -6, 0, 6 }, AR = { 60, 0, 0 }, FR = { -120, 0, 0 }, AL = { 50, 0, 0 }, FL = { -110, 0, 0 }, off = { 0, -1.1, 0 } } },
	{ 2.0, "l", { N = { -46, 14, 0 }, off = { 0, -1.15, 0 } } },
	{ 2.4, "s", { N = { 0, 0, 0 }, H = { 0, 0, 0 }, P = { 0, 0, 0 }, AR = { 0, 0, 0 }, FR = { 0, 0, 0 }, AL = { 0, 0, 0 }, FL = { 0, 0, 0 }, off = { 0, 0, 0 } } },
})
def("q_death", Q, 1.6, { fade = 0.06 }, {
	{ 0.3, "o", { P = { 10, 0, 20 }, N = { 30, 0, 0 }, off = { 0, 0, 0 } } },
	{ 0.8, "i", { P = { 0, 0, 84 }, N = { -10, 20, 0 }, H = { 0, 20, 0 }, AR = { 30, 0, 0 }, AL = { 10, 0, 0 }, LR = { -20, 0, 0 }, LL = { -30, 0, 0 }, off = { 0, -1.8, 0 } } },
	{ 1.6, "l", { off = { 0, -1.9, 0 } } },
})
-- Le cloporte se met en boule : roulade offensive.
def("q_ball", Q, 1.7, { through = true, fade = 0.14, moves = { { 0.5, 1.3, 40 } }, hits = { { 0.5, 1.3, arc = 360, rm = 0.6, mv = 1.2, stag = 2 } } }, {
	{ 0.4, "o", { P = { 40, 0, 0 }, S = { -70, 0, 0 }, N = { -70, 0, 0 }, T1 = { 70, 0, 0 }, T2 = { 60, 0, 0 }, AR = { 90, 0, 0 }, FR = { -120, 0, 0 }, AL = { 90, 0, 0 }, FL = { -120, 0, 0 }, LR = { 90, 0, 0 }, KR = { -120, 0, 0 }, LL = { 90, 0, 0 }, KL = { -120, 0, 0 }, off = { 0, -0.5, 0 } } },
	{ 1.3, "l", { P = { -1040, 0, 0 }, off = { 0, -0.5, 0 } } },
	{ 1.7, "s", { P = { -1080, 0, 0 }, S = { 0, 0, 0 }, N = { 0, 0, 0 }, T1 = { 0, 0, 0 }, T2 = { 0, 0, 0 }, AR = { 0, 0, 0 }, FR = { 0, 0, 0 }, AL = { 0, 0, 0 }, FL = { 0, 0, 0 }, LR = { 0, 0, 0 }, KR = { 0, 0, 0 }, LL = { 0, 0, 0 }, KL = { 0, 0, 0 }, off = { 0, 0, 0 } } },
})

return { list = Clips, stances = stances }
