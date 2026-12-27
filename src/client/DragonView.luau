-- Dragon Haven : liste de mes dragons et fiche d'un dragon (stats, favori, nourrir, libérer, surnom).
-- Rien n'est décidé ici : le client demande (setFavorite, sellDragon, renameDragon), le serveur vérifie tout.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("DragonHaven")
local Config = require(Shared:WaitForChild("Config"))
local UI = require(script.Parent:WaitForChild("UI"))
local Sfx = require(script.Parent:WaitForChild("Sfx"))
local FarmView = require(script.Parent:WaitForChild("FarmView"))

local DragonView = {}

local C, D = UI.C, UI.D
local TEXT, MUTED = C.white, C.muted
local new, corner, outline = UI.new, UI.corner, UI.outline
local makeButton, fmtNum = UI.makeButton, UI.fmtNum

local kit -- briques du script principal
local renaming = {} -- id -> nom envoyé au serveur, tant qu'il n'a pas répondu (jusqu'à 10 s)
local drafts = {} -- id -> surnom en cours de frappe, gardé si la fiche est reconstruite

function DragonView.Init(k)
	kit = k
end

-- Identifiants de mes dragons : les plus hauts niveaux d'abord, puis les plus récents
function DragonView.SortedIds(filter)
	local state = kit.getState()
	local ids = {}
	for id, dragon in pairs(state.dragons) do
		if not filter or filter(dragon) then
			table.insert(ids, id)
		end
	end
	table.sort(ids, function(a, b)
		local la, lb = state.dragons[a].level, state.dragons[b].level
		if la ~= lb then
			return la > lb
		end
		return tonumber(a) > tonumber(b)
	end)
	return ids
end

local dragonDetailsView -- défini plus bas

local function openDragon(id)
	local state = kit.getState()
	local dragon = state.dragons[id]
	if not dragon then
		return
	end
	drafts[id] = nil -- fiche rouverte : on repart du vrai surnom, pas d'une frappe abandonnée
	Sfx.Cry(dragon.level)
	kit.openView("🐉 " .. Config.DragonDisplayName(dragon), (Config.DragonColors(dragon.species)), function()
		dragonDetailsView(id)
	end)
end

function DragonView.Row(id)
	local state = kit.getState()
	local dragon = state.dragons[id]
	local def = Config.Dragons[dragon.species]
	local buttons = {}
	if dragon.level < Config.MaxLevel then
		table.insert(buttons, {
			text = "🍖 Feed",
			width = 90,
			color = C.green,
			onClick = function()
				FarmView.OpenFeed(id)
			end,
		})
	else
		table.insert(buttons, { text = "MAX", width = 90, enabled = false })
	end
	table.insert(buttons, {
		text = "Info",
		width = 70,
		color = C.blue,
		onClick = function()
			openDragon(id)
		end,
	})
	kit.addRow({
		title = (state.favorite == id and "❤️ " or "") .. Config.DragonDisplayName(dragon) .. " · Lv " .. dragon.level,
		subtitle = string.format("%s %s · %s · %s 💰/min", Config.ElementEmojis(dragon.species), Config.Rarities[def.rarity].name,
			Config.Stage(dragon.level).name, fmtNum(Config.GoldPerMinute(dragon.species, dragon.level))),
		color = (Config.DragonColors(dragon.species)),
		model = kit.dragonModel(dragon.species, dragon.level),
		buttons = buttons,
	})
end

local function dragonsView()
	local ids = DragonView.SortedIds()
	kit.readyRows("dragons")
	if #ids == 0 then
		if #kit.getState().eggs > 0 then
			kit.addText("No dragons yet. Your egg is waiting in the hatchery!")
			kit.addButtonRow("🥚 Open hatchery", C.pink, kit.openHatchery)
		else
			kit.addText("You don't have any dragons yet. Buy an egg at the shop!")
			kit.addButtonRow("🛒 Go to the shop", C.gold, function()
				kit.openShop("supplies")
			end)
		end
		return
	end
	kit.addText(#ids .. " dragon(s). Feed them so they grow and make more gold.")
	for _, id in ipairs(ids) do
		DragonView.Row(id)
	end
end

----------------------------------------------------------------------
-- Fiche d'un dragon : stats, description, surnom, libération
----------------------------------------------------------------------

dragonDetailsView = function(id)
	local state = kit.getState()
	local dragon = state.dragons[id]
	if not dragon then
		kit.addText("This dragon is no longer here.")
		kit.addButtonRow("← Back", C.blue, DragonView.Open)
		return
	end
	local def = Config.Dragons[dragon.species]
	local rarity = Config.Rarities[def.rarity]
	local stage = Config.Stage(dragon.level)
	kit.setBack(DragonView.Open)
	kit.setTitle("🐉 " .. Config.DragonDisplayName(dragon)) -- peut avoir changé de surnom
	kit.showcase(220, kit.dragonModel(dragon.species, dragon.level)(), (Config.DragonColors(dragon.species)))
	local title = Config.DragonDisplayName(dragon)
	if dragon.nickname then
		title ..= "  (" .. def.name .. ")"
	end
	kit.addText(title, TEXT, 24)
	local rarityLabel = kit.addText(rarity.name .. " · " .. Config.ElementNames(dragon.species), rarity.color:Lerp(TEXT, 0.15), 18)
	rarityLabel.Font = UI.TITLE_FONT

	-- Actions principales ; sur téléphone, juste sous le nom pour être visibles sans défiler
	local function actions()
		local isFavorite = state.favorite == id
		-- le serveur refuse de relâcher le dernier dragon ou un parent en plein croisement : on le dit avant
		local count = 0
		for _ in pairs(state.dragons) do
			count += 1
		end
		local locked = count <= 1 and "You can't release your only dragon."
			or (Config.BreedingParents(state)[id] and "This dragon is breeding: it can't be released now.")
		kit.addButtons({
			{
				text = isFavorite and "❤️ Favorite" or "🤍 Favorite",
				color = isFavorite and C.pink or Color3.fromRGB(78, 82, 120),
				textSize = 18,
				onClick = function()
					kit.act("setFavorite", id)
				end,
			},
			dragon.level < Config.MaxLevel and {
				text = "🍖 Feed",
				color = C.green,
				onClick = function()
					FarmView.OpenFeed(id)
				end,
			} or { text = "Max level", enabled = false },
			locked and { text = "Release", enabled = false } or kit.confirmButton({ text = "Release", color = C.red },
				"+" .. Config.SellValue(dragon) .. " 💰?", function()
					if kit.tryAct("sellDragon", id) then
						DragonView.Open()
					end
				end),
		})
		if locked then
			kit.hint(locked, C.orange)
		elseif dragon.source == "breeding" then
			kit.hint("💞 Bred dragons are released for " .. Config.BreedSellValue .. " 💰, whatever their rarity.")
		end
	end
	local early = kit.layout().stacked
	if early then
		actions()
		FarmView.GrowthBar(dragon)
	end

	-- Stade : prochain palier
	local nextStage = Config.Stages[Config.StageIndex(dragon.level) + 1]
	kit.addText(string.format("Level %d/%d · %s%s · %s 💰/min", dragon.level, Config.MaxLevel, stage.name,
		nextStage and (" (" .. nextStage.name .. " at Lv " .. nextStage.minLevel .. ")") or "",
		fmtNum(Config.GoldPerMinute(dragon.species, dragon.level))), TEXT, 17)
	kit.addStats(Config.DragonStats(dragon.species, dragon.level))
	kit.addText(def.description, MUTED, 16)
	if dragon.born and dragon.born > 0 then
		kit.addText("Hatched " .. os.date("%b %d, %Y", math.floor(dragon.born)) .. " · from " .. (kit.sourceText[dragon.source] or dragon.source), MUTED, 15)
	end

	if not early then
		FarmView.GrowthBar(dragon)
		actions()
	end

	-- Surnom (filtré par le serveur, visible par tous au-dessus du dragon)
	local nameRow = new("Frame", {
		Size = UDim2.new(1, 0, 0, 54),
		BackgroundTransparency = 1,
		LayoutOrder = kit.nextOrder(),
		Parent = kit.content,
	})
	local box = new("TextBox", {
		Size = UDim2.new(1, -130, 1, -6),
		Position = UDim2.fromOffset(0, 3),
		BackgroundColor3 = Color3.fromRGB(22, 24, 40),
		Text = renaming[id] or drafts[id] or dragon.nickname or "",
		TextEditable = renaming[id] == nil,
		PlaceholderText = "Give it a name…",
		ClearTextOnFocus = false,
		Font = UI.FONT,
		TextSize = 20,
		TextColor3 = TEXT,
		PlaceholderColor3 = MUTED,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = nameRow,
	}, { corner(12), outline(3, D.edge), new("UIPadding", { PaddingLeft = UDim.new(0, 12) }) })
	box:GetPropertyChangedSignal("Text"):Connect(function()
		if utf8.len(box.Text) and utf8.len(box.Text) > Config.NicknameMaxLength then
			box.Text = box.Text:sub(1, utf8.offset(box.Text, Config.NicknameMaxLength + 1) - 1)
		end
		if box:IsFocused() then
			drafts[id] = box.Text -- gardé si l'écran change pendant la saisie
		end
	end)
	local pending = renaming[id] ~= nil
	makeButton(nameRow, {
		text = pending and "Checking name…" or "✏️ Rename",
		color = C.purple,
		enabled = not pending,
		size = UDim2.new(0, 120, 1, -6),
		textSize = pending and 15 or 18,
		onClick = function()
			local name = box.Text
			renaming[id] = name
			drafts[id] = nil
			kit.rerender() -- bouton grisé pendant que le serveur filtre le nom
			kit.act("renameDragon", id, name)
			renaming[id] = nil
			kit.rerender()
		end,
	}).Position = UDim2.new(1, -120, 0, 3)

	kit.addButtonRow("← My Dragons", C.blue, DragonView.Open)
end

function DragonView.Open()
	kit.openView("🐉 My Dragons", C.blue, dragonsView)
end

return DragonView
