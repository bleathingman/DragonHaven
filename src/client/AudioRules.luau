--!strict
-- Dragon Haven : règles du son, sans aucune instance (testées par tests/AudioTests).
local AudioRules = {}

local HUB_RADIUS, PLOT_RADIUS, BONUS_RADIUS = 55, 110, 64 -- studs, voir docs/ARCHITECTURE.md
local SHORE = 18 -- bande au bord d'une île où l'on entend la mer
local FARM_RADIUS = 26

-- Un son peut-il repartir ? last = heure de sa dernière lecture (nil : jamais joué)
function AudioRules.canPlay(last: number?, now: number, gap: number): boolean
	return last == nil or now - last >= gap
end

-- Volume d'un groupe (music, ambience, effects) selon les réglages « music » et « sounds » du joueur
function AudioRules.groupVolume(settings: { music: number, sounds: number }, group: string, ducked: boolean): number
	if group == "music" then
		return math.clamp(settings.music, 0, 1) * (if ducked then 0.3 else 1)
	end
	return math.clamp(settings.sounds, 0, 1)
end

-- Morceaux dans un ordre mélangé, sans recommencer par celui qu'on vient d'entendre.
-- random(n) renvoie un entier de 1 à n (math.random).
function AudioRules.shuffle(names: { string }, last: string?, random: (number) -> number): { string }
	local order = table.clone(names)
	for i = #order, 2, -1 do
		local j = random(i)
		order[i], order[j] = order[j], order[i]
	end
	if #order > 1 and order[1] == last then
		order[1], order[#order] = order[#order], order[1]
	end
	return order
end

local function flat(v: Vector3): number
	return Vector2.new(v.X, v.Z).Magnitude
end

-- Ambiances (deux au plus) à un endroit. plots : repères « Origin » des îles des joueurs ;
-- farms : positions des fermes ; islands et cell : Config.Islands et Config.GridCell.
function AudioRules.ambienceAt(
	position: Vector3,
	plots: { CFrame },
	farms: { Vector3 },
	islands: { [string]: { cx: number, cz: number } },
	cell: number
): { string }
	local base: string?, shore = nil, false
	if flat(position) <= HUB_RADIUS then
		base, shore = "islandAir", flat(position) > HUB_RADIUS - SHORE
	end
	for _, origin in plots do
		local p = origin:PointToObjectSpace(position)
		if flat(p) <= PLOT_RADIUS then
			base, shore = "islandAir", flat(p) > PLOT_RADIUS - SHORE
		end
		for key, isle in islands do
			if flat(p - Vector3.new(isle.cx * cell, 0, isle.cz * cell)) <= BONUS_RADIUS then
				base, shore = if key == "volcanic" then "lava" else "coldWind", false
			end
		end
	end
	if not base then
		return { "sea" } -- ponts et vide
	end
	for _, farm in farms do
		if flat(position - farm) <= FARM_RADIUS then
			return { base, "farm" }
		end
	end
	return if shore then { base, "sea" } else { base }
end

return AudioRules
