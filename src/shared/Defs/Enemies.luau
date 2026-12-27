--!nonstrict
-- Bestiaire. wind = durée réelle du télégraphe avant la première frappe ; rate = vitesse après la frappe.
local P = require(script.Parent.Parent.Rig.Palette)
local rgb = Color3.fromRGB
local M = Enum.Material

export type Proj = { kind: string, n: number, spread: number, speed: number, dmg: number, life: number, r: number, homing: number?, gap: number?, up: number? }
export type Aoe = { kind: string, n: number, r: number, delay: number, spread: number, dmg: number, gap: number?, linger: number? }
export type Attack = {
	clip: string, wind: number, rate: number?, min: number?, max: number, w: number?, cd: number?, dmg: number?, p2: boolean?, p1: boolean?,
	proj: Proj?, aoe: Aoe?, at: number?, status: { kind: string, amt: number }?, noparry: boolean?, ring: number?, chain: string?, id: string?, tele: boolean?,
}
export type Boss = { title: { string }, phase2: number, p2Name: { string }?, arena: number, weapon: string?, charm: string?, armor: string?, region: string, line: { string }? }
export type Enemy = {
	name: { string }, rig: string, look: { [string]: any }, scale: number, weapon: string?, cls: string, hp: number, dmg: number, stance: number,
	speed: number, run: number, r: number, h: number, reach: number, aggro: number, echo: number, pause: { number }, strafe: number,
	attacks: { Attack }, resist: { [string]: number }?, boss: Boss?, lore: { string }, region: string, float: number?, heavy: boolean?,
}

local E: { [string]: Enemy } = {}

