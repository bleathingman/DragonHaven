-- Dragon Haven : grille de construction, partagée entre le serveur (validation) et le client (aperçu).
-- Une position de bâtiment est la case de son coin (x, z) et une rotation en quarts de tour (0 à 3).
local Config = require(script.Parent:WaitForChild("Config"))

local Grid = {}

local CELL = Config.GridCell

-- Taille en cases (largeur, profondeur) une fois tourné
function Grid.Footprint(kind, rot)
	local size = Config.Buildings[kind].size
	if (rot or 0) % 2 == 1 then
		return size[2], size[1]
	end
	return size[1], size[2]
end

function Grid.ZoneAt(cx, cz)
	for _, zone in ipairs(Config.Zones) do
		if cx >= zone.x0 and cx < zone.x1 and cz >= zone.z0 and cz < zone.z1 then
			return zone
		end
	end
	return nil
end

function Grid.CellUnlocked(data, cx, cz)
	local zone = Grid.ZoneAt(cx, cz)
	return zone ~= nil and Config.ZoneUnlocked(data, zone)
end

local function overlaps(ax, az, aw, ad, bx, bz, bw, bd)
	return ax < bx + bw and bx < ax + aw and az < bz + bd and bz < az + ad
end

local function isInt(n, limit)
	return type(n) == "number" and n == math.floor(n) and math.abs(n) <= limit
end

-- Vérifie qu'un bâtiment peut être posé là. ignoreId = bâtiment déplacé (ignoré dans les collisions).
-- Renvoie true, ou false et un message pour le joueur.
function Grid.CanPlace(data, kind, gx, gz, rot, ignoreId)
	if not Config.Buildings[kind] or not isInt(gx, Config.GridLimit) or not isInt(gz, Config.GridLimit) or not isInt(rot, 3) or rot < 0 then
		return false, "Invalid position."
	end
	local w, d = Grid.Footprint(kind, rot)
	for cx = gx, gx + w - 1 do
		for cz = gz, gz + d - 1 do
			if not Grid.CellUnlocked(data, cx, cz) then
				return false, "Not on your land: expand your island to build here."
			end
		end
	end
	for id, b in pairs(data.buildings) do
		if id ~= ignoreId and b.x then
			local bw, bd = Grid.Footprint(b.kind, b.rot)
			if overlaps(gx, gz, w, d, b.x, b.z, bw, bd) then
				return false, "There's already a building here."
			end
		end
	end
	return true
end

-- Hauteur du sol (studs) d'une case par rapport à l'île principale : 0, ou celle de son île bonus
function Grid.HeightAt(cx, cz)
	local zone = Grid.ZoneAt(cx, cz)
	return zone and zone.y or 0
end

-- Repère du bâtiment (centre au niveau du sol) dans le repère de l'île
function Grid.LocalCFrame(kind, gx, gz, rot)
	local w, d = Grid.Footprint(kind, rot)
	local y = Grid.HeightAt(gx + math.floor(w / 2), gz + math.floor(d / 2))
	return CFrame.new((gx + w / 2) * CELL, y, (gz + d / 2) * CELL) * CFrame.Angles(0, (rot or 0) * math.pi / 2, 0)
end

-- Case du coin pour un bâtiment centré au plus près d'un point (repère de l'île)
function Grid.SnapPoint(kind, rot, point)
	local w, d = Grid.Footprint(kind, rot)
	return math.floor(point.X / CELL - w / 2 + 0.5), math.floor(point.Z / CELL - d / 2 + 0.5)
end

-- Repère de l'île : la pièce « Origin » posée au centre, au niveau du sol, -Z vers le hub
function Grid.PlotOrigin(plot)
	local origin = plot:FindFirstChild("Origin")
	if origin then
		return origin.CFrame
	end
	local island = plot:FindFirstChild("Island")
	if island then
		local top = island.Position.Y + island.Size.X / 2
		return CFrame.lookAt(Vector3.new(island.Position.X, top, island.Position.Z), Vector3.new(0, top, 0))
	end
	return nil
end

return Grid
