-- Dragon Haven : expérience du joueur, récompenses de niveau et classement (leaderstats).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("DragonHaven"):WaitForChild("Config"))
local Net = require(script.Parent:WaitForChild("Net"))

local Progression = {}

function Progression.PlayerLevel(data)
	return (Config.LevelFromXp(data.xp))
end

function Progression.AddXp(player, data, amount)
	local before = Config.LevelFromXp(data.xp)
	data.xp += amount
	local after = Config.LevelFromXp(data.xp)
	if after > before then
		-- récompense : or et gemmes par niveau gagné, plus ce qui se débloque (œufs, habitats, terrains)
		local reward, unlocks = 0, {}
		for lvl = before + 1, after do
			reward += 100 * lvl
			table.move(Config.UnlocksAt(lvl), 1, #Config.UnlocksAt(lvl), #unlocks + 1, unlocks)
		end
		local gems = Config.LevelUpGems * (after - before)
		data.gold += reward
		data.gems = (data.gems or 0) + gems
		local text = string.format("⭐ Level %d! +%d 💰 +%d 💎", after, reward, gems)
		if #unlocks > 0 then
			text ..= " · Unlocked: " .. table.concat(unlocks, ", ")
		end
		Net.Notify(player, text, "level")
	end
end

function Progression.MakeLeaderstats(player)
	local ls = Instance.new("Folder")
	ls.Name = "leaderstats"
	local lvl = Instance.new("IntValue")
	lvl.Name = "Level"
	lvl.Value = 1
	lvl.Parent = ls
	local dragons = Instance.new("IntValue")
	dragons.Name = "Dragons"
	dragons.Parent = ls
	ls.Parent = player
end

function Progression.UpdateLeaderstats(player, data)
	local ls = player:FindFirstChild("leaderstats")
	if not ls then
		return
	end
	ls.Level.Value = Progression.PlayerLevel(data)
	local n = 0
	for _ in pairs(data.dragons) do
		n += 1
	end
	ls.Dragons.Value = n
end

return Progression
