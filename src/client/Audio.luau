--!strict
-- Dragon Haven : le mélangeur (API Audio). AudioPlayer → AudioFader du groupe → AudioDeviceOutput.
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local AudioRules = require(script.Parent:WaitForChild("AudioRules"))
local SoundList = require(script.Parent:WaitForChild("SoundList"))

local Audio = {}

-- réglages du joueur, enregistrés par le serveur ; muet tant qu'ils ne sont pas arrivés (Audio.Load)
local settings = { music = 0, sounds = 0 }
local ducks = 0 -- fanfares en cours

local function wire(source: Instance, target: Instance)
	local link = Instance.new("Wire")
	link.SourceInstance = source
	link.TargetInstance = target
	link.Parent = source
end

local output = Instance.new("AudioDeviceOutput")
output.Name = "DH_AudioOutput"
output.Parent = SoundService

local faders: { [string]: AudioFader } = {}
for _, group in { "music", "ambience", "effects" } do
	local fader = Instance.new("AudioFader")
	fader.Name = "DH_Fader_" .. group
	fader.Volume = 0
	fader.Parent = SoundService
	wire(fader, output)
	faders[group] = fader
end

-- Crée le lecteur d'un son (il se charge aussitôt)
function Audio.Player(group: string, name: string, def: SoundList.Def): AudioPlayer
	local player = Instance.new("AudioPlayer")
	player.Name = "DH_" .. name
	player.Asset = "rbxassetid://" .. string.format("%.0f", def.id)
	player.Volume = def.volume
	player.Parent = SoundService
	wire(player, faders[group])
	return player
end

-- Attend le chargement ; false si le son n'est toujours pas prêt (on reste alors muet)
function Audio.WaitReady(player: AudioPlayer, timeout: number): boolean
	local limit = os.clock() + timeout
	while not player.IsReady and os.clock() < limit do
		task.wait(0.05)
	end
	return player.IsReady
end

-- Change un volume en douceur ; un lecteur descendu à 0 est arrêté (il garde sa position)
function Audio.Fade(target: AudioPlayer | AudioFader, volume: number, seconds: number)
	local tween = TweenService:Create(target, TweenInfo.new(seconds, Enum.EasingStyle.Linear), { Volume = volume })
	if volume == 0 and target:IsA("AudioPlayer") then
		tween.Completed:Once(function(state)
			if state == Enum.PlaybackState.Completed then
				target:Stop()
			end
		end)
	end
	tween:Play()
end

local function apply(seconds: number)
	for group, fader in faders do
		Audio.Fade(fader, AudioRules.groupVolume(settings, group, ducks > 0), seconds)
	end
end

-- Réglage « music » ou « sounds » (effets et ambiance), de 0 à 1
function Audio.Set(name: "music" | "sounds", value: number)
	settings[name] = math.clamp(value, 0, 1)
	apply(0.2)
end

function Audio.Get(name: "music" | "sounds"): number
	return settings[name]
end

-- Réglages reçus à l'arrivée
function Audio.Load(saved: { music: number, sounds: number }?)
	settings.music = if saved then saved.music else 1
	settings.sounds = if saved then saved.sounds else 1
	apply(0.5)
end

-- Baisse la musique le temps d'une fanfare
function Audio.Duck(seconds: number)
	ducks += 1
	apply(0.3)
	task.delay(seconds, function()
		ducks -= 1
		apply(1)
	end)
end

return Audio
