--!strict
-- État partagé du client + petit bus d'événements.
local State: any = {
	prof = nil, -- profil envoyé par le serveur
	vit = { hp = 1, maxHp = 1, fp = 1, maxFp = 1, maxStam = 100, res = 0, flasks = 4, buffs = {}, build = {} },
	stam = 100,
	ready = false,
	dead = false,
	menu = nil, -- nom du menu ouvert
	mounted = false,
	resting = false,
	lock = nil, -- ennemi verrouillé
	boss = nil, -- { id, eid }
	pos = Vector3.zero, -- position logique du joueur (pieds + 3)
	yaw = 0,
	region = "lin",
	touch = false,
	pad = false,
	slow = 1, -- ralenti cinématique local
	lost = nil,
}
local subs: { [string]: { (...any) -> () } } = {}

function State.on(name: string, fn: (...any) -> ())
	local l = subs[name]
	if not l then
		l = {}
		subs[name] = l
	end
	table.insert(l, fn)
end
function State.emit(name: string, ...: any)
	local l = subs[name]
	if l then
		for _, fn in l do
			fn(...)
		end
	end
end

return State