E.noye = {
	name = { "Noyé", "Drowned" }, region = "lin", lore = { "La marée l'a rendu. Elle a gardé le reste.", "The tide gave him back. It kept the rest." },
	rig = "biped", scale = 1, weapon = "crochet", cls = "sword", look = { helm = "weed", head = "hood", cloth = rgb(74, 92, 92), metal = rgb(92, 98, 92), trim = rgb(110, 92, 70), mm = M.CorrodedMetal, glow = P.teal, pauldron = false, bulk = 0.9 },
	hp = 260, dmg = 46, stance = 26, speed = 6, run = 11, r = 1.6, h = 6, reach = 6.6, aggro = 46, echo = 38, pause = { 0.9, 1.9 }, strafe = 0.3,
	attacks = {
		{ clip = "sword_l1", wind = 0.62, max = 7.5, w = 3 },
		{ clip = "sword_l2", wind = 0.56, max = 7.5, w = 2 },
		{ clip = "e_lunge", wind = 0.8, min = 6, max = 15, w = 2, cd = 4 },
	},
}
E.guetteur = {
	name = { "Guetteur", "Sentry" }, region = "lin", lore = { "Il garde une porte dont personne ne se souvient.", "He guards a gate no one remembers." },
	rig = "biped", scale = 1.08, weapon = "guet", cls = "sword", look = { helm = "eyes", head = "helm", cloth = rgb(104, 60, 56), metal = P.iron, trim = P.bronze, shield = P.iron, glow = P.coral },
	hp = 400, dmg = 60, stance = 46, speed = 7, run = 13, r = 1.7, h = 6.4, reach = 7.4, aggro = 52, echo = 74, pause = { 0.8, 1.7 }, strafe = 0.8,
	attacks = {
		{ clip = "sword_l1", wind = 0.5, max = 8, w = 3, chain = "sword_l2" },
		{ clip = "sword_l2", id = "sword_l2", wind = 0.32, max = 9, w = 1 },
		{ clip = "sword_l3", wind = 0.74, max = 9, w = 2 },
		{ clip = "e_kick", wind = 0.42, max = 5, w = 1, cd = 5 },
	},
	resist = { bleed = 0.2 },
}
E.arbaletrier = {
	name = { "Arbalétrier", "Crossbowman" }, region = "lin", lore = { "Son dernier ordre était d'attendre.", "His last order was to wait." },
	rig = "biped", scale = 1, weapon = "arbalete", cls = "none", look = { head = "helm", cloth = rgb(86, 78, 62), metal = rgb(88, 84, 80), trim = P.wood, glow = P.coral, pauldron = false },
	hp = 210, dmg = 44, stance = 22, speed = 6, run = 11, r = 1.6, h = 6, reach = 6, aggro = 84, echo = 62, pause = { 1.4, 2.4 }, strafe = 0.7,
	attacks = {
		{ clip = "e_shoot", wind = 1.0, at = 0.55, min = 10, max = 80, w = 4, proj = { kind = "bolt", n = 1, spread = 0, speed = 105, dmg = 1, life = 1.2, r = 1.3 } },
		{ clip = "e_kick", wind = 0.5, max = 6, w = 2 },
	},
}
E.loup = {
	name = { "Chien de grève", "Strand Hound" }, region = "lin", lore = { "Le sel lui a rongé la voix.", "Salt has eaten its voice." },
	rig = "beast", scale = 0.82, cls = "beast", look = { fur = rgb(104, 104, 112), mane = rgb(70, 74, 90), glow = P.coral },
	hp = 170, dmg = 42, stance = 18, speed = 11, run = 27, r = 1.8, h = 4, reach = 6, aggro = 66, echo = 46, pause = { 0.5, 1.3 }, strafe = 1,
	attacks = { { clip = "q_bite", wind = 0.46, max = 9, w = 3 }, { clip = "q_leap", wind = 0.62, min = 9, max = 24, w = 3, cd = 3 } },
}
E.cloporte = {
	name = { "Cloporte d'encre", "Ink Woodlouse" }, region = "encre", lore = { "Il lit les morts en les mangeant.", "It reads the dead by eating them." },
	rig = "beast", scale = 1.15, cls = "beast", look = { kind = "bug", fur = rgb(52, 44, 78), glow = P.violet },
	hp = 520, dmg = 72, stance = 40, speed = 8, run = 15, r = 2.4, h = 4, reach = 6.5, aggro = 50, echo = 118, pause = { 0.9, 1.8 }, strafe = 0.4,
	attacks = { { clip = "q_bite", wind = 0.56, max = 9, w = 3 }, { clip = "q_ball", wind = 0.95, min = 10, max = 42, w = 3, cd = 5, noparry = true } },
	resist = { slash = 0.1 },
}
E.chantre = {
	name = { "Chantre noyé", "Sunken Cantor" }, region = "encre", lore = { "Il chante juste. C'est le pire.", "He sings in tune. That is the worst of it." },
	rig = "biped", scale = 1.05, weapon = "chantre", cls = "staff", look = { head = "mask", cloth = rgb(48, 36, 76), metal = rgb(70, 58, 98), trim = P.bone, glow = P.violet, skirtLen = 1.8, pauldron = false, mm = M.Fabric, cape = rgb(36, 28, 60) },
	hp = 400, dmg = 70, stance = 26, speed = 6, run = 10, r = 1.6, h = 6.2, reach = 7, aggro = 78, echo = 156, pause = { 1.2, 2.2 }, strafe = 0.7,
	attacks = {
		{ clip = "e_cast", wind = 1.05, at = 0.62, min = 8, max = 75, w = 4, proj = { kind = "note", n = 3, spread = 40, speed = 44, dmg = 0.75, life = 2.6, r = 1.5, homing = 1.7 } },
		{ clip = "e_cast", id = "pool", wind = 1.2, at = 0.62, max = 60, w = 2, cd = 7, noparry = true, aoe = { kind = "ink", n = 3, r = 7, delay = 1.05, spread = 11, dmg = 0.9 } },
		{ clip = "staff_l1", wind = 0.5, max = 7, w = 2 },
	},
}
E.lancier = {
	name = { "Lancier des roseaux", "Reed Lancer" }, region = "encre", lore = { "La vase lui arrive au cou. Il n'a pas bougé.", "The mud is up to his neck. He has not moved." },
	rig = "biped", scale = 1.1, weapon = "phare", cls = "spear", look = { head = "hood", cloth = rgb(58, 74, 66), metal = rgb(80, 88, 92), trim = P.bronzeDark, glow = P.violet, mm = M.CorrodedMetal },
	hp = 580, dmg = 82, stance = 44, speed = 7, run = 13, r = 1.7, h = 6.6, reach = 9, aggro = 54, echo = 140, pause = { 0.8, 1.7 }, strafe = 0.7,
	attacks = {
		{ clip = "spear_l1", wind = 0.56, max = 11, w = 3, chain = "spear_l2" },
		{ clip = "spear_l2", id = "spear_l2", wind = 0.3, max = 12, w = 1 },
		{ clip = "spear_l3", wind = 0.68, max = 9, w = 2 },
		{ clip = "spear_h1", wind = 0.95, min = 9, max = 19, w = 2, cd = 5 },
	},
}
E.cendreux = {
	name = { "Cendreux", "Cinderling" }, region = "braise", lore = { "Né d'une étincelle mal éteinte.", "Born of a spark badly put out." },
	rig = "biped", scale = 0.94, weapon = "griffes", cls = "twin", look = { head = "skull", skin = rgb(64, 52, 52), cloth = rgb(46, 36, 38), metal = rgb(58, 46, 46), trim = P.ember, glow = P.ember, mm = M.Basalt, pauldron = false, bulk = 0.86 },
	hp = 520, dmg = 78, stance = 28, speed = 11, run = 21, r = 1.5, h = 5.6, reach = 6, aggro = 58, echo = 205, pause = { 0.4, 1.1 }, strafe = 1,
	attacks = {
		{ clip = "twin_l1", wind = 0.36, max = 7, w = 3, chain = "twin_l2" },
		{ clip = "twin_l2", id = "twin_l2", wind = 0.22, max = 8, w = 1, chain = "twin_l4" },
		{ clip = "twin_l4", id = "twin_l4", wind = 0.36, max = 8, w = 1, status = { kind = "burn", amt = 26 } },
		{ clip = "twin_run", wind = 0.5, min = 8, max = 18, w = 3, cd = 3 },
	},
}
E.braisier = {
	name = { "Porteur de braise", "Emberbearer" }, region = "braise", heavy = true, lore = { "Il transporte le feu là où personne ne l'a demandé.", "He carries fire where no one asked for it." },
	rig = "biped", scale = 1.55, weapon = "battant", cls = "hammer", look = { head = "helm", cloth = rgb(56, 42, 40), metal = rgb(54, 48, 52), trim = P.ember, glow = P.ember, core = true, bulk = 1.25, pauldron = 1.3, back = "pipes" },
	hp = 1100, dmg = 128, stance = 90, speed = 6, run = 11, r = 2.6, h = 9.2, reach = 12, aggro = 58, echo = 420, pause = { 1.1, 2 }, strafe = 0.3,
	attacks = {
		{ clip = "hammer_l1", wind = 0.85, max = 14, w = 3, chain = "hammer_l2" },
		{ clip = "hammer_l2", id = "hammer_l2", wind = 0.56, max = 15, w = 1 },
		{ clip = "hammer_h1", wind = 1.2, max = 14, w = 2, noparry = true, status = { kind = "burn", amt = 34 } },
		{ clip = "e_leap", wind = 1.15, min = 14, max = 34, w = 2, cd = 7, noparry = true, ring = 18 },
	},
}
E.sentinelle = {
	name = { "Sentinelle givrée", "Rime Sentinel" }, region = "givre", lore = { "Il est mort debout. Le froid a fait le reste.", "He died standing. The cold did the rest." },
	rig = "biped", scale = 1.24, weapon = "ancre", cls = "great", look = { helm = "antler", head = "helm", cloth = rgb(150, 170, 192), metal = rgb(128, 150, 176), trim = P.frost, glow = P.frost, cape = rgb(200, 214, 230), back = "shards" },
	hp = 1050, dmg = 124, stance = 70, speed = 7, run = 13, r = 2, h = 7.4, reach = 10.6, aggro = 56, echo = 380, pause = { 0.8, 1.7 }, strafe = 0.6,
	attacks = {
		{ clip = "great_l1", wind = 0.68, max = 12, w = 3, chain = "great_l2", status = { kind = "frost", amt = 22 } },
		{ clip = "great_l2", id = "great_l2", wind = 0.44, max = 13, w = 1, status = { kind = "frost", amt = 22 } },
		{ clip = "great_h1", wind = 1.0, max = 13, w = 2, status = { kind = "frost", amt = 34 } },
		{ clip = "great_run", wind = 0.66, min = 11, max = 24, w = 2, cd = 5 },
	},
}
E.loupblanc = {
	name = { "Loup des deux hivers", "Twin-Winter Wolf" }, region = "givre", lore = { "Il chasse à deux, mais il est seul.", "It hunts in pairs, though it is alone." },
	rig = "beast", scale = 1.12, cls = "beast", look = { fur = rgb(206, 218, 232), mane = rgb(160, 184, 212), glow = P.frost, spikes = P.frost },
	hp = 600, dmg = 96, stance = 34, speed = 12, run = 30, r = 2.2, h = 5, reach = 7.4, aggro = 70, echo = 260, pause = { 0.4, 1.1 }, strafe = 1,
	attacks = { { clip = "q_bite", wind = 0.42, max = 10, w = 3, status = { kind = "frost", amt = 20 } }, { clip = "q_leap", wind = 0.56, min = 9, max = 28, w = 3, cd = 3, status = { kind = "frost", amt = 26 } } },
}
E.clochard = {
	name = { "Chevalier-cloche", "Bell Knight" }, region = "cite", lore = { "Sous la cloche, il n'y a plus de tête. Seulement un écho.", "Under the bell there is no head. Only an echo." },
	rig = "biped", scale = 1.34, weapon = "ancre", cls = "great", look = { head = "bell", cloth = rgb(36, 46, 62), metal = P.ironDark, trim = P.bronze, glow = P.teal, core = true, cape = rgb(26, 58, 64), bulk = 1.12, pauldron = 1.2 },
	hp = 1350, dmg = 150, stance = 96, speed = 7, run = 13, r = 2.2, h = 8.6, reach = 11.4, aggro = 56, echo = 620, pause = { 0.7, 1.6 }, strafe = 0.5,
	attacks = {
		{ clip = "great_l1", wind = 0.62, max = 13, w = 3, chain = "great_l2" },
		{ clip = "great_l2", id = "great_l2", wind = 0.42, max = 14, w = 1, chain = "great_l3" },
		{ clip = "great_l3", id = "great_l3", wind = 0.62, max = 14, w = 1 },
		{ clip = "e_roar", wind = 1.05, max = 16, w = 1, cd = 9, noparry = true, ring = 26 },
		{ clip = "great_run", wind = 0.6, min = 12, max = 26, w = 2, cd = 5 },
	},
}
E.sonnette = {
	name = { "Enfant de chœur", "Choirling" }, region = "cite", lore = { "Il connaît toutes les heures, sauf la sienne.", "He knows every hour but his own." },
	rig = "biped", scale = 0.92, weapon = "chantre", cls = "staff", look = { head = "bell", cloth = rgb(196, 190, 176), metal = rgb(120, 118, 124), trim = P.bronze, glow = P.teal, skirtLen = 1.9, pauldron = false, bulk = 0.84, mm = M.Fabric },
	hp = 760, dmg = 110, stance = 30, speed = 8, run = 13, r = 1.5, h = 5.8, reach = 7, aggro = 80, echo = 460, pause = { 1, 2 }, strafe = 0.9,
	attacks = {
		{ clip = "e_cast", wind = 0.95, at = 0.62, min = 8, max = 80, w = 4, proj = { kind = "note", n = 4, spread = 60, speed = 52, dmg = 0.62, life = 2.6, r = 1.5, homing = 2.1 } },
		{ clip = "e_cast", id = "bells", wind = 1.1, at = 0.62, max = 70, w = 2, cd = 6, noparry = true, aoe = { kind = "bell", n = 5, r = 7, delay = 1, spread = 15, dmg = 0.8, gap = 0.14 } },
		{ clip = "staff_l2", wind = 0.46, max = 7, w = 2 },
	},
}

