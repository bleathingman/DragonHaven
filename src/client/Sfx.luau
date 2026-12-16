--!strict
-- Dragon Haven : sons d'interface (2D, côté client), avec l'API Audio moderne :
-- AudioPlayer → Wire → AudioDeviceOutput, créés une fois dans SoundService.
-- Sons gratuits du Creator Store, publiés par les partenaires sous licence de Roblox
-- (ProSoundEffects, APM Music), utilisables dans tous les jeux.
local SoundService = game:GetService("SoundService")

local SOUNDS = {
	crack = { asset = "rbxassetid://9113959343", volume = 0.9 }, -- Crack Egg Crunchy 11 (ProSoundEffects)
	twinkle = { asset = "rbxassetid://9116396069", volume = 0.6 }, -- Pixie Dust Twinkles 2 (ProSoundEffects)
	fanfare = { asset = "rbxassetid://1839881844", volume = 0.5 }, -- Spinning Around (b) (APM Music)
}

local Sfx = {}

local output = Instance.new("AudioDeviceOutput")
output.Name = "DH_SfxOutput"
output.Parent = SoundService

local players: { [string]: AudioPlayer } = {}
for name, def in SOUNDS do
	local player = Instance.new("AudioPlayer")
	player.Name = "DH_Sfx_" .. name
	player.Asset = def.asset -- chargé tout de suite (AutoLoad) pour jouer sans délai
	player.Volume = def.volume
	player.Parent = SoundService
	local wire = Instance.new("Wire")
	wire.SourceInstance = player
	wire.TargetInstance = output
	wire.Parent = player
	players[name] = player
end

-- Joue un son ; speed change la hauteur (1 = normal). Rejouer un son le relance depuis le début.
function Sfx.Play(name: string, speed: number?)
	local player = players[name]
	if not player then
		return
	end
	player.PlaybackSpeed = speed or 1
	player.TimePosition = 0
	player:Play()
end

function Sfx.Stop(name: string)
	local player = players[name]
	if player then
		player:Stop()
	end
end

return Sfx
