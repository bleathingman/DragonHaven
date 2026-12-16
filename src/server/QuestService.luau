-- Dragon Haven : quêtes du jour et succès.
-- Les autres services appellent QuestService.Track(player, data, stat, n) quand le joueur fait quelque
-- chose (nourrir, récolter, gagner un combat…) : le compteur data.stats[stat] augmente, ce qui fait
-- avancer les quêtes du jour (progression = compteur - compteur au tirage) et les succès.
-- Les récompenses (gemmes, or) se réclament ensuite depuis le menu des quêtes.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("DragonHaven"):WaitForChild("Config"))
local Net = require(script.Parent:WaitForChild("Net"))
local Progression = require(script.Parent:WaitForChild("Progression"))

local QuestService = {}
local Actions = {}
QuestService.Actions = Actions

local rng = Random.new()

-- Nouveau jour (minuit UTC) : 3 quêtes tirées au hasard, comptées à partir des compteurs actuels.
-- Renvoie true si la liste a changé.
function QuestService.Refresh(data, t)
	local today = Config.Today(t)
	if data.quests.day == today then
		return false
	end
	local pool = table.clone(Config.QuestPool)
	local level = Progression.PlayerLevel(data)
	local list = {}
	for _ = 1, math.min(Config.DailyQuestCount, #pool) do
		local def = table.remove(pool, rng:NextInteger(1, #pool))
		local target = type(def.target) == "function" and def.target(level) or def.target
		table.insert(list, { id = def.id, base = data.stats[def.stat] or 0, target = target, claimed = false })
	end
	data.quests = { day = today, list = list, bonus = false }
	return true
end

-- Le joueur a fait quelque chose : compteur augmenté, message si une quête du jour vient d'être finie
function QuestService.Track(player, data, stat, amount)
	amount = amount or 1
	local before = {}
	for i, q in ipairs(data.quests.list) do
		before[i] = Config.QuestProgress(data, q) >= q.target
	end
	data.stats[stat] = (data.stats[stat] or 0) + amount
	for i, q in ipairs(data.quests.list) do
		if not before[i] and not q.claimed and Config.QuestProgress(data, q) >= q.target then
			Net.Notify(player, "📜 Quest complete: " .. Config.QuestText(q) .. "! Claim it in Quests.", "level")
		end
	end
end

function Actions.claimQuest(player, prof, t, index)
	local data = prof.data
	QuestService.Refresh(data, t)
	local q = type(index) == "number" and data.quests.list[index]
	if not q then
		return false, "This quest has changed. Check your new quests!"
	end
	if q.claimed then
		return false, "Already claimed."
	end
	if Config.QuestProgress(data, q) < q.target then
		return false, "This quest isn't finished yet."
	end
	local def = Config.QuestById[q.id]
	local gold = Config.QuestGold(Progression.PlayerLevel(data))
	q.claimed = true
	data.gems += def.gems
	data.gold += gold
	return true, "+" .. def.gems .. " 💎  +" .. gold .. " 💰"
end

function Actions.claimDailyBonus(player, prof, t)
	local data = prof.data
	QuestService.Refresh(data, t)
	local quests = data.quests
	if quests.bonus then
		return false, "Already claimed today."
	end
	for _, q in ipairs(quests.list) do
		if not q.claimed then
			return false, "Claim all of today's quests first."
		end
	end
	quests.bonus = true
	data.gems += Config.DailyBonusGems
	return true, "Daily bonus: +" .. Config.DailyBonusGems .. " 💎"
end

function Actions.claimAchievement(player, prof, t, id)
	local data = prof.data
	local ach = type(id) == "string" and Config.AchievementById[id]
	if not ach then
		return false
	end
	local tier, goal = Config.AchievementNext(data, ach)
	if not goal then
		return false, "All tiers done!"
	end
	if Config.AchievementValue(data, ach) < goal then
		return false, "Not reached yet."
	end
	local gems = Config.AchievementGems[tier] or Config.AchievementGems[#Config.AchievementGems]
	data.achievements[ach.id] = tier
	data.gems += gems
	return true, "🏆 " .. ach.name .. " " .. string.rep("★", tier) .. "  +" .. gems .. " 💎"
end

return QuestService
