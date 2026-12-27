-- Dragon Haven : menu des classements mondiaux (monument de l'île centrale).
-- Tout vient du serveur (action « leaderboard ») : ce menu ne calcule ni score ni rang. Il garde les dernières
-- réponses, car l'affichage est refait à chaque nouvel état du joueur et ne doit rien redemander.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("DragonHaven"):WaitForChild("Config"))
local UI = require(script.Parent:WaitForChild("UI"))
local Layout = require(script.Parent:WaitForChild("Layout"))
local ProfileView = require(script.Parent:WaitForChild("ProfileView"))

local LeaderboardView = {}

local C, D = UI.C, UI.D
local new, label, corner, outline = UI.new, UI.label, UI.corner, UI.outline
local MUTED = C.muted
local LEFT, RIGHT = Enum.TextXAlignment.Left, Enum.TextXAlignment.Right
local HEADER = Color3.fromRGB(110, 75, 215)
local TAB = Color3.fromRGB(78, 82, 120)
local LIVE = Color3.fromRGB(110, 215, 255) -- carte du joueur : couleur à part, ce n'est pas une ligne du classement
local WARNING = Color3.fromRGB(255, 190, 110)
local SAMPLE = Color3.fromRGB(255, 205, 60) -- bandeau de l'aperçu dans Studio
local MEDALS = { Color3.fromRGB(240, 196, 84), Color3.fromRGB(190, 200, 214), Color3.fromRGB(205, 142, 96) } -- or, argent, bronze

local FRESH = 20 -- s : une réponse plus récente est réaffichée sans rien redemander
local DEBOUNCE = 0.25 -- s : des clics rapides ne donnent qu'une demande, celle du dernier
local BUDGET, WINDOW = 10, 10 -- demandes au plus par période (s) ; le serveur en refuse plus de 12
local REFRESH = 60 -- s : menu laissé ouvert
local SOON = 6 -- s : noms ou rang encore en route, ou classement en cours de lecture
local SOON_TRIES = 8 -- ensuite, on repasse au rythme normal

local kit
local category, page = Config.Leaderboards[1].id, 1
local replies = {} -- "catégorie:page" -> { reply, at (os.clock), failing : le classement montré n'a pas pu être relu }
local failed = false -- la dernière demande n'a rien donné et il n'y a rien à montrer
local preview = false -- le serveur envoie des exemples (Studio) : tout est alors annoncé comme tel
local waiting = false -- demande en cours pour ce qui est affiché
local request = 0 -- numéro de la dernière demande : une réponse en retard est ignorée
local soonTries = 0
local sent = {} -- heures des dernières demandes

----------------------------------------------------------------------
-- Demandes
----------------------------------------------------------------------

local render, ask

local function key()
	return category .. ":" .. page
end

local function hasRows(reply)
	return reply.state == "ready" or reply.state == "empty"
end

-- Attend qu'une demande de plus reste sous la limite du serveur
local function takeTurn()
	while true do
		local clock = os.clock()
		while sent[1] and clock - sent[1] >= WINDOW do
			table.remove(sent, 1)
		end
		if #sent < BUDGET then
			return
		end
		task.wait(WINDOW - (clock - sent[1]))
	end
end

local function isCurrent(mine)
	return mine == request and kit.isView(render)
end

-- Redemande plus tard, si le menu montre encore la même chose
local function planRefresh()
	local mine = request
	local entry = replies[key()]
	local reply = entry and entry.reply
	-- une liste périmée est déjà relue par le serveur ; en panne, inutile d'insister
	local renewing = reply and reply.stale and not entry.failing
	local soon = reply and (renewing or reply.state == "loading" or reply.namesPending or (reply.me and reply.me.state == "finding"))
	local delay = REFRESH
	if not soon then
		soonTries = 0
	elseif soonTries < SOON_TRIES then
		soonTries += 1
		delay = SOON
	end
	task.delay(delay, function()
		if isCurrent(mine) then
			ask(0)
		end
	end)
end

-- Demande la page affichée après delay secondes
function ask(delay)
	request += 1
	local mine = request
	waiting = true
	task.spawn(function()
		task.wait(delay)
		local reply
		for try = 1, 3 do
			takeTurn()
			if not isCurrent(mine) then
				return
			end
			table.insert(sent, os.clock())
			local res = kit.request("leaderboard", category, page)
			if not isCurrent(mine) then
				return
			end
			if res and res.ok and type(res.data) == "table" then
				reply = res.data
				break
			end
			-- connexion perdue, ou demande refusée car trop rapprochée d'une autre action
			task.wait(try)
			if not isCurrent(mine) then
				return
			end
		end

		waiting = false
		local entry = replies[key()]
		if reply and reply.state == "ready" and page > reply.pages then
			page = reply.pages -- le classement a raccourci
			ask(0)
			return
		end
		if reply then
			preview = reply.mode == "preview"
		end
		if reply and (hasRows(reply) or preview or not (entry and hasRows(entry.reply))) then
			replies[key()] = { reply = reply, at = os.clock(), failing = reply.failing == true }
		elseif entry and hasRows(entry.reply) then
			entry.failing = true -- on garde le dernier classement reçu, avec sa date
		else
			replies[key()] = nil -- « Loading… » n'est plus vrai
		end
		failed = replies[key()] == nil
		kit.rerender()
		planRefresh()
	end)
end

local function show(newCategory, newPage)
	category, page = newCategory, newPage
	failed, soonTries = false, 0
	request += 1
	local entry = replies[key()]
	if entry and hasRows(entry.reply) and not entry.failing and not entry.reply.stale and os.clock() - entry.at < FRESH then
		waiting = false
		planRefresh()
	else
		ask(DEBOUNCE)
	end
	kit.content.CanvasPosition = Vector2.zero
	kit.render()
end

local function retry()
	if not waiting then
		replies[key()], failed, soonTries = nil, false, 0
		ask(DEBOUNCE)
		kit.render()
	end
end

----------------------------------------------------------------------
-- Textes
----------------------------------------------------------------------

local function commas(n)
	local text = string.format("%.0f", n)
	local count
	repeat
		text, count = string.gsub(text, "^(%d+)(%d%d%d)", "%1,%2")
	until count == 0
	return text
end

-- Grand nombre court : 1234567 -> 1.2M (arrondi vers le bas)
local function compact(n)
	for _, unit in ipairs({ { 1e12, "T" }, { 1e9, "B" }, { 1e6, "M" }, { 1e4, "k", 1e3 } }) do
		if n >= unit[1] then
			local size = unit[3] or unit[1]
			return string.format("%.1f", math.floor(n / size * 10) / 10) .. unit[2]
		end
	end
	return commas(n)
end

local function ago(at)
	local seconds = math.max(0, kit.now() - at)
	if seconds < 60 then
		return "just now"
	elseif seconds < 3600 then
		return math.floor(seconds / 60) .. " min ago"
	end
	return math.floor(seconds / 3600) .. " h ago"
end

-- Score d'une ligne ou de la carte : valeur principale, précision, et avancement dans le niveau (0 à 1) ou nil
local function scoreTexts(score)
	if category == "level" then
		local _, into, need = Config.LevelFromXp(score.xp)
		if into >= need then -- niveau maximum : l'XP continue de monter
			return "Lv " .. score.level, compact(score.xp) .. " XP", 1
		end
		return "Lv " .. score.level, compact(into) .. " / " .. compact(need) .. " XP", into / need
	elseif category == "collection" then
		return score.count .. " / " .. #Config.DragonOrder, "species", nil
	end
	return commas(score.count), score.count == 1 and "win" or "wins", nil
end

-- Carte du joueur : rang, phrase (texte ou fonction), mention sous le rang (facultative)
local function ownTexts(reply)
	local me = reply and reply.me
	if not reply or reply.state == "loading" and (not me or me.state == "unknown") then
		return "–", failed and "Your rank can't be shown right now." or "Looking for your rank…"
	elseif not me or me.state == "unknown" then
		return "–", "Your rank isn't available right now."
	elseif reply.state == "empty" and me.state == "ranked" then
		return "–", "Your score isn't in this ranking yet." -- écrit à la prochaine sauvegarde
	elseif me.state == "ranked" then
		return "#" .. commas(me.rank), function()
			return "Your rank, checked " .. ago(me.asOf)
		end
	elseif me.state == "approximate" then
		return "#" .. commas(me.rank), function()
			return "Approximate rank, checked " .. ago(me.asOf)
		end, "approx."
	elseif me.state == "below" then
		return commas(me.limit) .. "+", function()
			return "Below the top " .. commas(me.limit) .. ", checked " .. ago(me.asOf)
		end
	elseif me.state == "finding" then
		return "…", "Finding your rank…"
	elseif me.state == "unscored" then
		return "–", "Win a battle to enter this ranking!"
	end
	return "–", "Your save isn't loaded, so you can't be ranked."
end

----------------------------------------------------------------------
-- Barre fixe : catégories, carte du joueur, date et pages
----------------------------------------------------------------------

-- Portrait d'un vrai joueur ; un exemple n'a pas de compte (UserId 0) et montre un dragon
local function portrait(parent, userId, size, x)
	if userId > 0 then
		ProfileView.Avatar(parent, userId, size, UDim2.new(0, x, 0.5, 0), Vector2.new(0, 0.5))
	else
		local icon = label({ AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, x, 0.5, 0), Size = UDim2.fromOffset(size, size), BackgroundTransparency = 0,
			BackgroundColor3 = TAB, Text = "🐉", TextSize = math.floor(size * 0.55), Parent = parent })
		corner(size / 2).Parent = icon
		outline(3, D.edge).Parent = icon
	end
end

local function ownCard(bar, reply, y, order)
	local narrow = kit.layout().kind == "portrait"
	local card = new("Frame", { Position = UDim2.fromOffset(2, y), Size = UDim2.new(1, -4, 0, narrow and 80 or 62), BackgroundColor3 = Color3.fromRGB(30, 58, 92),
		LayoutOrder = order or 0, Parent = bar }, { corner(14), outline(3, LIVE) })
	local rank, sentence, note = ownTexts(reply)
	label({ Position = UDim2.fromOffset(6, 0), Size = UDim2.new(0, 72, 1, note and -16 or 0), Text = rank, TextSize = #rank > 5 and 19 or 24, TextColor3 = LIVE, Stroke = 2, Parent = card })
	if note then
		label({ Position = UDim2.fromOffset(6, 37), Size = UDim2.fromOffset(72, 16), Text = note, TextSize = 14, TextColor3 = LIVE, Parent = card })
	end
	portrait(card, preview and 0 or kit.userId, 44, 84)
	label({ Position = UDim2.fromOffset(138, 5), Size = UDim2.new(1, narrow and -146 or -260, 0, 22), Text = preview and "You (sample)" or "You", TextSize = 19, TextXAlignment = LEFT, Stroke = 2, Parent = card })
	local text = label({ Position = UDim2.fromOffset(138, 26), Size = UDim2.new(1, narrow and -146 or -274, 0, narrow and 50 or 32), Text = "", TextSize = 15, TextColor3 = MUTED, TextWrapped = true,
		TextXAlignment = LEFT, TextYAlignment = Enum.TextYAlignment.Top, Parent = card })
	if type(sentence) == "function" then
		kit.dynamicText(text, sentence)
	else
		text.Text = sentence
	end
	-- score en direct : il peut être en avance sur la ligne du joueur dans la liste
	local me = reply and reply.me
	if me and (me.count or me.xp) and not narrow then
		local main, unit = scoreTexts(me)
		label({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 4), Size = UDim2.fromOffset(110, 15), Text = preview and "SAMPLE SCORE" or "LIVE SCORE", TextSize = 14, TextColor3 = LIVE,
			TextXAlignment = RIGHT, Parent = card })
		label({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 18), Size = UDim2.fromOffset(110, 24), Text = main, TextSize = 21, TextXAlignment = RIGHT,
			Stroke = 2, Parent = card })
		label({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 42), Size = UDim2.fromOffset(140, 16), Text = unit, TextSize = 15, TextColor3 = MUTED,
			TextXAlignment = RIGHT, Parent = card })
	end
