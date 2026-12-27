-- Dragon Haven : menu du sanctuaire de croisement (choix des parents, suivi, récolte, historique).
-- Le script principal du client fournit ses briques à SanctuaryView.Init(kit), comme pour FarmView.
-- Rien n'est décidé ici : le client demande (breed, collectBreed, skipBreed), le serveur vérifie tout.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("DragonHaven")
local Config = require(Shared:WaitForChild("Config"))
local UI = require(script.Parent:WaitForChild("UI"))
local SanctuaryFx = require(script.Parent:WaitForChild("SanctuaryFx"))

local SanctuaryView = {}

local C, D = UI.C, UI.D
local new, label, corner, outline = UI.new, UI.label, UI.corner, UI.outline
local TEXT, MUTED = C.white, C.muted
local LOCKED = Color3.fromRGB(34, 36, 58)
local PAD_COLORS = { Color3.fromRGB(90, 200, 255), Color3.fromRGB(255, 120, 190) } -- comme les socles du bâtiment

local kit
local selection = {} -- ids des parents choisis (le 1er compte : ordre des éléments)
local busy = false -- une demande est en cours : les boutons ne répondent plus

function SanctuaryView.Init(k)
	kit = k
end

local function open()
	kit.openView("💞 Breeding Sanctuary", C.purple, SanctuaryView.Render)
end
SanctuaryView.Open = open

----------------------------------------------------------------------
-- Briques
----------------------------------------------------------------------

local function line(parent, y, h, text, size, color, stroke)
	return label({
		Position = UDim2.fromOffset(5, y), Size = UDim2.new(1, -10, 0, h), Text = text, TextSize = size,
		TextColor3 = color or TEXT, TextTruncate = Enum.TextTruncate.AtEnd, Stroke = stroke, Parent = parent,
	})
end

local function dragonInfo(species, level)
	local def = Config.Dragons[species]
	local rarity = Config.Rarities[def.rarity]
	return Config.ElementEmojis(species) .. " " .. rarity.name, rarity.color, "Lv " .. level .. " · " .. Config.Stage(level).name
end

-- Fond en dégradé des couleurs du dragon, sur un cadre à part (sur le parent, il masquerait le modèle)
local function backdrop(parent, species, radius)
	local c1, c2 = Config.DragonColors(species)
	new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.white, Parent = parent },
		{ corner(radius), UI.gradient(c2:Lerp(D.tile, 0.35), c1:Lerp(D.tile, 0.55)) })
end

-- Emplacement d'un parent sur l'autel : vide, ou dragon avec toutes ses infos
local function slot(card, i, spec)
	local compact = kit.layout().compact
	local edge = compact and 4 or 10
	local frame = new("Frame", {
		AnchorPoint = Vector2.new(i - 1, 0),
		Position = UDim2.new(i - 1, i == 1 and edge or -edge, 0, edge),
		Size = UDim2.new(0.5, compact and -7 or -50, 1, -2 * edge),
		BackgroundColor3 = LOCKED,
		Parent = card,
	}, { corner(16), outline(4, spec and PAD_COLORS[i] or PAD_COLORS[i]:Lerp(D.edge, 0.6)) })
	if not spec then
		label({ Position = UDim2.new(0, 0, 0, compact and 16 or 40), Size = UDim2.new(1, 0, 0, 60), Text = "+", Font = UI.TITLE_FONT, TextSize = 58,
			TextColor3 = PAD_COLORS[i], Stroke = 3, Parent = frame })
		line(frame, compact and 80 or 112, 26, "Parent " .. i, compact and 17 or 20, TEXT, 2)
		line(frame, compact and 104 or 138, 22, "Choose below", compact and 14 or 15, MUTED)
		return
	end
	backdrop(frame, spec.species, 16)
	-- téléphone : aperçu réduit à la place que laissent les trois lignes de texte
	local holder = new("Frame", { Position = UDim2.fromOffset(8, 4), Size = compact and UDim2.new(1, -16, 1, -64) or UDim2.new(1, -16, 0, 112),
		BackgroundTransparency = 1, Parent = frame })
	UI.viewport(holder, kit.dragonModel(spec.species, spec.level)())
	local info, rarityColor, growth = dragonInfo(spec.species, spec.level)
	if compact then
		for j, row in ipairs({ { spec.name, 15, TEXT }, { info, 13, rarityColor }, { growth, 13, TEXT } }) do
			line(frame, 0, 20, row[1], row[2], row[3], 2).Position = UDim2.new(0, 5, 1, -62 + (j - 1) * 20)
		end
	else
		line(frame, 116, 24, spec.name, 19, TEXT, 2)
		line(frame, 140, 20, info, 15, rarityColor, 2)
		line(frame, 160, 20, growth, 15, TEXT, 2)
	end
	if spec.onRemove then
		local x = new("TextButton", {
			AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -4, 0, 4), Size = UDim2.fromOffset(kit.tall(38), kit.tall(38)),
			BackgroundColor3 = C.red, Text = "X", Font = UI.TITLE_FONT, TextSize = 20, TextColor3 = C.white, ZIndex = 4, Parent = frame,
		}, { corner(12), outline(3, D.edge) })
		UI.bounce(x)
		x.Activated:Connect(spec.onRemove)
	end
