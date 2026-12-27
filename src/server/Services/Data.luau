--!strict
-- Sauvegarde avec verrou de session : un profil n'est jamais écrit par deux serveurs à la fois.
local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)

local Data = {}
local store: any
local LOCK = 240
local okJob, id = pcall(function()
	return game.JobId
end)
local JOB: string = if okJob then id else "local"

function Data.fresh(): any
	return {
		v = 1,
		stats = { vig = 10, spr = 10, endu = 10, str = 10, dex = 10, arc = 10 },
		echoes = 0,
		weapons = { guet = 0 }, weapon = "guet", alt = "guet",
		charms = {}, charmsOwned = {}, slots = 2,
		armor = "battant", armors = { battant = true },
		chants = { c_note = true }, chant = "c_note",
		mats = { eclat = 0, lingot = 0, coeurB = 0, larme = 0 },
		flaskMax = 4, flaskLv = 0,
		shrines = { nef = true }, last = "nef",
		bosses = {}, chests = {}, trials = {}, codex = {},
		quest = 1, qn = 0, bounty = { i = 1, n = 0 }, bounties = 0,
		cycle = 0, kills = 0, deaths = 0, time = 0, pity = 0, bestRes = 0,
		settings = { shake = 1, sens = 1, music = 0.6, sfx = 0.9, lang = 0 },
		seen = {},
	}
end

local function merge(into: any, base: any)
	for k, v in base do
		if into[k] == nil then
			into[k] = if type(v) == "table" then table.clone(v) else v
		elseif type(v) == "table" and type(into[k]) == "table" then
			merge(into[k], v)
		end
	end
	return into
end

local function getStore(): any
	if not store then
		local ok, s = pcall(function()
			return DataStoreService:GetDataStore(Config.SAVE_KEY)
		end)
		if ok then
			store = s
		end
	end
	return store
end

-- Retourne (profil, sauvegardable). En cas de panne : profil neuf NON sauvegardable, pour ne rien écraser.
function Data.load(id: number): (any, boolean)
	local s = getStore()
	if not s then
		return Data.fresh(), false
	end
	for attempt = 1, 7 do
		local locked, result = false, nil
		local ok, err = pcall(function()
			s:UpdateAsync("p" .. id, function(old: any)
				old = old or {}
				locked = false
				local l = old.lock
				if l and l.job ~= JOB and os.time() - l.t < LOCK and attempt < 7 then
					locked = true
					return nil
				end
				old.lock = { job = JOB, t = os.time() }
				result = old.data
				return old
			end)
		end)
		if ok and not locked then
			return merge(result or {}, Data.fresh()), true
		end
		if not ok then
			warn("[Glasmorne] lecture impossible :", err)
			if attempt >= 3 then
				return Data.fresh(), false
			end
		end
		task.wait(if locked then 5 else 1.5)
	end
	return Data.fresh(), false
end

function Data.save(id: number, profile: any, release: boolean): boolean
	local s = getStore()
	if not s then
		return false
	end
	local ok, err = pcall(function()
		s:UpdateAsync("p" .. id, function(old: any)
			old = old or {}
			if old.lock and old.lock.job ~= JOB then
				return nil -- un autre serveur a repris la main
			end
			old.data = profile
			old.lock = if release then nil else { job = JOB, t = os.time() }
			return old
		end)
	end)
	if not ok then
		warn("[Glasmorne] sauvegarde impossible :", err)
	end
	return ok
end

return Data
