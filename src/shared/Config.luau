--!strict
-- Constantes globales. Tout l'équilibrage "gros grain" se règle ici.
return table.freeze({
	GAME = "GLASMORNE",
	VERSION = "1.0.0",
	SAVE_KEY = "glasmorne_v1",

	-- Monde
	CELL = 4,
	WORLD_R = 1180,
	SEA = 0,

	-- Réseau / simulation
	TICK = 1 / 20,
	SNAP_RATE = 1 / 15,
	INTERP = 0.12,
	VIEW_R = 420,
	ACTIVE_R = 300,

	-- Déplacement
	WALK = 15,
	SPRINT = 25,
	GUARD_WALK = 8,
	MOUNT = 46,
	MOUNT_SPRINT = 62,
	JUMP_H = 9,
	MOUNT_JUMP_H = 17,

	-- Roulade
	DODGE_TIME = 0.56,
	DODGE_IFRAMES = 0.36,
	DODGE_PERFECT = 0.17,
	DODGE_DIST = 17,
	DODGE_COST = 16,

	-- Garde
	PARRY_WINDOW = 0.2,
	GUARD_BREAK = 1.4,

	-- Endurance
	STAM_REGEN = 48,
	STAM_DELAY = 0.55,
	SPRINT_COST = 9,

	-- Résonance (jauge de rythme : récompense l'agression propre)
	RES_MAX = 300,
	RES_TIER = 100,
	RES_DECAY_DELAY = 9,
	RES_DECAY = 14,
	RES_HIT = 6,
	RES_PARRY = 34,
	RES_DODGE = 22,
	RES_KILL = 18,
	RES_DMG = 0.07,
	RES_ECHO = 0.2,

	-- Mort
	RESPAWN_TIME = 5,

	-- Boss
	BOSS_RESPAWN = 120,
	BOSS_COOP_HP = 0.55,

	-- Cycle jour/nuit et événement mondial
	DAY_LENGTH = 960,
	THIRTEENTH_LENGTH = 110,

	-- Nouveau cycle (NG+)
	CYCLE_HP = 0.55,
	CYCLE_DMG = 0.35,
	CYCLE_ECHO = 0.65,

	MAX_LEVEL_STAT = 60,
	MAX_UPGRADE = 10,
})