end

-- Sur téléphone en paysage : compact, dans la colonne ou dans une rangée du contenu
local function pager(bar, pages, y)
	local width = kit.layout().split and 46 or 56
	local gap = kit.layout().split and -94 or -138
	for _, side in ipairs({ { "◀", -1, gap }, { "▶", 1, -2 } }) do
		local target = page + side[2]
		local button = UI.makeButton(bar, {
			text = side[1], textSize = 20, size = UDim2.fromOffset(width, kit.tall(40)), color = HEADER, enabled = target >= 1 and target <= pages,
			onClick = function()
				show(category, target)
			end,
		})
		button.AnchorPoint = Vector2.new(1, 0)
		button.Position = UDim2.new(1, side[3], 0, y)
	end
	label({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -width - 4, 0, y), Size = UDim2.fromOffset(kit.layout().split and 44 or 76, kit.tall(40)),
		Text = page .. " / " .. pages, TextSize = kit.layout().split and 14 or 18, Stroke = 2, Parent = bar })
end

local function sampleBanner(parent, order)
	local banner = label({ Position = UDim2.fromOffset(2, 2), Size = UDim2.new(1, -4, 0, 30), BackgroundTransparency = 0, BackgroundColor3 = SAMPLE, Text = "STUDIO PREVIEW — SAMPLE DATA",
		TextSize = kit.layout().compact and 15 or 18, TextColor3 = D.edge, LayoutOrder = order or 0, Parent = parent })
	corner(10).Parent = banner
