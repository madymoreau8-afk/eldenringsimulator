--!strict
--!native
-- Sculpte l'île en voxels (4 studs) à partir de Height. ~5 M de cellules, écrites par tuiles.
local Config = require(script.Parent.Parent.Config)
local Height = require(script.Parent.Height)

local M = Enum.Material
local rgb = Color3.fromRGB
local TerrainGen = {}

TerrainGen.colors = {
	[M.Grass] = rgb(120, 138, 98),
	[M.LeafyGrass] = rgb(66, 88, 78),
	[M.Sand] = rgb(222, 196, 164),
	[M.Ground] = rgb(122, 100, 84),
	[M.Mud] = rgb(52, 44, 66),
	[M.Rock] = rgb(110, 106, 122),
	[M.Basalt] = rgb(54, 47, 56),
	[M.CrackedLava] = rgb(255, 112, 46),
	[M.Snow] = rgb(224, 232, 246),
	[M.Glacier] = rgb(150, 190, 220),
	[M.Cobblestone] = rgb(108, 112, 128),
	[M.Pavement] = rgb(120, 122, 136),
	[M.Slate] = rgb(84, 82, 104),
	[M.Limestone] = rgb(178, 170, 160),
}

local noise = math.noise

function TerrainGen.material(x: number, z: number, h: number, slope: number, road: number): Enum.Material
	-- frontière tramée : on échantillonne la région avec un léger bruit haute fréquence
	local jx, jz = noise(x * 0.21, z * 0.21, 3.1) * 46, noise(x * 0.21, z * 0.21, 8.4) * 46
	local region = Height.region(x, z)
	if region ~= "cite" then
		local r2 = Height.region(x + jx, z + jz)
		if r2 ~= "cite" then
			region = r2
		end
	end
	local n = noise(x * 0.03, z * 0.03, 15.5)
	if region == "cite" then
		if slope > 0.75 then
			return M.Slate
		end
		return if n > 0.2 then M.Pavement else M.Cobblestone
	end
	if road > 0.45 and slope < 0.8 then
		return if region == "givre" then M.Slate elseif region == "braise" then M.Ground elseif region == "encre" then M.Cobblestone else M.Ground
	end
	if h < -1.5 then
		return if region == "encre" then M.Mud else M.Sand
	end
	if region == "lin" then
		if slope > 0.85 then
			return M.Limestone
		end
		if h < 5.2 + n * 2 then
			return M.Sand
		end
		return if n > 0.34 then M.LeafyGrass else M.Grass
	elseif region == "encre" then
		if slope > 0.8 then
			return M.Slate
		end
		return if h < 2.2 + n * 2 then M.Mud else (if n > -0.34 then M.LeafyGrass else M.Mud)
	elseif region == "braise" then
		-- veines de lave dans les creux des terrasses
		local vein = math.abs(noise(x * 0.012, z * 0.012, 40.4))
		if vein < 0.018 and slope < 0.5 and road < 0.05 then
			return M.CrackedLava
		end
		return if n > 0.3 and slope < 0.4 then M.Ground else M.Basalt
	end
	if slope > 0.95 then
		return if n > 0 then M.Rock else M.Glacier
	end
	return M.Snow
end

function TerrainGen.run(terrain: Terrain, progress: ((number) -> ())?)
	Height.init()
	local C = Config.CELL
	for mat, col in TerrainGen.colors do
		terrain:SetMaterialColor(mat, col)
	end
	local TILE = 32 -- cellules
	local half = math.ceil((Config.WORLD_R + 60) / C / TILE)
	local total = (half * 2) ^ 2
	local done = 0
	local W = TILE + 2
	local hs = table.create(W * W, 0)
	local rs = table.create(W * W, 0)
	local last = os.clock()
	for tx = -half, half - 1 do
		for tz = -half, half - 1 do
			done += 1
			local ox, oz = tx * TILE, tz * TILE
			local lo, hi = 1e9, -1e9
			for ix = 0, W - 1 do
				for iz = 0, W - 1 do
					local h, road = Height.sample((ox + ix - 0.5) * C, (oz + iz - 0.5) * C)
					hs[ix * W + iz + 1] = h
					rs[ix * W + iz + 1] = road
					if h < lo then
						lo = h
					end
					if h > hi then
						hi = h
					end
				end
			end
			if hi > -33 then
				-- coque de ~4 cellules sous la surface : invisible du joueur, et bien plus légère
				local y0 = math.floor(math.max(lo, -40) / C) - 4
				local y1 = math.max(math.ceil(hi / C) + 1, 0)
				local ny = y1 - y0
				local mats, occs, liq = table.create(TILE), table.create(TILE), table.create(TILE)
				for x = 1, TILE do
					local mx, ox2, lx = table.create(ny), table.create(ny), table.create(ny)
					for y = 1, ny do
						mx[y], ox2[y], lx[y] = table.create(TILE, M.Air), table.create(TILE, 0), table.create(TILE, 0)
					end
					for z = 1, TILE do
						local i = x * W + z + 1
						local h = hs[i]
						local dx, dz = hs[i + W] - hs[i - W], hs[i + 1] - hs[i - 1]
						local slope = math.sqrt(dx * dx + dz * dz) / (2 * C)
						local mat = TerrainGen.material((ox + x - 0.5) * C, (oz + z - 0.5) * C, h, slope, rs[i])
						for y = 1, ny do
							local cy = (y0 + y - 1) * C
							local occ = math.clamp((h - cy) / C, 0, 1)
							if occ > 0 then
								mx[y][z] = mat
								ox2[y][z] = occ
							end
							if cy < Config.SEA and occ < 1 then
								lx[y][z] = 1
							end
						end
					end
					mats[x], occs[x], liq[x] = mx, ox2, lx
				end
				local region = Region3.new(Vector3.new(ox * C, y0 * C, oz * C), Vector3.new((ox + TILE) * C, y1 * C, (oz + TILE) * C))
				terrain:WriteVoxelChannels(region, C, { SolidMaterial = mats, SolidOccupancy = occs, LiquidOccupancy = liq })
			end
			if os.clock() - last > 0.04 then
				if progress then
					progress(done / total)
				end
				task.wait()
				last = os.clock()
			end
		end
	end
	if progress then
		progress(1)
	end
end

return TerrainGen
