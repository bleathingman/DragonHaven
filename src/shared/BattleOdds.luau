-- Dragon Haven : chances de victoire de l'équipe actuelle à un combat de la campagne. Module pur.
-- Le vrai moteur (Battle) est joué comme le mode Auto, avec un hasard reproductible. Le calcul avance
-- par tranches : job = BattleOdds.New(data, stageId) puis BattleOdds.Step(job, n) à chaque image.
local Config = require(script.Parent.Config)
local Battle = require(script.Parent.Battle)

local BattleOdds = {}

BattleOdds.Fights = 24 -- combats joués par équipe essayée
BattleOdds.Fair = 0.4 -- en dessous : Hard
BattleOdds.Easy = 0.75 -- au-dessus : Easy

local function fighters(list)
	local out = {}
	for _, d in ipairs(list) do
		table.insert(out, Battle.NewFighter(d.species, d.level))
	end
	return out
end

-- Équipe que le jeu alignerait : { { species, level } }
local function teamOf(data)
	local out = {}
	for _, id in ipairs((Config.BattleTeam(data))) do
		local d = data.dragons[id]
		table.insert(out, { species = d.species, level = d.level })
	end
	return out
end

-- Victoires de l'équipe (une coroutine rend la main après chaque combat). need : abandonne dès que ce
-- nombre de victoires n'est plus atteignable.
local function wins(job, team, need)
	local rng = Random.new(job.seed) -- même hasard pour toutes les équipes comparées
	local won = 0
	for i = 1, BattleOdds.Fights do
		if need and won + BattleOdds.Fights - i + 1 < need then
			break
		end
		local enemies = {}
		for _, e in ipairs(job.stage.enemies) do
			table.insert(enemies, { species = e[1], level = e[2] })
		end
		local state = Battle.New(fighters(team), fighters(enemies))
		while not state.over do
			local move = Battle.BestMove(Battle.Active(state, "player"), Battle.Active(state, "enemy"))
			Battle.Resolve(state, move.id, rng)
			job.turns += 1
		end
		won += state.winner == "player" and 1 or 0
		job.played += 1
		coroutine.yield()
	end
	return won
end

