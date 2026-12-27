-- Dragon Haven : livre des dragons (espèces découvertes et fiche de chaque espèce).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("DragonHaven")
local Config = require(Shared:WaitForChild("Config"))
local UI = require(script.Parent:WaitForChild("UI"))
local DragonBuilder = require(Shared:WaitForChild("DragonBuilder"))

local BookView = {}

local C, D = UI.C, UI.D
local TEXT, MUTED = C.white, C.muted
local new, label, corner, outline = UI.new, UI.label, UI.corner, UI.outline
local bounce, viewport = UI.bounce, UI.viewport

local kit -- briques du script principal

function BookView.Init(k)
	kit = k
end

local bookSpeciesView -- défini plus bas

-- Silhouette : toutes les pièces en noir (espèce pas encore découverte)
local function silhouette(model)
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Color = Color3.fromRGB(25, 22, 35)
			d.Material = Enum.Material.SmoothPlastic
		elseif d:IsA("Light") then
			d:Destroy()
		end
	end
	return model
end

local function speciesHint(species)
	local def = Config.Dragons[species]
	if def.eggCost then
		return "Egg shop · Lv " .. Config.SpeciesMinLevel(species)
	end
	return "Breeding"
end

local function bookView()
	local state = kit.getState()
	local found, total = Config.BookProgress(state)
	kit.addText(string.format("Discovered %d / %d species", found, total), TEXT, 22)
	local bar = new("Frame", {
		Size = UDim2.new(1, 0, 0, 24),
		BackgroundColor3 = Color3.fromRGB(22, 22, 36),
		LayoutOrder = kit.nextOrder(),
		Parent = kit.content,
	}, { corner(12), outline(3, D.edge) })
	new("Frame", {
		Size = UDim2.fromScale(total > 0 and found / total or 0, 1),
		BackgroundColor3 = C.white,
		Parent = bar,
	}, { corner(12), UI.gradient(Color3.fromRGB(220, 165, 255), Color3.fromRGB(135, 65, 220)) })
	label({ Size = UDim2.fromScale(1, 1), Text = math.floor(total > 0 and found / total * 100 or 0) .. "%", TextSize = 15, Stroke = 2, ZIndex = 2, Parent = bar })

	local grid = new("Frame", {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		LayoutOrder = kit.nextOrder(),
		Parent = kit.content,
	}, {
		new("UIGridLayout", {
			CellSize = UDim2.fromOffset(126, 160),
			CellPadding = UDim2.fromOffset(10, 10),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
	for i, species in ipairs(Config.DragonOrder) do
		local def = Config.Dragons[species]
		local entry = state.book and state.book[species]
		local rarity = Config.Rarities[def.rarity]
		-- découverte : carte à rayures dans la couleur de l'espèce ; sinon tuile sombre
		local card = new("TextButton", {
			BackgroundColor3 = entry and C.white or Color3.fromRGB(26, 28, 46),
			BackgroundTransparency = entry and 1 or 0,
			AutoButtonColor = false,
			Text = "",
			LayoutOrder = i,
			Parent = grid,
		}, { corner(14), outline(3, entry and D.edge or Color3.fromRGB(70, 74, 110)) })
		if entry then
			local tint = (Config.DragonColors(species))
			new("Frame", {
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = C.white,
				Parent = card,
			}, { corner(14), UI.gradient(kit.lighter(tint, 0.25), kit.darker(tint, 0.35)) })
			UI.stripes(card, 14)
		end
		local holder = new("Frame", {
			Position = UDim2.fromOffset(6, 6),
			Size = UDim2.new(1, -12, 0, 96),
			BackgroundTransparency = 1,
			Parent = card,
		})
		local model = kit.pooledModel("book:" .. species .. ":" .. tostring(entry ~= nil), function()
			local m = DragonBuilder.Build(species, Config.Stages[#Config.Stages].minLevel)
			return if entry then m else silhouette(m)
		end)
		viewport(holder, model)
		label({
			Position = UDim2.fromOffset(4, 104),
			Size = UDim2.new(1, -8, 0, 24),
			Text = entry and def.name or "???",
			TextSize = 18,
			TextColor3 = TEXT,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Stroke = 2,
			Parent = card,
		})
		UI.pill({
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, 129),
			Size = UDim2.new(1, -14, 0, 22),
			Text = entry and (Config.ElementEmojis(species) .. " " .. rarity.name) or speciesHint(species),
			TextSize = 13,
			TextColor3 = entry and rarity.color:Lerp(TEXT, 0.15) or MUTED,
			Color = D.edge,
			Transparency = 0.35,
			StrokeThickness = 2,
			Parent = card,
		})
		bounce(card)
		card.Activated:Connect(function()
			if entry then
				kit.openView("📖 " .. def.name, C.purple, function()
					bookSpeciesView(species)
				end)
			else
				kit.showToast("Not discovered yet · " .. speciesHint(species), "warn")
			end
		end)
	end
end

function BookView.Open()
	kit.openView("📖 Dragon Book", C.purple, bookView)
end

bookSpeciesView = function(species)
	local state = kit.getState()
	local def = Config.Dragons[species]
	local entry = state.book and state.book[species]
	local rarity = Config.Rarities[def.rarity]
	kit.setBack(BookView.Open)
	if not entry then
		kit.addText("You haven't discovered this species yet.")
		kit.addButtonRow("← Dragon Book", C.purple, BookView.Open)
		return
	end
	-- Les 3 stades côte à côte
	local row = new("Frame", {
		Size = UDim2.new(1, 0, 0, 170),
		BackgroundTransparency = 1,
		LayoutOrder = kit.nextOrder(),
		Parent = kit.content,
	}, {
		new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	local n = #Config.Stages
	for i, stage in ipairs(Config.Stages) do
		local tint = (Config.DragonColors(species))
		local card = new("Frame", {
			Size = UDim2.new(1 / n, -8 * (n - 1) / n, 1, 0),
			BackgroundTransparency = 1,
			LayoutOrder = i,
			Parent = row,
		}, { corner(14), outline(3, D.edge) })
		-- dégradé sur un fond à part (posé sur le parent, il masquerait le ViewportFrame)
		new("Frame", {
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = C.white,
			Parent = card,
		}, { corner(14), UI.gradient(kit.lighter(tint, 0.25), kit.darker(tint, 0.35)) })
		UI.stripes(card, 14)
		local holder = new("Frame", { Size = UDim2.new(1, 0, 1, -30), BackgroundTransparency = 1, Parent = card })
		viewport(holder, kit.dragonModel(species, stage.minLevel)(), nil, 1.18)
		UI.pill({
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -6),
			Size = UDim2.new(1, -12, 0, 24),
			Text = stage.name .. " · Lv " .. stage.minLevel .. "+",
			TextSize = 14,
			Color = D.edge,
			Transparency = 0.35,
			StrokeThickness = 2,
			Parent = card,
		})
	end
	kit.addText(def.name, TEXT, 26).Font = UI.TITLE_FONT
	kit.addText(rarity.name .. " · " .. Config.ElementNames(species), rarity.color:Lerp(TEXT, 0.15), 18)
	kit.addText(def.description, MUTED, 17)
	kit.addText("Base stats (Lv 1):", TEXT, 17)
	kit.addStats(Config.DragonStats(species, 1))
	local when = entry.at and entry.at > 0 and os.date("%b %d, %Y", math.floor(entry.at)) or "before the Dragon Book"
	kit.addText(string.format("First discovered %s · from %s · hatched ×%d", when, kit.sourceText[entry.via] or tostring(entry.via), entry.count or 1), MUTED, 15)
	kit.addButtonRow("← Dragon Book", C.purple, BookView.Open)
end

return BookView