end

-- Autel : les deux parents et, au milieu, un cœur (choix) ou l'œuf mystère (croisement en cours).
-- Téléphone en paysage : dans la colonne de gauche, au-dessus de la place laissée au bouton (footer)
local function altar(a, b, middle, footer)
	local L = kit.layout()
	local parent, size = kit.content, UDim2.new(1, 0, 0, 206)
	if L.split then
		parent = kit.useSide(math.floor(L.contentW * 0.46))
		size = UDim2.new(1, -4, 1, footer and -58 or -4)
	end
	local card = new("Frame", {
		Size = size, BackgroundColor3 = C.white, LayoutOrder = L.split and 0 or kit.nextOrder(), Parent = parent,
	}, { corner(18), outline(3, D.edge), UI.gradient(Color3.fromRGB(96, 64, 168), Color3.fromRGB(52, 36, 104)) })
	slot(card, 1, a)
	slot(card, 2, b)
	local round = L.compact and 40 or 74
	local centre = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, L.compact and 0.3 or 0.5), Size = UDim2.fromOffset(round, round),
		BackgroundColor3 = D.panel, ZIndex = 3, Parent = card,
	}, { corner(37), outline(4, (a and b) and D.gold or D.edge) })
	if middle then
		UI.viewport(centre, middle()).ZIndex = 4
	else
		label({ Size = UDim2.fromScale(1, 1), Text = "💞", TextSize = L.compact and 22 or 38, TextTransparency = (a and b) and 0 or 0.4, ZIndex = 4, Parent = centre })
	end
	return card
end

