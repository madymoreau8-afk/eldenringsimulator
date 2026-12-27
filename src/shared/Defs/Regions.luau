--!nonstrict
-- Régions : ambiance lumineuse, palette sonore et bannière.
local rgb = Color3.fromRGB
return {
	order = { "lin", "encre", "braise", "givre", "cite" },
	lin = {
		name = { "Rives de Lin", "The Flax Shores" }, sub = { "Là où la marée rend ce qu'elle a pris", "Where the tide returns what it took" }, level = 1,
		center = Vector3.new(0, 0, 720), tint = rgb(255, 238, 226), sat = 0.08, contrast = 0.1, haze = rgb(236, 170, 150), decay = rgb(98, 104, 160), density = 0.3, hazeAmt = 1.7, glare = 0.3,
		water = rgb(36, 96, 108), scale = { 0, 2, 4, 7, 9 }, root = 0, tempo = 2.6, cover = 0.55, accent = rgb(240, 132, 106),
	},
	encre = {
		name = { "Marais d'Encre", "The Inkmarsh" }, sub = { "Chaque pas y laisse une phrase", "Every footstep leaves a sentence" }, level = 14,
		center = Vector3.new(-780, 0, 120), tint = rgb(222, 214, 255), sat = -0.05, contrast = 0.16, haze = rgb(104, 88, 150), decay = rgb(40, 36, 74), density = 0.46, hazeAmt = 2.6, glare = 0,
		water = rgb(20, 14, 38), scale = { 0, 1, 5, 7, 8 }, root = -5, tempo = 3.2, cover = 0.8, accent = rgb(150, 112, 240),
	},
	braise = {
		name = { "Friches de Braise", "The Ember Wastes" }, sub = { "La fonte n'a jamais refroidi", "The casting never cooled" }, level = 22,
		center = Vector3.new(780, 0, 60), tint = rgb(255, 224, 206), sat = 0.1, contrast = 0.2, haze = rgb(224, 106, 66), decay = rgb(74, 38, 44), density = 0.42, hazeAmt = 2.4, glare = 0.5,
		water = rgb(60, 40, 40), scale = { 0, 1, 4, 5, 7 }, root = -7, tempo = 2.2, cover = 0.7, accent = rgb(255, 130, 60),
	},
	givre = {
		name = { "Crêtes de Givre", "The Rime Heights" }, sub = { "Deux hivers, aucun printemps", "Two winters, no spring" }, level = 30,
		center = Vector3.new(0, 0, -780), tint = rgb(222, 236, 255), sat = -0.12, contrast = 0.12, haze = rgb(176, 206, 236), decay = rgb(104, 130, 176), density = 0.4, hazeAmt = 2.2, glare = 0.1,
		water = rgb(70, 110, 140), scale = { 0, 3, 5, 7, 10 }, root = 3, tempo = 3.4, cover = 0.75, accent = rgb(170, 216, 246),
	},
	cite = {
		name = { "Glasmorne", "Glasmorne" }, sub = { "La ville qui sonna une fois de trop", "The city that tolled once too often" }, level = 40,
		center = Vector3.new(0, 0, 0), tint = rgb(214, 250, 246), sat = -0.02, contrast = 0.18, haze = rgb(92, 160, 160), decay = rgb(34, 62, 80), density = 0.38, hazeAmt = 2, glare = 0.2,
		water = rgb(24, 80, 84), scale = { 0, 2, 3, 7, 8 }, root = -2, tempo = 2.8, cover = 0.7, accent = rgb(96, 236, 214),
	},
}
