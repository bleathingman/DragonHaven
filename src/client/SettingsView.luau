-- Dragon Haven : réglages du son (musique ; effets et ambiance). Le son change tout de suite, puis le choix est envoyé au serveur.
local Audio = require(script.Parent:WaitForChild("Audio"))
local UI = require(script.Parent:WaitForChild("UI"))

local C = UI.C
local LEVELS = { { "Off", 0 }, { "Low", 0.5 }, { "High", 1 } }

local SettingsView = {}
local kit

function SettingsView.Init(k)
	kit = k
end

-- Un seul envoi à la fois, un peu après le dernier toucher : le dernier choix est toujours envoyé
local sending, changed = false, false
local function save()
	changed = true
	if sending then
		return
	end
	sending = true
	task.spawn(function()
		local failures = 0
		while changed and failures < 5 do
			task.wait(0.5)
			changed = false
			local res = kit.request("setSettings", Audio.Get("music"), Audio.Get("sounds"))
			if res and res.ok then
				failures = 0
			else
				changed = true
				failures += 1
			end
		end
		sending = false
	end)
end

local function row(title, name)
	kit.addText(title, C.white, 20)
	local specs = {}
	for i, level in LEVELS do
		specs[i] = {
			text = level[1],
			color = Audio.Get(name) == level[2] and C.green or C.blue,
			onClick = function()
				Audio.Set(name, level[2])
				save()
				kit.rerender()
			end,
		}
	end
	kit.addButtons(specs)
end

local function view()
	row("🎵 Music", "music")
	row("🔊 Sounds", "sounds")
end

function SettingsView.Open()
	kit.openView("⚙️ Settings", C.blue, view)
end

return SettingsView