end

local function categoryButton(parent, board, size, position)
	UI.makeButton(parent, {
		text = board.name, textSize = 16, size = size, color = board.id == category and HEADER or TAB,
		onClick = function()
			if board.id ~= category then
				show(board.id, 1)
			end
		end,
	}).Position = position
end

local function updated(entry, reply, parent, position, size, order)
	local date = label({ Position = position, Size = size, Text = "", TextSize = 15, TextWrapped = true, LayoutOrder = order or 0,
		TextColor3 = entry.failing and WARNING or MUTED, TextXAlignment = LEFT, Parent = parent })
	kit.dynamicText(date, function()
		local text = (entry.failing and "⚠️ Can't refresh. Last updated " or "Updated ") .. ago(reply.updatedAt)
		if reply.stale and not entry.failing then
			return text .. ". Refreshing…"
		end
		return text .. (reply.namesPending and ". Loading player names…" or "")
	end)
end

local function topBar(entry)
	local reply = entry and entry.reply
	local listed = reply and hasRows(reply)
	if kit.layout().split then
		-- téléphone en paysage : catégories et pages en colonne, le reste défile avec la liste
		local places = Layout.leaderboardSide(kit.layout()) -- testé dans LayoutTests
		local side = kit.useSide(places.width)
		for i, board in ipairs(Config.Leaderboards) do
			local r = places.rects[i]
			categoryButton(side, board, UDim2.fromOffset(r.w, r.h), UDim2.fromOffset(r.x, r.y))
		end
		local paged = listed and reply.pages > 1
		if paged and places.pagerY then
			pager(side, reply.pages, places.pagerY)
		end
		if preview then
			sampleBanner(kit.content, kit.nextOrder())
		end
		ownCard(kit.content, reply, 0, kit.nextOrder())
		if paged and not places.pagerY then
			-- colonne trop basse (bandeau) : les pages défilent avec la liste
			local row = new("Frame", { Size = UDim2.new(1, 0, 0, kit.tall(places.pagerH)), BackgroundTransparency = 1, LayoutOrder = kit.nextOrder(), Parent = kit.content })
			pager(row, reply.pages, 0)
		end
		if listed then
			updated(entry, reply, kit.content, UDim2.new(), UDim2.new(1, 0, 0, 22), kit.nextOrder())
		end
		return
	end
	local top = preview and 36 or 0
	local card = kit.layout().kind == "portrait" and 80 or 62
	local under = top + 54 + card + 8
	local bar = kit.topBar(listed and under + kit.tall(40) + 2 or under)
	if preview then
		sampleBanner(bar)
	end
	for i, board in ipairs(Config.Leaderboards) do
		local half = kit.layout().touch and Layout.GAP / 2 or 3
		categoryButton(bar, board, UDim2.new(1 / #Config.Leaderboards, -2 * half, 0, 44), UDim2.new((i - 1) / #Config.Leaderboards, half, 0, top + 2))
	end
	ownCard(bar, reply, top + 54)
	if listed then
		local paged = reply.pages > 1
		updated(entry, reply, bar, UDim2.fromOffset(6, under), UDim2.new(1, paged and -208 or -12, 0, 40))
		if paged then
			pager(bar, reply.pages, under)
		end
	end
end

----------------------------------------------------------------------
-- Liste
----------------------------------------------------------------------

local function playerRow(line)
	local medal = MEDALS[line.rank]
	local isMe = line.you or line.userId == kit.userId -- you : ma ligne dans l'exemple
	local row = new("Frame", { Size = UDim2.new(1, 0, 0, 60), BackgroundColor3 = medal and D.tile:Lerp(medal, 0.14) or D.tile, LayoutOrder = kit.nextOrder(), Parent = kit.content },
		{ corner(14), outline(3, medal and medal:Lerp(D.edge, 0.35) or D.edge) })
	if medal then
		local disc = new("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 10, 0.5, 0), Size = UDim2.fromOffset(38, 38), BackgroundColor3 = C.white, Parent = row },
			{ corner(19), outline(2, D.edge), UI.gradient(medal:Lerp(C.white, 0.25), medal:Lerp(Color3.new(0, 0, 0), 0.2)) })
		label({ Size = UDim2.fromScale(1, 1), Text = tostring(line.rank), TextSize = 22, Stroke = 2, Parent = disc })
	else
		label({ Position = UDim2.fromOffset(4, 0), Size = UDim2.new(0, 50, 1, 0), Text = tostring(line.rank), TextSize = 20, TextColor3 = MUTED, Stroke = 2, Parent = row })
	end
	portrait(row, line.userId, 42, 58)
	local narrow = kit.layout().kind == "portrait"
	local who = label({ Position = UDim2.fromOffset(110, 9), Size = UDim2.new(1, narrow and -190 or -240, 0, 24), Text = line.name .. (isMe and " (you)" or ""), TextSize = narrow and 16 or 18, TextColor3 = isMe and LIVE or C.white,
		TextXAlignment = LEFT, TextTruncate = Enum.TextTruncate.AtEnd, Stroke = 2, Parent = row })
	if narrow then -- un nom long rétrécit (12 px au moins) avant d'être coupé
		who.TextScaled = true
		new("UITextSizeConstraint", { MinTextSize = 12, MaxTextSize = 16, Parent = who })
	end
	local main, unit, progress = scoreTexts(line)
	if progress then
		new("Frame", { Position = UDim2.fromOffset(110, 40), Size = UDim2.new(1, narrow and -228 or -268, 0, 8), BackgroundColor3 = D.edge, Parent = row }, {
			corner(4),
			new("Frame", { Size = UDim2.fromScale(math.clamp(progress, 0, 1), 1), BackgroundColor3 = C.green, BorderSizePixel = 0 }, { corner(4) }),
		})
	else
		label({ Position = UDim2.fromOffset(110, 34), Size = UDim2.new(1, narrow and -202 or -240, 0, 18), Text = "Level " .. line.level, TextSize = 16, TextColor3 = MUTED, TextXAlignment = LEFT,
			Parent = row })
	end
	label({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 7), Size = UDim2.fromOffset(narrow and 70 or 116, 28), Text = main, TextSize = narrow and 19 or 23,
		TextColor3 = medal and medal:Lerp(C.white, 0.3) or C.white, TextXAlignment = RIGHT, Stroke = 2, Parent = row })
	label({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 35), Size = UDim2.fromOffset(narrow and 100 or 144, 18), Text = unit, TextSize = narrow and 12 or 15, TextColor3 = MUTED,
		TextXAlignment = RIGHT, Parent = row })
