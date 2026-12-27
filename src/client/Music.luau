--!strict
-- Dragon Haven : la musique. Un seul point d'entrée : Music.Set("day" | "sanctuary" | "battle" | "boss" | "none").
local Audio = require(script.Parent:WaitForChild("Audio"))
local AudioRules = require(script.Parent:WaitForChild("AudioRules"))
local SoundList = require(script.Parent:WaitForChild("SoundList"))

local Music = {}

local FADE = 1.5

local context = "none"
local turn = 0 -- change à chaque nouvelle demande : les attentes en cours abandonnent
local players: { [string]: AudioPlayer } = {}
local queue: { string } = {} -- morceaux de jour à venir
local song: string? -- morceau de jour en cours (gardé pendant un combat)
local lastSong: string?
local broken: { [string]: boolean } = {} -- morceaux de jour qui ne se chargent pas
local start: (number) -> ()

local function playerFor(name: string): AudioPlayer
	local player = players[name]
	if not player then
		player = Audio.Player("music", name, SoundList.music[name])
		player.Volume = 0
		player.Looping = string.sub(name, 1, 3) ~= "day"
		players[name] = player
		-- fin d'un morceau de jour : 20 à 40 s de silence, puis le suivant
		player.Ended:Connect(function()
			if song ~= name then
				return
			end
			song = nil
			if context ~= "day" then -- fini pendant le fondu vers un combat
				return
			end
			turn += 1
			local mine = turn
			task.delay(math.random(20, 40), function()
				if turn == mine then
					start(mine)
				end
			end)
		end)
	end
	return player
end

local function nextSong(): string?
	if #queue == 0 then
		local names = {}
		for _, name in { "day1", "day2", "day3" } do
			if not broken[name] then
				table.insert(names, name)
			end
		end
		queue = AudioRules.shuffle(names, lastSong, math.random)
	end
	return table.remove(queue, 1)
end

function start(mine: number)
	local name = context
	if context == "day" then
		if not song then
			song = nextSong()
			lastSong = song
			if not song then -- aucun ne s'est chargé (connexion lente) : on réessaie dans une minute
				table.clear(broken)
				task.delay(60, function()
					if turn == mine then
						start(mine)
					end
				end)
				return
			end
			playerFor(song).TimePosition = 0
		end
		name = song :: string
	end
	local player = playerFor(name)
	if context ~= "day" and not player.IsPlaying then
		player.TimePosition = 0
	end
	local ready = Audio.WaitReady(player, 8)
	if turn ~= mine then
		return
	end
	if ready then
		player:Play()
		Audio.Fade(player, SoundList.music[name].volume, FADE)
	elseif context == "day" then
		broken[name], song = true, nil
		start(mine)
	end
end

function Music.Set(wanted: string)
	if wanted == context then
		return
	end
	context = wanted
	turn += 1
	for _, player in players do
		if player.IsPlaying then
			Audio.Fade(player, 0, FADE)
		end
	end
	if wanted == "day" or SoundList.music[wanted] then
		task.spawn(start, turn)
	end
end

return Music
