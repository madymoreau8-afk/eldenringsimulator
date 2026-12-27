--!nonstrict
--!native
-- Maillages sculptés avec three.js (tools/assets), reconstruits en EditableMesh au démarrage du client.
-- Aucun asset à importer. Si l'API est indisponible, `get` renvoie nil et le jeu garde ses pièces d'origine.
local AssetService = game:GetService("AssetService")
local Mesh = { ok = 0, failed = nil :: string? }
local folder = script.Parent.Parent:FindFirstChild("Meshes")

local DEC = table.create(256, 0)
do
	local n = 0
	for c = 35, 126 do
		if c ~= 92 and n < 90 then
			DEC[c] = n
			n += 1
		end
	end
end

export type Entry = { slot: string, part: MeshPart, center: Vector3, size: Vector3 }
local cache: { [string]: { Entry } | false } = {}

local function build(d, mirror: boolean): MeshPart
	local em = AssetService:CreateEditableMesh()
	local byte = string.byte
	local v, f, o = d.v, d.f, d.o
	local sx, sy, sz = d.s[1] / 8099, d.s[2] / 8099, d.s[3] / 8099
	local hx, hy, hz = d.s[1] / 2, d.s[2] / 2, d.s[3] / 2
	local k = if mirror then -1 else 1
	local nv = #v // 6
	local ids = table.create(nv)
	for i = 0, nv - 1 do
		local a, b, c, e, g, h = byte(v, i * 6 + 1, i * 6 + 6)
		ids[i] = em:AddVertex(Vector3.new(((DEC[a] * 90 + DEC[b]) * sx - hx) * k, (DEC[c] * 90 + DEC[e]) * sy - hy, (DEC[g] * 90 + DEC[h]) * sz - hz))
	end
	-- occultation ambiante précalculée, en 16 niveaux de gris
	local shade = {}
	for q = 0, 15 do
		local l = q / 15
		shade[q] = em:AddColor(Color3.new(l, l, l), 1)
	end
	for i = 1, #f, 6 do
		local a, b, c, e, g, h = byte(f, i, i + 5)
		local i0, i1, i2 = DEC[a] * 90 + DEC[b], DEC[c] * 90 + DEC[e], DEC[g] * 90 + DEC[h]
		if mirror then
			i1, i2 = i2, i1
		end
		local face = em:AddTriangle(ids[i0], ids[i1], ids[i2])
		em:SetFaceColors(face, { shade[DEC[byte(o, i0 + 1)]], shade[DEC[byte(o, i1 + 1)]], shade[DEC[byte(o, i2 + 1)]] })
	end
	local p = AssetService:CreateMeshPartAsync(Content.fromObject(em), { CollisionFidelity = Enum.CollisionFidelity.Box })
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Massless = true, false, false, false, true
	return p
end

-- "~" en suffixe = version miroir (membres gauches)
function Mesh.load(name: string): { Entry }?
	local c = cache[name]
	if c ~= nil then
		return c or nil
	end
	if Mesh.failed or not folder then
		return nil
	end
	local mirror = name:sub(-1) == "~"
	local src = folder:FindFirstChild(if mirror then name:sub(1, -2) else name)
	if not src then
		cache[name] = false
		return nil
	end
	local ok, res = pcall(function()
		local list = {}
		for _, d in require(src) do
			local p = build(d, mirror)
			p.Name = name .. ":" .. d.slot
			table.insert(list, { slot = d.slot, part = p, center = Vector3.new(d.c[1] * (if mirror then -1 else 1), d.c[2], d.c[3]), size = Vector3.new(d.s[1], d.s[2], d.s[3]) })
		end
		return list
	end)
	if not ok then
		-- une seule alerte, puis repli définitif sur les pièces
		Mesh.failed = tostring(res)
		warn("[Glasmorne] Maillages détaillés indisponibles, rendu simplifié : " .. Mesh.failed)
		return nil
	end
	cache[name] = res
	Mesh.ok += 1
	return res
end
function Mesh.get(name: string): { Entry }?
	return cache[name] or nil
end

-- Charge tout, en rendant la main régulièrement pour garder l'écran de chargement fluide.
function Mesh.preload(names: { string })
	local t = os.clock()
	for _, n in names do
		if Mesh.failed then
			return
		end
		Mesh.load(n)
		if os.clock() - t > 0.012 then
			task.wait()
			t = os.clock()
		end
	end
end
return Mesh
