-- Dragon Haven : fiche publique d'un joueur du serveur (niveau, dragon favori, statistiques, succès).
-- Les données viennent du serveur à l'ouverture (ProfileService.viewProfile).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("DragonHaven"):WaitForChild("Config"))
local UI = require(script.Parent:WaitForChild("UI"))

local ProfileView = {}

local C, D = UI.C, UI.D
local new, label, corner, outline = UI.new, UI.label, UI.corner, UI.outline
local MUTED = C.muted
local LEFT = Enum.TextXAlignment.Left
local HEADER = Color3.fromRGB(235, 120, 60)
local TIERS = { "I", "II", "III", "IV", "V" }

local player = Players.LocalPlayer
local kit
local request = 0 -- numéro de la dernière demande : une réponse en retard est ignorée

function ProfileView.Init(k)
	kit = k
end

-- Portrait rond d'un joueur
function ProfileView.Avatar(parent, userId, size, position, anchor)
	return new("ImageLabel", {
		AnchorPoint = anchor or Vector2.zero, Position = position, Size = UDim2.fromOffset(size, size), BackgroundColor3 = Color3.fromRGB(45, 160, 215),
		Image = "rbxthumb://type=AvatarHeadShot&id=" .. math.max(1, userId) .. "&w=150&h=150", Parent = parent,
	}, { corner(size / 2), outline(3, D.edge) })
end

local function identity(info, summary)
	local card = new("Frame", { Size = UDim2.new(1, 0, 0, 104), BackgroundColor3 = D.tile, LayoutOrder = kit.nextOrder(), Parent = kit.content },
		{ corner(18), outline(3, D.edge) })
	local narrow = kit.layout().kind == "portrait"
	local left = narrow and 86 or 106 -- portrait : portrait plus petit, plus de place pour le nom
	ProfileView.Avatar(card, info.userId, narrow and 64 or 80, UDim2.new(0, 12, 0.5, 0), Vector2.new(0, 0.5))
	label({ Position = UDim2.fromOffset(left, 16), Size = UDim2.new(1, narrow and -190 or -216, 0, 32), Text = info.displayName, TextSize = narrow and 15 or 25, TextXAlignment = LEFT,
		TextTruncate = Enum.TextTruncate.AtEnd, Stroke = 2, Parent = card })
	label({ Position = UDim2.fromOffset(left, 52), Size = UDim2.new(1, narrow and -190 or -216, 0, 24), Text = "@" .. info.name, TextSize = narrow and 13 or 16, TextXAlignment = LEFT,
		TextTruncate = Enum.TextTruncate.AtEnd, TextColor3 = MUTED, Parent = card })
	UI.pill({ AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), Size = UDim2.fromOffset(92, 44), Text = "⭐ " .. summary.level,
		TextSize = 22, TextColor3 = D.gold, Color = D.edge, Parent = card })
end

local function favorite(fav)
	local card = kit.addPreview(190, kit.dragonModel(fav.species, fav.level)(), (Config.DragonColors(fav.species)))
	local rarity = Config.Rarities[Config.Dragons[fav.species].rarity]
	UI.pill({ Position = UDim2.fromOffset(12, 12), Size = UDim2.fromOffset(150, 32), Text = fav.chosen and "❤️ Favorite" or "💪 Strongest", TextSize = 17,
		Color = D.edge, StrokeThickness = 2, ZIndex = 3, Parent = card })
	label({ AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 14, 1, -34), Size = UDim2.new(1, -28, 0, 30), Text = fav.name .. " · Lv " .. fav.level,
		TextSize = 22, TextXAlignment = LEFT, TextTruncate = Enum.TextTruncate.AtEnd, Stroke = 2, ZIndex = 3, Parent = card })
	label({ AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 14, 1, -10), Size = UDim2.new(1, -28, 0, 22),
		Text = Config.ElementEmojis(fav.species) .. " " .. Config.Dragons[fav.species].name .. " · " .. rarity.name, TextSize = 16, TextXAlignment = LEFT,
		TextColor3 = rarity.color:Lerp(C.white, 0.25), Stroke = 2, ZIndex = 3, Parent = card })
end

local function grid(columns, height)
	return new("Frame", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = kit.nextOrder(), Parent = kit.content }, {
		new("UIGridLayout", { CellSize = UDim2.new(1 / columns, -8, 0, height), CellPadding = UDim2.fromOffset(8, 8), SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Center }),
	})
end

