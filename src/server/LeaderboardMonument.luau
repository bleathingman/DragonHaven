-- Dragon Haven : pose le monument des classements sur l'île centrale, avec son invite.
-- L'invite n'a pas de propriétaire (DH_Owner) : elle marche pour tout le monde. Le client la traite
-- d'après DH_Action = "leaderboard".
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("DragonHaven")
local BuildingBuilder = require(Shared:WaitForChild("BuildingBuilder"))
local LeaderboardBuilder = require(Shared:WaitForChild("LeaderboardBuilder"))

local LeaderboardMonument = {}

-- Entre deux ponts et deux chênes, face au centre (sol du hub à y = 4)
local ANGLE, RADIUS, GROUND = math.rad(330), 40, 4

function LeaderboardMonument.Place()
	local spot = Vector3.new(math.cos(ANGLE) * RADIUS, GROUND, math.sin(ANGLE) * RADIUS)
	local monument = BuildingBuilder.BuildLeaderboard()
	monument:PivotTo(CFrame.lookAt(spot, Vector3.new(0, GROUND, 0)))

	local att = Instance.new("Attachment")
	att.Name = "DH_Prompt"
	att.Parent = monument.PrimaryPart
	local prompt = Instance.new("ProximityPrompt")
	prompt.ObjectText = "Dragon Haven Rankings"
	prompt.ActionText = "View"
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 14
	prompt.RequiresLineOfSight = false
	prompt:SetAttribute("DH_Action", "leaderboard")
	prompt.Parent = att

	monument.Parent = workspace:WaitForChild("DragonHaven"):WaitForChild("Hub")
	att.WorldPosition = monument:GetPivot() * LeaderboardBuilder.PromptSpot
	return monument
end

return LeaderboardMonument