local function grid(columns, height)
	return new("Frame", {
		Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1,
		LayoutOrder = kit.nextOrder(), Parent = kit.content,
	}, {
		new("UIGridLayout", {
			CellSize = UDim2.new(1 / columns, -8, 0, height), CellPadding = UDim2.fromOffset(8, 10), SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
end

local function history(state)
	local list = state.breedHistory
	if type(list) ~= "table" or #list == 0 then
		return
	end
	kit.sectionTitle("📜 Recent Breedings", 220)
	for i = #list, 1, -1 do
		local h = list[i]
		local def, a, b = Config.Dragons[h.result], Config.Dragons[h.a], Config.Dragons[h.b]
		if def and a and b then
			kit.addRow({
				title = def.name .. (h.new and "  ✨ New!" or ""),
				subtitle = a.name .. " + " .. b.name .. " · " .. os.date("%b %d, %H:%M", math.floor(h.at)),
				color = (Config.DragonColors(h.result)),
				model = kit.dragonModel(h.result, 1),
			})
		end
	end
end

----------------------------------------------------------------------
-- Croisement en cours, ou œuf prêt
----------------------------------------------------------------------

local function collect()
	if busy then
		return
	end
	busy = true
	local res = kit.act("collectBreed")
	busy = false
	if res and res.ok and type(res.data) == "table" then
		kit.closeView()
		SanctuaryFx.Reveal(res.data.species, res.data.new == true, function() end)
	end
end

local function progressView(state, br)
	local function parent(side, species)
		local def = species and Config.Dragons[species]
		if not def then
			return nil -- croisement très ancien : parents inconnus
		end
		local dragon = br["id" .. side] and state.dragons[br["id" .. side]]
		return { species = species, level = br["level" .. side] or Config.BreedMinLevel, name = dragon and Config.DragonDisplayName(dragon) or def.name }
	end
	local a, b = parent("A", br.a), parent("B", br.b)
	if a and b then
		altar(a, b, kit.eggModel(nil))
	else
		kit.showcase(190, kit.eggModel(nil)(), C.purple)
	end

	local ready = br.readyAt <= kit.now()
	local tile = new("Frame", {
		Size = UDim2.new(1, 0, 0, 88), BackgroundColor3 = ready and Color3.fromRGB(56, 82, 70) or D.tile, LayoutOrder = kit.nextOrder(), Parent = kit.content,
	}, { corner(16), outline(ready and 4 or 3, ready and D.limeTop or D.edge) })
	label({ Position = UDim2.fromOffset(16, 10), Size = UDim2.new(1, -32, 0, 26), Text = ready and "✨ Your egg is ready!" or "The egg is forming…",
		TextSize = 21, TextXAlignment = Enum.TextXAlignment.Left, Stroke = 2, Parent = tile })
	local back = new("Frame", { Position = UDim2.fromOffset(16, 46), Size = UDim2.new(1, -32, 0, 28), BackgroundColor3 = Color3.fromRGB(22, 22, 36), Parent = tile },
		{ corner(12), outline(2, D.edge) })
	local fill = new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = C.white, Parent = back },
		{ corner(12), UI.gradient(ready and D.limeTop or Color3.fromRGB(225, 150, 255), ready and D.limeBottom or Color3.fromRGB(140, 70, 230)) })
	local status = label({ Size = UDim2.fromScale(1, 1), Text = "", TextSize = 17, Stroke = 2, ZIndex = 2, Parent = back })
	kit.dynamicText(status, function()
		local left = br.readyAt - kit.now()
		if left <= 0 then
			fill.Size = UDim2.fromScale(1, 1)
			if not ready then
				ready = true
				task.defer(kit.rerender) -- le bouton 💎 devient « Collect »
			end
			return "Complete"
		end
		-- début inconnu sur un croisement lancé avant cette version : temps restant seul
		local total = br.startedAt and br.readyAt - br.startedAt
		local done = total and total > 0 and math.clamp(1 - left / total, 0, 1)
		fill.Size = UDim2.fromScale(done or 0, 1)
		return "⏱ " .. Config.FormatTime(left) .. (done and string.format("  ·  %d%%", math.floor(done * 100)) or "")
	end)

	local full = #state.eggs >= Config.HatcheryCapacityFor(state)
	if not (ready and full) then -- sinon le message ci-dessous le dit déjà
		kit.homeNotice({ kind = "breeding" })
	end
	if ready then
		kit.addButtons({ {
			text = full and "Hatchery full" or "🥚 Collect the egg", color = C.green, enabled = not full, onClick = collect,
		} })
		if full then
			kit.addText("Your hatchery has no free nest: place or sell an egg first, or add a nest. The egg waits for you here.", C.orange)
			kit.addButtons({ { text = "🥚 Open hatchery", color = C.pink, onClick = kit.openHatchery } })
		end
	else
		local gems = state.gems or 0
		local holder = kit.addButtons({ {
			text = "💎", color = kit.gemColor,
			onClick = function()
				kit.confirmGems("Finish breeding now?", function()
					local left = br.readyAt - kit.now()
					return left > 0 and Config.SkipCost(left) or nil
				end, function()
					if not busy then
						busy = true
						kit.act("skipBreed")
						busy = false
					end
				end)
			end,
		} })
		local text = holder:FindFirstChildWhichIsA("TextLabel", true)
		if text then
			kit.dynamicText(text, function()
				return "⏩ Finish now · " .. Config.SkipCost(math.max(1, br.readyAt - kit.now())) .. " 💎"
			end)
		end
		kit.hint("You have " .. UI.fmtBig(gems) .. " 💎. The timer keeps running while you play, or even when you leave the game.")
	end
end

----------------------------------------------------------------------
-- Choix des parents
----------------------------------------------------------------------

local function toggle(id)
	local i = table.find(selection, id)
	if i then
		table.remove(selection, i)
	else
		if #selection >= 2 then
			table.remove(selection, 2) -- le 2e parent est remplacé, le 1er reste
		end
		table.insert(selection, id)
		if #selection == 2 then
			kit.content.CanvasPosition = Vector2.zero -- couple complet : résultats et bouton de lancement
		end
	end
	kit.rerender()
end

local function start(a, b)
	if busy then
		return
	end
	busy = true
	local res = kit.act("breed", a, b)
	busy = false
	if res and res.ok then
		table.clear(selection)
		kit.closeView()
		SanctuaryFx.PlayStart(function()
			if not kit.isOpen() then
				open()
			end
		end)
	end
end

local function offspring(speciesA, speciesB)
	local odds, prismora = Config.BreedOdds(speciesA, speciesB)
	kit.sectionTitle("Possible Offspring", 210)
	local layout = kit.layout()
	local cells = grid(math.min(layout.split and 2 or (layout.compact and 1 or 3), #odds), 74)
	local shortest, longest = math.huge, 0
	for i, o in ipairs(odds) do
		local def = Config.Dragons[o.species]
		local rarity = Config.Rarities[def.rarity]
		shortest, longest = math.min(shortest, def.breedTime), math.max(longest, def.breedTime)
		local pct = o.chance * 100
		local cell = new("Frame", { BackgroundColor3 = D.tile, LayoutOrder = i, Parent = cells }, { corner(14), outline(3, rarity.color:Lerp(D.edge, 0.35)) })
		local holder = new("Frame", { Position = UDim2.fromOffset(5, 9), Size = UDim2.fromOffset(50, 56), BackgroundTransparency = 1, Parent = cell })
		backdrop(holder, o.species, 12)
		UI.viewport(holder, kit.eggModel(o.species)())
		for j, row in ipairs({ { def.name, 16, TEXT }, { Config.ElementEmojis(o.species) .. " " .. rarity.name, 13, rarity.color },
			{ math.floor(pct * 10 + 0.5) / 10 .. "%", 17, D.gold } }) do
			label({ Position = UDim2.fromOffset(58, 7 + (j - 1) * 20), Size = UDim2.new(1, -62, 0, 20), Text = row[1], TextSize = row[2], TextColor3 = row[3],
				TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Stroke = 2, Parent = cell })
		end
	end
	if prismora then
		kit.hint("🌈 Prismora is guaranteed by your " .. Config.PrismoraGuarantee .. "th try. Otherwise you get a parent's species.")
	end
	local fixed = Config.BreedFixedTime(odds)
	return fixed or shortest, fixed or longest
end

local function parentCard(cells, order, id, dragon)
	local index = table.find(selection, id)
	local allowed = dragon.level >= Config.BreedMinLevel
	local card = new("TextButton", {
		BackgroundColor3 = allowed and D.tile or LOCKED, AutoButtonColor = false, Text = "", LayoutOrder = order, Parent = cells,
	}, { corner(14), outline(index and 5 or 3, index and PAD_COLORS[index] or D.edge) })
	local top = new("Frame", { Size = UDim2.new(1, 0, 0, 84), BackgroundTransparency = 1, Parent = card })
	if allowed then
		backdrop(top, dragon.species, 14)
	end
	local vf = UI.viewport(top, kit.dragonModel(dragon.species, dragon.level)())
	local info, rarityColor, growth = dragonInfo(dragon.species, dragon.level)
	line(card, 86, 22, Config.DragonDisplayName(dragon), 17, allowed and TEXT or MUTED, 2)
	line(card, 107, 19, info, 14, allowed and rarityColor or MUTED, 2)
	line(card, 126, 19, growth, 14, allowed and TEXT or MUTED)
	local text, color
	if index then
		text, color = "Parent " .. index, PAD_COLORS[index]:Lerp(D.edge, 0.3)
	elseif allowed then
		text, color = "Available", Color3.fromRGB(52, 150, 70)
	else
		text, color = "🔒 Needs Lv " .. Config.BreedMinLevel, Color3.fromRGB(70, 70, 90)
		vf.ImageColor3 = Color3.fromRGB(110, 110, 130)
	end
	UI.pill({ Position = UDim2.new(0, 7, 1, -35), Size = UDim2.new(1, -14, 0, 28), Text = text, TextSize = 15, Color = color, Transparency = 0, StrokeThickness = 2, Parent = card })
	if allowed then
		UI.bounce(card)
	end
	card.Activated:Connect(function()
		if allowed then
			toggle(id)
		else
			kit.showToast("Feed this dragon to level " .. Config.BreedMinLevel .. " first 🍖", "warn")
		end
	end)
end

local function chooseView(state)
	local minLevel = Config.BreedMinLevel
	for i = #selection, 1, -1 do
		local dragon = state.dragons[selection[i]]
		if not dragon or dragon.level < minLevel then
			table.remove(selection, i)
		end
	end
	local function spec(id)
		local dragon = id and state.dragons[id]
		return dragon and {
			species = dragon.species, level = dragon.level, name = Config.DragonDisplayName(dragon),
			onRemove = function()
				toggle(id)
			end,
		} or nil
	end
	local a, b = selection[1], selection[2]
	local split = kit.layout().split
	altar(spec(a), spec(b), nil, split and a ~= nil and b ~= nil)

	if a and b then
		kit.homeNotice({ kind = "breeding", a = state.dragons[a].species, b = state.dragons[b].species })
		local plan = Config.PlanFood(state, Config.BreedFoodCost)
		local begin = {
			text = "💞 Start breeding · " .. Config.BreedFoodCost .. " 🍖", color = C.purple, enabled = plan ~= nil,
			onClick = function()
				start(a, b)
			end,
		}
		if split then
			-- sous l'autel, toujours visible
			begin.size, begin.textSize = UDim2.new(1, -4, 0, 50), 18
			UI.makeButton(kit.useSide(math.floor(kit.layout().contentW * 0.46)), begin).Position = UDim2.new(0, 0, 1, -52)
		else
			kit.addButtons({ begin })
		end
		if plan then
			local uses = {}
			for _, food in ipairs(Config.Foods) do
				if plan[food.id] then
					table.insert(uses, plan[food.id] .. " " .. food.icon .. " " .. food.name)
				end
			end
			kit.hint("🍖 Uses " .. table.concat(uses, " + "))
		else
			kit.addText(string.format("Not enough food: %s / %d 🍖. Grow more at your farm 🌾", UI.fmtBig(Config.InventoryValue(state)), Config.BreedFoodCost), C.orange)
		end
		local shortest, longest = offspring(state.dragons[a].species, state.dragons[b].species)
		kit.hint("⏱ Takes " .. Config.FormatTime(shortest) .. (longest > shortest and (" to " .. Config.FormatTime(longest) .. ", depending on the egg") or ""))
	else
		kit.hint("Needs 2 dragons of level " .. minLevel .. "+ and " .. Config.BreedFoodCost .. " 🍖 of food (you have " .. UI.fmtBig(Config.InventoryValue(state)) .. ")")
	end

	-- disponibles d'abord, puis par niveau
	local ids = {}
	for id in pairs(state.dragons) do
		table.insert(ids, id)
	end
	table.sort(ids, function(x, y)
		local dx, dy = state.dragons[x], state.dragons[y]
		if dx.level ~= dy.level then
			return dx.level > dy.level
		end
		return tonumber(x) < tonumber(y)
	end)
	kit.sectionTitle("Your Dragons", 170)
	if #ids < 2 then
		kit.addText("You need at least 2 dragons. Buy eggs at the Dragon Haven Shop 🥚", C.orange)
		kit.addButtonRow("🛒 Go to the shop", C.gold, function()
			kit.openShop("supplies")
		end)
	end
	local cells = grid(kit.layout().compact and 2 or 3, 188)
	for i, id in ipairs(ids) do
		parentCard(cells, i, id, state.dragons[id])
	end
end

function SanctuaryView.Render()
	local state = kit.getState()
	if state.breeding then
		progressView(state, state.breeding)
	else
		chooseView(state)
	end
	history(state)
end

return SanctuaryView
