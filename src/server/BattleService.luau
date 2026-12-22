-- Dragon Haven : combats de la campagne (contre l'ordinateur), validés et joués côté serveur.
-- Le client n'envoie que le coup choisi ; le combat lui-même (état, dégâts, IA) reste en mémoire
-- serveur (prof.battle) et n'est pas sauvegardé : quitter le jeu en plein combat l'abandonne.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("DragonHaven")
local Config = require(Shared:WaitForChild("Config"))
local Battle = require(Shared:WaitForChild("Battle"))
local Progression = require(script.Parent:WaitForChild("Progression"))
local QuestService = require(script.Parent:WaitForChild("QuestService"))

local BattleService = {}
local Actions = {}
BattleService.Actions = Actions
-- ne changent pas la sauvegarde (sauf la récompense de victoire, signalée par payload.dirty)
BattleService.Quiet = { startBattle = true, battleMove = true, forfeitBattle = true }
BattleService.Clock = os.clock -- remplacée par les tests

-- ids : l'équipe dans l'ordre d'entrée (une liste vide = les plus forts, choisis automatiquement)
function Actions.setTeam(player, prof, t, ids)
	local data = prof.data
	if type(ids) ~= "table" or #ids > Config.TeamSizeFor(prof.data) then
		return false
	end
	local team, seen = {}, {}
	for _, id in ipairs(ids) do
		id = tostring(id)
		if not data.dragons[id] or seen[id] then
			return false
		end
		seen[id] = true
		table.insert(team, id)
	end
	data.team = team
	return true
end

function Actions.startBattle(player, prof, t, stageId)
	local data = prof.data
	local stage = type(stageId) == "string" and Config.CampaignById[stageId]
	if not stage then
		return false
	end
	if not Config.StageUnlocked(data, stage) then
		return false, "Win the previous battle first."
	end
	local ids = Config.BattleTeam(data)
	if #ids == 0 then
		return false, "You need at least one dragon to battle."
	end
	local mine = {}
	for _, id in ipairs(ids) do
		local dragon = data.dragons[id]
		table.insert(mine, Battle.NewFighter(dragon.species, dragon.level, Config.DragonDisplayName(dragon)))
	end
	local foes = {}
	for _, e in ipairs(stage.enemies) do
		table.insert(foes, Battle.NewFighter(e[1], e[2]))
	end
	local state = Battle.New(mine, foes)
	prof.battle = { state = state, stageId = stage.id, rng = Random.new() }
	return true, nil, { stageId = stage.id, battle = Battle.Snapshot(state) }
end

-- Récompense d'une victoire : entière la première fois, puis une part réduite au plus une fois
-- toutes les BattleRepeatCooldown secondes (sinon rejouer un combat facile rapporterait plus que l'île).
local function reward(player, data, stage, t)
	local last = data.campaign[stage.id]
	local gold, xp, first
	if last == nil then
		gold, xp, first = stage.gold, stage.xp, true
	elseif t - last >= Config.BattleRepeatCooldown then
		gold = math.floor(stage.gold * Config.BattleRepeatReward)
		xp = math.floor(stage.xp * Config.BattleRepeatReward)
	else
		return { gold = 0, xp = 0, wait = math.ceil(Config.BattleRepeatCooldown - (t - last)) }
	end
	data.campaign[stage.id] = t
	data.gold += gold
	Progression.AddXp(player, data, xp)
	return { gold = gold, xp = xp, first = first }
end

function Actions.battleMove(player, prof, t, moveId)
	local b = prof.battle
	if not b then
		return false, "No battle in progress.", { gone = true }
	end
	-- Le client anime chaque tour avant de pouvoir rejouer : un rythme plus rapide ne peut venir que d'un
	-- script. L'attente est sur prof, pas sur le combat : recommencer ou abandonner ne l'efface pas. Le coup
	-- est refusé avant d'être joué : rien ne change, et il peut être renvoyé à l'heure.
	local clock = BattleService.Clock()
	local wait = (prof.nextMoveAt or clock) - clock
	if wait > 0 then
		return false, "Too fast! Wait for the turn to finish.", { wait = wait }
	end
	local events = Battle.Resolve(b.state, moveId, b.rng)
	if not events then
		return false, "This move isn't ready yet."
	end
	prof.nextMoveAt = clock + Battle.PlayTime(events) - Config.BattlePaceTolerance
	local payload = { events = events, battle = Battle.Snapshot(b.state) }
	if b.state.over then
		prof.battle = nil
		if b.state.winner == "player" then
			payload.reward = reward(player, prof.data, Config.CampaignById[b.stageId], t)
			QuestService.Track(player, prof.data, "battlesWon")
			payload.dirty = true
		end
	end
	return true, nil, payload
end

function Actions.forfeitBattle(player, prof, t)
	prof.battle = nil
	return true
end

return BattleService
