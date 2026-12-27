--!strict
-- Dragon Haven : l'ambiance de l'endroit où se trouve le joueur (vent et oiseaux, mer, lave…).
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("DragonHaven"):WaitForChild("Config"))
local Audio = require(script.Parent:WaitForChild("Audio"))
local AudioRules = require(script.Parent:WaitForChild("AudioRules"))
local SoundList = require(script.Parent:WaitForChild("SoundList"))

local Ambience = {}

local FADE = 2

local enabled = true
local players: { [string]: AudioPlayer } = {}
local active: { [string]: boolean } = {}

-- Repères des îles des joueurs (ceux que le client a reçus)
local function plotFrames(): { CFrame }
	local frames = {}
	local world = workspace:FindFirstChild("DragonHaven")
	local plots = world and world:FindFirstChild("Plots")
	for _, plot in if plots then plots:GetChildren() else {} do
		local origin = plot:FindFirstChild("Origin")
		if origin and origin:IsA("BasePart") then
			table.insert(frames, origin.CFrame)
		end
	end
	return frames
end

-- Fermes : repérées par leur panneau (PlotService, attribut LiveKind)
local function farmSpots(): { Vector3 }
	local spots = {}
	for _, label in CollectionService:GetTagged("DH_LiveLabel") do
		local gui = label.Parent
		local holder = gui and gui.Parent
		if label:GetAttribute("LiveKind") == "farm" and holder then
			if holder:IsA("BasePart") then
				table.insert(spots, holder.Position)
			elseif holder:IsA("Attachment") then
				table.insert(spots, holder.WorldPosition)
			end
		end
	end
	return spots
end

local function update()
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local wanted: { string } = {}
	if enabled and root and root:IsA("BasePart") then
		wanted = AudioRules.ambienceAt(root.Position, plotFrames(), farmSpots(), Config.Islands, Config.GridCell)
	end
	for name, def in SoundList.ambience do
		local on = table.find(wanted, name) ~= nil
		if on ~= (active[name] == true) then
			active[name] = on
			local player = players[name]
			if not player then -- seules les ambiances entendues sont chargées
				player = Audio.Player("ambience", name, def)
				player.Looping = true
				player.Volume = 0
				players[name] = player
			end
			if on and not player.IsPlaying then
				player:Play()
			end
			Audio.Fade(player, if on then def.volume else 0, FADE)
		end
	end
end

-- Coupée pendant un combat
function Ambience.SetEnabled(value: boolean)
	enabled = value
	update()
end

function Ambience.Start()
	task.spawn(function()
		while true do
			update()
			task.wait(1)
		end
	end)
end

return Ambience