-- Équipe si tous ses dragons montent au niveau donné (l'ordre automatique est recalculé par le jeu)
local function leveled(data, level)
	local dragons = table.clone(data.dragons)
	for _, id in ipairs((Config.BattleTeam(data))) do
		local d = table.clone(dragons[id])
		d.level = math.max(d.level, level)
		dragons[id] = d
	end
	return teamOf({ dragons = dragons, team = data.team, slots = data.slots })
end

-- Espèces à essayer : celles du joueur hors de l'équipe (leur meilleur niveau), puis celles que son
-- niveau permet d'acheter (niveau 1). Ordre fixe.
local function candidates(data)
	local inTeam = {}
	for _, id in ipairs((Config.BattleTeam(data))) do
		inTeam[id] = true
	end
	local owned = {}
	for id, d in pairs(data.dragons) do
		if not inTeam[id] then
			owned[d.species] = math.max(owned[d.species] or 0, d.level)
		end
	end
	local level = (Config.LevelFromXp(data.xp or 0))
	local out = {}
	for _, species in ipairs(Config.DragonOrder) do
		if owned[species] then
			table.insert(out, { species = species, level = owned[species], owned = true })
		elseif Config.Dragons[species].eggCost and level >= Config.SpeciesMinLevel(species) then
			table.insert(out, { species = species, level = 1, owned = false })
		end
	end
	return out
end

local function isAuto(data)
	local _, auto = Config.BattleTeam(data)
	return auto
end

-- Équipe que le joueur alignerait avec ce dragon en plus : { { species, level } } et son rang, ou nil
-- s'il n'y entre pas. Équipe automatique : c'est le jeu qui choisit (niveau, rareté, ancienneté), le
-- nouveau venu ayant l'identifiant le plus récent. Équipe choisie : place libre, sinon celle du plus faible.
function BattleOdds.TeamWith(data, newcomer)
	local added = { species = newcomer.species, level = newcomer.level }
	if isAuto(data) then
		local dragons, last = table.clone(data.dragons), 0
		for id in pairs(dragons) do
			last = math.max(last, tonumber(id))
		end
		local newId = tostring(last + 1)
		dragons[newId] = added
		local copy = { dragons = dragons, team = {}, slots = data.slots }
		local slot = table.find((Config.BattleTeam(copy)), newId)
		if not slot then
			return nil
		end
		return teamOf(copy), slot
	end
	local out = teamOf(data)
	local slot = #out + 1
	if #out >= Config.TeamSizeFor(data) then
		slot = 1
		for i, d in ipairs(out) do
			if d.level <= out[slot].level then
				slot = i
			end
		end
	end
	out[slot] = added
	return out, slot
end

local function solve(job, data)
	local N = BattleOdds.Fights
	local team = teamOf(data)
	local won = wins(job, team)
	local rate = won / N
	local result = {
		odds = rate < BattleOdds.Fair and "Hard" or (rate > BattleOdds.Easy and "Easy" or "Fair"),
		rate = rate,
		wins = won,
		fights = N,
	}
	if result.odds ~= "Hard" then
		return result
	end
	local need = math.ceil(BattleOdds.Fair * N - 1e-9)

	local lowest = Config.MaxLevel
	for _, d in ipairs(team) do
		lowest = math.min(lowest, d.level)
	end
	for level = lowest + 1, Config.MaxLevel do
		if wins(job, leveled(data, level), need) >= need then
			result.advice = { kind = "level", level = level, text = "Level your team to " .. level }
			return result
		end
	end

	local best, bestWins = nil, need - 1
	local auto = isAuto(data)
	for _, c in ipairs(candidates(data)) do
		local try, slot = BattleOdds.TeamWith(data, c)
		if try then
			local n = wins(job, try, bestWins + 1)
			if n > bestWins then
				-- l'espèce essayée est toujours nommée : son élément seul n'a pas été vérifié
				local name = Config.Dragons[c.species].name
				local text = c.owned and "Try your " .. name or "Try " .. Config.WithArticle(name)
				if not auto then
					text ..= " in slot " .. slot
				end
				bestWins = n
				best = { kind = "species", species = c.species, owned = c.owned, slot = slot, text = text }
			end
		end
	end
	result.advice = best or { kind = "none", text = "Try other dragons" }
	return result
end

-- Signature de tout ce dont dépend le résultat : tant qu'elle ne change pas, le garder
function BattleOdds.Key(data, stageId)
	local team, others = {}, {}
	for _, d in ipairs(teamOf(data)) do
		table.insert(team, d.species .. d.level)
	end
	for _, c in ipairs(candidates(data)) do
		table.insert(others, c.species .. c.level .. (c.owned and "o" or ""))
	end
	local mode = isAuto(data) and "auto" or "chosen"
	return table.concat({ stageId, mode, Config.TeamSizeFor(data), table.concat(team, ","), table.concat(others, ",") }, "|")
end

-- Prépare le calcul. Renvoie nil et une raison ("stage" ou "team") s'il n'y a rien à calculer.
function BattleOdds.New(data, stageId, seed)
	local stage = Config.CampaignById[stageId]
	if not stage then
		return nil, "stage"
	end
	if next(data.dragons) == nil then
		return nil, "team"
	end
	local job = { stage = stage, seed = seed or stage.index, played = 0, turns = 0, done = false }
	job.co = coroutine.create(function()
		job.result = solve(job, data)
	end)
	return job
end

-- Joue au plus n combats. Renvoie done, puis le nombre de combats joués. job.result quand done.
-- data ne doit pas être modifié pendant le calcul : si Key change, recommencer.
function BattleOdds.Step(job, n)
	for _ = 1, n do
		if job.done then
			break
		end
		local ok, err = coroutine.resume(job.co)
		assert(ok, err)
		job.done = coroutine.status(job.co) == "dead"
	end
	return job.done, job.played
end

return BattleOdds
