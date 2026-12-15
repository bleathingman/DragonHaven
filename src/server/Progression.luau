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
		local reward = 0
		for lvl = before + 1, after do
			reward += 100 * lvl
		end
		data.gold += reward
		Net.Notify(player, string.format("⭐ Level %d! +%d 💰", after, reward), "level")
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
