--!nonstrict
-- Compétences d'arme et Chants. fp = coût en Souffle.
export type Skill = {
	name: { string }, desc: { string }, clip: string, fp: number, icon: string,
	proj: { kind: string, n: number, spread: number, speed: number, dmg: number, life: number, r: number, homing: number?, at: number, pierce: boolean? }?,
	heal: number?, buff: string?, leech: number?, aoe: { r: number, dmg: number, at: number }?,
}
local S: { [string]: Skill } = {
	dash = { name = { "Taille-son", "Soundcutter" }, clip = "sk_dash", fp = 14, icon = "dash", desc = { "Traverse l'ennemi d'une coupe foudroyante.", "Dash through the foe in a single cut." } },
	flurry = { name = { "Couture", "Suture" }, clip = "sk_flurry", fp = 17, icon = "flurry", desc = { "Six piqûres enchaînées, idéales pour le saignement.", "Six chained stabs, ideal for bleed." } },
	wave = {
		name = { "Marée montante", "Rising Tide" }, clip = "sk_wave", fp = 20, icon = "wave", desc = { "Abat la lame et libère une vague de son.", "Slam the blade and release a wave of sound." },
		proj = { kind = "wave", n = 1, spread = 0, speed = 62, dmg = 1.5, life = 0.85, r = 5, at = 0.58, pierce = true },
	},
	lance = { name = { "Fanal", "Beaconstrike" }, clip = "sk_lance", fp = 16, icon = "lance", desc = { "Charge de lumière à longue portée.", "A long-range charge of light." } },
	spin = { name = { "Dernier péage", "Final Toll" }, clip = "sk_spin", fp = 20, icon = "spin", leech = 0.12, desc = { "Trois rotations qui rendent un peu de vie.", "Three spins that return some life." } },
	iai = { name = { "Silence", "Silence" }, clip = "sk_iai", fp = 18, icon = "iai", desc = { "Dégainé absolu. Lent à armer, terrible à recevoir.", "An absolute draw. Slow to load, terrible to receive." } },
	quake = { name = { "Coup de minuit", "Midnight Blow" }, clip = "sk_quake", fp = 22, icon = "quake", desc = { "Bond et impact circulaire qui brise les postures.", "Leap and shatter stances in a circle." } },
	orbs = {
		name = { "Canon", "Canon" }, clip = "sk_orbs", fp = 18, icon = "orbs", desc = { "Cinq notes chercheuses.", "Five seeking notes." },
		proj = { kind = "note", n = 5, spread = 70, speed = 58, dmg = 0.75, life = 2.4, r = 1.6, homing = 5, at = 0.46 },
	},
	ink = {
		name = { "Paraphe", "Flourish" }, clip = "sk_dash", fp = 17, icon = "ink", desc = { "Une taille qui projette trois traits d'encre.", "A slash that throws three strokes of ink." },
		proj = { kind = "ink", n = 3, spread = 26, speed = 74, dmg = 0.7, life = 0.7, r = 2, at = 0.28, pierce = true },
	},
	-- Chants
	c_note = {
		name = { "Note perçante", "Piercing Note" }, clip = "cast", fp = 8, icon = "note", desc = { "Une note rapide et précise.", "A quick, precise note." },
		proj = { kind = "note", n = 1, spread = 0, speed = 92, dmg = 1.15, life = 1.6, r = 1.6, homing = 2.4, at = 0.36 },
	},
	c_onde = { name = { "Onde de bronze", "Bronze Wave" }, clip = "cast", fp = 16, icon = "rings", desc = { "Repousse et ébranle tout autour de soi.", "Staggers everything around you." }, aoe = { r = 15, dmg = 1.5, at = 0.38 } },
	c_seve = { name = { "Berceuse", "Lullaby" }, clip = "cast", fp = 26, icon = "heal", desc = { "Rend 35 % de la vie.", "Restores 35% of health." }, heal = 0.35 },
	c_nuee = {
		name = { "Nuée de triolets", "Triplet Swarm" }, clip = "cast", fp = 20, icon = "swarm", desc = { "Six éclats chercheurs en éventail.", "Six seeking shards in a fan." },
		proj = { kind = "note", n = 6, spread = 110, speed = 54, dmg = 0.62, life = 2.6, r = 1.6, homing = 6, at = 0.36 },
	},
	c_fervor = { name = { "Crescendo", "Crescendo" }, clip = "cast", fp = 24, icon = "rise", desc = { "+20 % de dégâts pendant 40 s.", "+20% damage for 40s." }, buff = "crescendo" },
}
return S