-- Boss --------------------------------------------------------------------------------------------
E.odrane = {
	name = { "Odrane, Veuve du Phare", "Odrane, Widow of the Light" }, region = "lin", heavy = true, lore = { "Elle a gardé la lampe allumée. La mer a gardé le reste.", "She kept the lamp lit. The sea kept the rest." },
	rig = "biped", scale = 1.75, weapon = "veuve", cls = "scythe", look = { helm = "widow", head = "crown", skin = rgb(214, 204, 198), cloth = rgb(40, 32, 52), metal = rgb(74, 60, 84), trim = P.coral, glow = P.coral, cape = rgb(34, 26, 46), skirtLen = 1.95, lantern = true, core = true },
	hp = 4200, dmg = 88, stance = 150, speed = 9, run = 19, r = 2.6, h = 10.4, reach = 15.4, aggro = 60, echo = 2600, pause = { 0.35, 1 }, strafe = 0.6,
	attacks = {
		{ clip = "scythe_l1", wind = 0.7, max = 17, w = 3, chain = "scythe_l2" },
		{ clip = "scythe_l2", id = "scythe_l2", wind = 0.46, max = 18, w = 1, chain = "scythe_l3" },
		{ clip = "scythe_l3", id = "scythe_l3", wind = 0.74, max = 18, w = 1 },
		{ clip = "e_spin2", wind = 0.92, max = 20, w = 2, cd = 7 },
		{ clip = "scythe_run", wind = 0.7, min = 16, max = 40, w = 3, cd = 5 },
		{ clip = "e_cast", id = "lamps", wind = 1.1, at = 0.62, min = 12, max = 70, w = 2, cd = 8, noparry = true, proj = { kind = "fire", n = 5, spread = 80, speed = 42, dmg = 0.7, life = 3, r = 1.8, homing = 1.4 } },
		{ clip = "e_leap", wind = 1.1, min = 14, max = 46, w = 2, cd = 9, noparry = true, ring = 26, p2 = true },
		{ clip = "e_cast", id = "beam", wind = 1.2, at = 0.62, max = 70, w = 2, cd = 9, noparry = true, p2 = true, aoe = { kind = "fire", n = 7, r = 8, delay = 1, spread = 20, dmg = 0.9, gap = 0.12 } },
	},
	resist = { bleed = 0.3, burn = 0.6 },
	boss = { title = { "Odrane, Veuve du Phare", "Odrane, Widow of the Light" }, phase2 = 0.5, arena = 62, weapon = "veuve", region = "lin", line = { "« Rallume-la… rallume-la, il arrive… »", "“Light it again… light it again, he's coming…”" } },
}
E.vieuxbois = {
	name = { "Vieux-Bois, le Cerf Noyé", "Oldwood, the Drowned Stag" }, region = "lin", heavy = true, lore = { "La forêt a coulé avec lui. Elle repousse sur son dos.", "The forest sank with him. It grows back upon him." },
	rig = "beast", scale = 2.5, cls = "beast", look = { kind = "stag", fur = rgb(84, 92, 84), mane = rgb(64, 84, 66), glow = P.teal, horns = rgb(120, 100, 78) },
	hp = 5200, dmg = 96, stance = 170, speed = 11, run = 26, r = 4.6, h = 12, reach = 17, aggro = 60, echo = 3400, pause = { 0.6, 1.4 }, strafe = 0.5,
	attacks = {
		{ clip = "q_sweep", wind = 0.86, max = 19, w = 3, noparry = false },
		{ clip = "q_stomp", wind = 1.05, max = 18, w = 2, cd = 5, noparry = true, ring = 32 },
		{ clip = "q_charge", wind = 1.0, min = 16, max = 70, w = 3, cd = 7, noparry = true },
		{ clip = "q_roar", id = "roots", wind = 1.1, at = 0.7, max = 70, w = 2, cd = 9, noparry = true, aoe = { kind = "root", n = 8, r = 6.5, delay = 1.05, spread = 24, dmg = 0.85, gap = 0.1 } },
		{ clip = "q_bite", wind = 0.6, max = 15, w = 1 },
	},
	resist = { frost = 0.2 },
	boss = { title = { "Vieux-Bois, le Cerf Noyé", "Oldwood, the Drowned Stag" }, phase2 = 0.45, arena = 70, charm = "dent", region = "lin" },
}
E.sepia = {
	name = { "Sépia, Chantre d'Encre", "Sepia, the Ink Cantor" }, region = "encre", heavy = true, lore = { "Elle a écrit la fin du monde. Il restait de la place sur la page.", "She wrote the end of the world. There was room left on the page." },
	rig = "biped", scale = 1.7, weapon = "encre", cls = "sword", float = 1.4, look = { head = "mask", cloth = rgb(34, 24, 58), metal = rgb(60, 46, 92), trim = P.bone, skin = P.bone, glow = P.violet, cape = rgb(24, 16, 44), skirtLen = 2.1, mm = M.Fabric, core = true, horns = P.bone },
	hp = 7200, dmg = 118, stance = 150, speed = 10, run = 18, r = 2.4, h = 10.4, reach = 13.4, aggro = 64, echo = 7200, pause = { 0.4, 1.1 }, strafe = 1,
	attacks = {
		{ clip = "e_cast", id = "notes", wind = 0.95, at = 0.62, min = 8, max = 90, w = 3, cd = 3, noparry = true, proj = { kind = "ink", n = 7, spread = 110, speed = 48, dmg = 0.6, life = 3, r = 1.7, homing = 1.9 } },
		{ clip = "e_cast", id = "page", wind = 1.1, at = 0.62, max = 90, w = 3, cd = 6, noparry = true, aoe = { kind = "ink", n = 8, r = 8, delay = 1.05, spread = 26, dmg = 0.85, gap = 0.12 } },
		{ clip = "sword_l1", wind = 0.56, max = 15, w = 3, chain = "sword_l2" },
		{ clip = "sword_l2", id = "sword_l2", wind = 0.36, max = 16, w = 1, chain = "sword_l4" },
		{ clip = "sword_l4", id = "sword_l4", wind = 0.56, max = 16, w = 1 },
		{ clip = "sk_dash", wind = 0.62, min = 12, max = 60, w = 2, cd = 5, tele = true },
		{ clip = "e_cast", id = "volley", wind = 0.9, at = 0.62, max = 90, w = 3, cd = 7, noparry = true, p2 = true, proj = { kind = "ink", n = 10, spread = 0, speed = 66, dmg = 0.5, life = 2, r = 1.6, homing = 0.6, gap = 0.13 } },
	},
	resist = { bleed = 0.5 },
	boss = { title = { "Sépia, Chantre d'Encre", "Sepia, the Ink Cantor" }, phase2 = 0.55, arena = 64, weapon = "encre", armor = "chantre", region = "encre", line = { "« Ton nom… épelle-le-moi. Je l'écrirai proprement. »", "“Your name… spell it for me. I will write it neatly.”" } },
}
E.ignace = {
	name = { "Ignace, Fondeur Creux", "Ignace, the Hollow Founder" }, region = "braise", heavy = true, lore = { "Il manquait un cœur à la cloche. Il en avait un.", "The bell lacked a heart. He had one." },
	rig = "biped", scale = 2.5, weapon = "cendrier", cls = "hammer", look = { helm = "founder", furnace = true, head = "helm", cloth = rgb(46, 36, 38), metal = rgb(48, 42, 48), trim = P.ember, glow = P.ember, core = true, bulk = 1.3, pauldron = 1.45, back = "pipes", skirtLen = 1.3 },
	hp = 9600, dmg = 168, stance = 230, speed = 8, run = 15, r = 3.8, h = 15, reach = 21, aggro = 64, echo = 12500, pause = { 0.7, 1.5 }, strafe = 0.3,
	attacks = {
		{ clip = "hammer_l1", wind = 0.95, max = 23, w = 3, chain = "hammer_l2" },
		{ clip = "hammer_l2", id = "hammer_l2", wind = 0.66, max = 24, w = 1, chain = "hammer_h1" },
		{ clip = "hammer_h1", id = "hammer_h1", wind = 1.05, max = 24, w = 2, noparry = true, ring = 34, status = { kind = "burn", amt = 40 } },
		{ clip = "e_leap", wind = 1.15, min = 20, max = 60, w = 3, cd = 7, noparry = true, ring = 38 },
		{ clip = "e_roar", id = "erupt", wind = 1.25, at = 0.72, max = 90, w = 2, cd = 9, noparry = true, aoe = { kind = "fire", n = 9, r = 9, delay = 1.05, spread = 30, dmg = 0.8, gap = 0.12 } },
		{ clip = "e_kick", wind = 0.6, max = 13, w = 1, cd = 5 },
		{ clip = "sk_quake", wind = 1.0, max = 30, w = 2, cd = 8, noparry = true, ring = 44, p2 = true },
	},
	resist = { burn = 1, bleed = 0.4 },
	boss = { title = { "Ignace, Fondeur Creux", "Ignace, the Hollow Founder" }, phase2 = 0.5, arena = 70, weapon = "cendrier", armor = "fondeur", region = "braise", line = { "« Encore une coulée. Une seule. La bonne. »", "“One more casting. Just one. The right one.”" } },
}
E.halvard = {
	name = { "Halvard aux Deux Hivers", "Halvard of Two Winters" }, region = "givre", heavy = true, lore = { "Il a vécu deux hivers de suite et n'en est pas revenu.", "He lived two winters in a row and never came back." },
	rig = "biped", scale = 1.62, weapon = "hivers", cls = "twin", look = { helm = "winter", head = "helm", cloth = rgb(172, 190, 212), metal = rgb(108, 134, 166), trim = P.frost, glow = P.frost, cape = rgb(218, 228, 242), plume = P.white, core = true, back = "shards" },
	hp = 9400, dmg = 134, stance = 180, speed = 12, run = 25, r = 2.4, h = 9.8, reach = 12.6, aggro = 64, echo = 15500, pause = { 0.25, 0.8 }, strafe = 0.9,
	attacks = {
		{ clip = "twin_l1", wind = 0.46, max = 14, w = 3, chain = "twin_l2", status = { kind = "frost", amt = 16 } },
		{ clip = "twin_l2", id = "twin_l2", wind = 0.28, max = 15, w = 1, chain = "twin_l3", status = { kind = "frost", amt = 16 } },
		{ clip = "twin_l3", id = "twin_l3", wind = 0.34, max = 15, w = 1, chain = "twin_l4", status = { kind = "frost", amt = 12 } },
		{ clip = "twin_l4", id = "twin_l4", wind = 0.6, max = 15, w = 1, status = { kind = "frost", amt = 18 } },
		{ clip = "twin_run", wind = 0.52, min = 13, max = 44, w = 3, cd = 3, status = { kind = "frost", amt = 16 } },
		{ clip = "twin_h2", wind = 0.72, max = 15, w = 2, cd = 4 },
		{ clip = "e_cast", id = "spikes", wind = 0.95, at = 0.62, max = 80, w = 2, cd = 8, noparry = true, aoe = { kind = "ice", n = 7, r = 7, delay = 0.95, spread = 24, dmg = 0.8, gap = 0.1 } },
		{ clip = "sk_flurry", wind = 0.6, max = 14, w = 2, cd = 9, p2 = true, status = { kind = "frost", amt = 9 } },
		{ clip = "e_leap", wind = 0.95, min = 14, max = 50, w = 2, cd = 7, noparry = true, ring = 30, p2 = true },
	},
	resist = { frost = 1 },
	boss = { title = { "Halvard aux Deux Hivers", "Halvard of Two Winters" }, phase2 = 0.55, arena = 62, weapon = "hivers", armor = "givre", region = "givre", line = { "« Tu as froid ? Moi, je ne me souviens plus du mot. »", "“Are you cold? I no longer remember the word.”" } },
}
E.morne = {
	name = { "Morne, Premier Sonneur", "Morne, First Ringer" }, region = "cite", heavy = true, lore = { "Il a tiré la corde treize fois. Il tire encore.", "He pulled the rope thirteen times. He is still pulling." },
	rig = "biped", scale = 2.05, weapon = "morneglas", cls = "great", look = { head = "bell", cloth = rgb(26, 36, 50), metal = P.bronzeDark, trim = P.bronze, glow = P.teal, core = true, cape = rgb(20, 52, 60), bulk = 1.16, pauldron = 1.35, skirtLen = 1.7 },
	hp = 16000, dmg = 184, stance = 250, speed = 10, run = 21, r = 3, h = 13, reach = 18.6, aggro = 70, echo = 42000, pause = { 0.35, 1 }, strafe = 0.6,
	attacks = {
		{ clip = "great_l1", wind = 0.72, max = 21, w = 3, chain = "great_l2" },
		{ clip = "great_l2", id = "great_l2", wind = 0.5, max = 22, w = 1, chain = "great_l3" },
		{ clip = "great_l3", id = "great_l3", wind = 0.8, max = 22, w = 1, noparry = true, ring = 30 },
		{ clip = "great_run", wind = 0.72, min = 18, max = 54, w = 3, cd = 4 },
		{ clip = "great_h2", wind = 0.98, max = 23, w = 2, cd = 5 },
		{ clip = "e_roar", id = "toll", wind = 1.3, max = 60, w = 2, cd = 9, noparry = true, ring = 60 },
		{ clip = "e_leap", wind = 1.05, min = 18, max = 60, w = 2, cd = 7, noparry = true, ring = 40 },
		{ clip = "e_cast", id = "rain", wind = 1.1, at = 0.62, max = 90, w = 3, cd = 9, noparry = true, p2 = true, aoe = { kind = "bell", n = 12, r = 8, delay = 1.05, spread = 34, dmg = 0.75, gap = 0.13 } },
		{ clip = "e_cast", id = "choir", wind = 0.95, at = 0.62, min = 10, max = 90, w = 2, cd = 8, noparry = true, p2 = true, proj = { kind = "note", n = 9, spread = 150, speed = 50, dmg = 0.5, life = 3.2, r = 1.8, homing = 2 } },
		{ clip = "sk_quake", id = "triple", wind = 0.9, max = 34, w = 2, cd = 8, noparry = true, ring = 50, p2 = true },
	},
	resist = { bleed = 0.4, frost = 0.4, burn = 0.4 },
	boss = { title = { "Morne, Premier Sonneur", "Morne, First Ringer" }, p2Name = { "Morne, la Treizième Heure", "Morne, the Thirteenth Hour" }, phase2 = 0.55, arena = 72, weapon = "morneglas", armor = "sonneur", charm = "treizieme", region = "cite", line = { "« Chut… Écoute. Elle va sonner. »", "“Hush… Listen. It is about to toll.”" } },
}

return E
