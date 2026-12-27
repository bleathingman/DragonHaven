--!strict
-- Dragon Haven : effets sonores (2D, côté client). La table des sons est dans SoundList.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("DragonHaven"):WaitForChild("Config"))
local Audio = require(script.Parent:WaitForChild("Audio"))
local AudioRules = require(script.Parent:WaitForChild("AudioRules"))
local SoundList = require(script.Parent:WaitForChild("SoundList"))

local Sfx = {}

local CRIES = { "babyCry", "juvenileCry", "adultGrowl" } -- par stade
local WING_SPEEDS = { 1.1, 0.9, 0.75 }
local FIRST = { "click", "menuOpen", "menuClose", "deny", "coins" } -- chargés dès l'arrivée

local players: { [string]: AudioPlayer } = {}
local lastPlayed: { [string]: number } = {} -- par son (ou par groupe partagé)
local turns: { [string]: number } = {} -- invalide les lectures dépassées (rejoué ou arrêté)

local function playerFor(name: string): AudioPlayer
	local player = players[name]
	if not player then
		player = Audio.Player("effects", name, SoundList.effects[name])
		players[name] = player
	end
	return player
end

local function turnOf(name: string): number
	turns[name] = (turns[name] or 0) + 1
	return turns[name]
end

local function start(name: string, def: SoundList.Def, speed: number)
	local player = playerFor(name)
	local turn = turnOf(name)
	task.spawn(function()
		-- un son qui arrive plus d'une seconde trop tard n'est pas joué
		if not Audio.WaitReady(player, 1) then
			return
		end
		for i = 1, def.times or 1 do
			if turns[name] ~= turn then
				return
			end
			player.PlaybackSpeed = speed
			player.TimePosition = 0
			if def.cut then
				Audio.Fade(player, def.volume, 0) -- annule le fondu de la lecture précédente
			end
			player:Play()
			if i < (def.times or 1) then
				task.wait(0.3)
			end
		end
		local cut = def.cut
		if cut then
			task.wait(cut / speed * 0.7)
			if turns[name] == turn then
				Audio.Fade(player, 0, cut / speed * 0.3)
			end
		end
	end)
end

-- Joue un son ; speed change la hauteur (1 = normal). Rejouer un son le relance depuis le début.
function Sfx.Play(name: string, speed: number?)
	local def = SoundList.effects[name]
	if not def then
		return
	end
	local key, now = def.share or name, os.clock()
	if not AudioRules.canPlay(lastPlayed[key], now, def.gap or 0.08) then
		return
	end
	lastPlayed[key] = now
	local vary = def.vary or 0.04
	start(name, def, (def.speed or 1) * (speed or 1) * (1 + vary * (2 * math.random() - 1)))
	if def.duck then
		Audio.Duck(def.duck)
	end
end

function Sfx.Stop(name: string)
	turnOf(name)
	local player = players[name]
	if player then
		player:Stop()
	end
end

-- Cri d'un dragon et battement d'ailes, d'après son niveau
function Sfx.Cry(level: number)
	Sfx.Play(CRIES[Config.StageIndex(level)])
end

function Sfx.Wings(level: number)
	Sfx.Play("wings", WING_SPEEDS[Config.StageIndex(level)])
end

-- Les sons les plus courants tout de suite, les autres un par un quelques secondes après l'arrivée
for _, name in FIRST do
	playerFor(name)
end
task.delay(5, function()
	for name in SoundList.effects do
		playerFor(name)
		task.wait(0.2)
	end
end)

return Sfx
