--!nonstrict
-- cls = famille de mouvements ; base = puissance ; sc = affinités (for / dex / arc) ; st = coût d'endurance d'un coup léger.
export type Weapon = {
	name: { string }, desc: { string }, cls: string, base: number, sc: { number }, reach: number, st: number,
	skill: string, rarity: number, status: { kind: string, amt: number }?, stance: number, crit: number?, guard: number,
}

local W: { [string]: Weapon } = {
	guet = {
		name = { "Épée de guet", "Watch Sword" }, cls = "sword", base = 104, sc = { 0.5, 0.5, 0 }, reach = 7.6, st = 13, skill = "dash", rarity = 1, stance = 10, guard = 0.55,
		desc = { "L'arme des veilleurs qui comptaient les heures. Fiable, équilibrée.", "The blade of watchmen who counted the hours. Reliable and balanced." },
	},
	aiguilles = {
		name = { "Aiguilles jumelles", "Twin Needles" }, cls = "twin", base = 66, sc = { 0.1, 0.85, 0.2 }, reach = 6, st = 9, skill = "flurry", rarity = 2, stance = 6, status = { kind = "bleed", amt = 15 }, guard = 0.35,
		desc = { "Arrachées au cadran d'une horloge. Elles recousent le temps dans la chair.", "Torn from a clock face. They stitch time back into flesh." },
	},
	ancre = {
		name = { "Lame-ancre", "Anchorblade" }, cls = "great", base = 168, sc = { 0.95, 0.15, 0 }, reach = 9.6, st = 21, skill = "wave", rarity = 2, stance = 22, guard = 0.75,
		desc = { "Forgée dans l'ancre de la Nef échouée. Elle se souvient du fond.", "Forged from the anchor of the Stranded Nave. It remembers the deep." },
	},
	phare = {
		name = { "Pique de phare", "Beacon Pike" }, cls = "spear", base = 98, sc = { 0.35, 0.6, 0.15 }, reach = 9.8, st = 14, skill = "lance", rarity = 2, stance = 10, guard = 0.6,
		desc = { "Sa flamme froide guidait les noyés vers la côte.", "Its cold flame guided the drowned to shore." },
	},
	passeur = {
		name = { "Faux du passeur", "Ferryman's Scythe" }, cls = "scythe", base = 136, sc = { 0.45, 0.45, 0.4 }, reach = 8.8, st = 18, skill = "spin", rarity = 3, stance = 15, status = { kind = "bleed", amt = 18 }, guard = 0.55,
		desc = { "Elle ne fauche pas les vies : elle en réclame le péage.", "It does not reap lives: it collects their toll." },
	},
	courbelune = {
		name = { "Courbe-lune", "Crescent Edge" }, cls = "curve", base = 118, sc = { 0.2, 0.9, 0 }, reach = 8.2, st = 14, skill = "iai", rarity = 3, stance = 11, status = { kind = "bleed", amt = 20 }, guard = 0.5,
		desc = { "On ne voit jamais la lame. Seulement le silence qui la suit.", "You never see the blade. Only the silence after it." },
	},
	battant = {
		name = { "Le Battant", "The Clapper" }, cls = "hammer", base = 196, sc = { 1.05, 0, 0.1 }, reach = 8.6, st = 25, skill = "quake", rarity = 3, stance = 30, guard = 0.7,
		desc = { "La langue d'une cloche orpheline. Chaque coup est une heure de trop.", "The tongue of an orphaned bell. Every blow is one hour too many." },
	},
	chantre = {
		name = { "Bâton de chantre", "Cantor's Staff" }, cls = "staff", base = 78, sc = { 0.15, 0.1, 1 }, reach = 7, st = 12, skill = "orbs", rarity = 2, stance = 8, guard = 0.4,
		desc = { "Amplifie les Chants de moitié. Le bois vibre encore.", "Amplifies Chants by half. The wood still hums." },
	},
	-- Reliques de boss
	veuve = {
		name = { "Deuil d'Odrane", "Odrane's Mourning" }, cls = "scythe", base = 146, sc = { 0.4, 0.7, 0.2 }, reach = 9.6, st = 17, skill = "spin", rarity = 4, stance = 16, status = { kind = "burn", amt = 16 }, guard = 0.55,
		desc = { "La Veuve n'a jamais éteint sa lampe. Il n'est jamais rentré.", "The Widow never put out her lamp. He never came home." },
	},
	encre = {
		name = { "Plume de Sépia", "Sepia's Quill" }, cls = "sword", base = 122, sc = { 0.1, 0.5, 0.85 }, reach = 8, st = 13, skill = "ink", rarity = 4, stance = 11, status = { kind = "bleed", amt = 16 }, guard = 0.5,
		desc = { "Elle écrit le nom de ceux qu'elle touche.", "It writes the name of whoever it touches." },
	},
	hivers = {
		name = { "Les Deux Hivers", "The Two Winters" }, cls = "twin", base = 88, sc = { 0.3, 0.9, 0.2 }, reach = 6.8, st = 10, skill = "flurry", rarity = 4, stance = 9, status = { kind = "frost", amt = 17 }, guard = 0.45,
		desc = { "L'un gèle le sang. L'autre gèle le souvenir.", "One freezes the blood. The other freezes the memory." },
	},
	cendrier = {
		name = { "Cendrier", "Cinderfall" }, cls = "hammer", base = 224, sc = { 1.1, 0, 0.2 }, reach = 9.2, st = 27, skill = "quake", rarity = 4, stance = 34, status = { kind = "burn", amt = 26 }, guard = 0.75,
		desc = { "Ignace y coula son propre cœur, faute de bronze.", "Ignace poured his own heart into it, for lack of bronze." },
	},
	morneglas = {
		name = { "Morneglas", "Morneglas" }, cls = "great", base = 206, sc = { 0.8, 0.4, 0.6 }, reach = 10.4, st = 21, skill = "wave", rarity = 5, stance = 28, status = { kind = "frost", amt = 14 }, guard = 0.8,
		desc = { "L'épée du Premier Sonneur. Elle sonne la fin, et la fin répond.", "The First Ringer's sword. It tolls the end, and the end answers." },
	},
}
return W