end

-- Message à la place de la liste
local function notice(icon, title, text)
	local box = new("Frame", { Size = UDim2.new(1, 0, 0, 150), BackgroundTransparency = 1, LayoutOrder = kit.nextOrder(), Parent = kit.content })
	label({ Position = UDim2.fromOffset(0, 6), Size = UDim2.new(1, 0, 0, 46), Text = icon, TextSize = 40, Parent = box })
	label({ Position = UDim2.fromOffset(0, 56), Size = UDim2.new(1, 0, 0, 28), Text = title, TextSize = 22, Stroke = 2, Parent = box })
	label({ Position = UDim2.new(0.5, 0, 0, 88), AnchorPoint = Vector2.new(0.5, 0), Size = UDim2.new(1, -40, 0, 58), Text = text, TextSize = 16, TextColor3 = MUTED,
		TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, Parent = box })
end

function render()
	local entry = replies[key()]
	local reply = entry and entry.reply
	topBar(entry)
	if not reply and not failed or reply and reply.state == "loading" then
		notice("⏳", "Loading the ranking…", "This can take a few seconds.")
	elseif not reply or reply.state == "error" then
		notice("⚠️", "The ranking couldn't be loaded", waiting and "Trying again…" or "Something went wrong. Please try again in a moment.")
		if not waiting then
			kit.addButtonRow("Retry", C.blue, retry)
		end
	elseif reply.state == "empty" then
		notice("🏆", "Nobody is ranked here yet", "Be the first to enter this ranking!")
	else
		for _, line in ipairs(reply.rows) do
			playerRow(line)
		end
		-- mêmes pages qu'en haut, à portée de main en fin de liste
		if reply.pages > 1 then
			kit.addButtons({
				{ text = "◀ Previous", color = HEADER, textSize = 18, enabled = page > 1, onClick = function()
					show(category, page - 1)
				end },
				{ text = "Next ▶", color = HEADER, textSize = 18, enabled = page < reply.pages, onClick = function()
					show(category, page + 1)
				end },
			})
		end
	end
end

function LeaderboardView.Open()
	page, failed, soonTries = 1, false, 0
	kit.openView("🏆 Dragon Haven Rankings", HEADER, render)
	ask(0) -- toujours : le score du joueur a pu changer
end

function LeaderboardView.Init(k)
	kit = k
end

return LeaderboardView