local function stats(summary)
	kit.sectionTitle("Adventures", 150)
	local parent = grid(3, 74)
	for i, item in ipairs({
		{ "📖 Species", summary.species .. " / " .. #Config.DragonOrder }, { "🐉 Dragons", UI.fmtNum(summary.dragons) }, { "👑 Campaign", summary.campaign .. " / " .. #Config.Campaign },
		{ "🐣 Hatched", UI.fmtNum(summary.hatched) }, { "💞 Bred", UI.fmtNum(summary.breeds) }, { "⚔️ Wins", UI.fmtNum(summary.battlesWon) },
	}) do
		local tile = new("Frame", { BackgroundColor3 = D.tile, LayoutOrder = i, Parent = parent }, { corner(14), outline(3, D.edge) })
		label({ Position = UDim2.fromOffset(4, 8), Size = UDim2.new(1, -8, 0, 22), Text = item[1], TextSize = 15, TextColor3 = MUTED, Parent = tile })
		label({ Position = UDim2.fromOffset(4, 32), Size = UDim2.new(1, -8, 0, 32), Text = item[2], TextSize = 23, Stroke = 2, Parent = tile })
	end
end

local function badges(summary)
	kit.sectionTitle("Achievements", 170)
	local parent = grid(kit.layout().kind == "portrait" and 1 or 2, 48)
	for i, ach in ipairs(Config.Achievements) do
		local tier = summary.badges[ach.id] or 0
		local earned = tier > 0
		local tile = new("Frame", { BackgroundColor3 = earned and D.tile or Color3.fromRGB(36, 38, 60), LayoutOrder = i, Parent = parent },
			{ corner(14), outline(3, tier >= #ach.tiers and D.gold or D.edge) })
		label({ Position = UDim2.fromOffset(6, 0), Size = UDim2.new(0, 36, 1, 0), Text = ach.icon, TextSize = 24, TextTransparency = earned and 0 or 0.6, Parent = tile })
		label({ Position = UDim2.fromOffset(46, 0), Size = UDim2.new(1, -92, 1, 0), Text = ach.name, TextSize = 15, TextWrapped = true, TextXAlignment = LEFT,
			TextColor3 = earned and C.white or MUTED, Parent = tile })
		label({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 0), Size = UDim2.new(0, 36, 1, 0), Text = earned and (TIERS[tier] or tostring(tier)) or "–", TextSize = 20,
			TextColor3 = earned and D.gold or MUTED, Stroke = earned and 2 or nil, Parent = tile })
	end
end

-- target : joueur du serveur ; back : retour facultatif { text, onClick }
function ProfileView.Open(target, back)
	-- noms gardés : la fiche reste affichable si le joueur part
	local info = { userId = target.UserId, name = target.Name, displayName = target.DisplayName }
	local isMe = target == player
	local summary, failed = nil, false
	request += 1
	local mine = request

	local function backButton()
		return back and { text = "← " .. back.text, color = Color3.fromRGB(78, 82, 120), textSize = 18, onClick = back.onClick }
	end
	local function render()
		if back then
			kit.setBack(back.onClick)
		end
		if not summary then
			kit.addText(failed and "This profile can't be shown right now." or "Loading…", MUTED, 18)
			if failed and back then
				kit.addButtons({ backButton() })
			end
			return
		end
		identity(info, summary)
		local buttons = {}
		if back then
			table.insert(buttons, backButton())
		end
		if isMe then
			table.insert(buttons, { text = "🐉 Choose favorite", color = C.pink, textSize = 18, onClick = kit.openDragons })
		elseif player:GetAttribute("DH_Island") ~= info.userId then
			table.insert(buttons, { text = "🧭 Visit island", color = C.blue, textSize = 18, onClick = function()
				kit.visit(info.userId)
			end })
		end
		if #buttons > 0 then
			kit.addButtons(buttons)
		end
		if summary.favorite then
			favorite(summary.favorite)
			if isMe and not summary.favorite.chosen then
				kit.hint("Tap 🤍 on a dragon's page to show it here instead.")
			end
		end
		stats(summary)
		badges(summary)
	end
	kit.openView(isMe and "👤 My Profile" or "👤 Profile", HEADER, render)

	local res = kit.act("viewProfile", info.userId)
	if mine ~= request then
		return
	end
	summary = res and res.ok and res.data or nil
	failed = summary == nil
	-- rafraîchit seulement si cette fiche est encore à l'écran
	if kit.isView(render) then
		kit.rerender()
	end
end

return ProfileView
