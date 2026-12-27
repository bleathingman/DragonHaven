-- Dragon Haven : menus Construire, habitat, amélioration / déplacement / vente d'un bâtiment, achat de terrain.
-- Rien n'est décidé ici : le client demande (build, move, upgrade, sellBuilding, collect, expand), le serveur vérifie.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("DragonHaven")
local Config = require(Shared:WaitForChild("Config"))
local UI = require(script.Parent:WaitForChild("UI"))
local Placement = require(script.Parent:WaitForChild("Placement"))
local FarmView = require(script.Parent:WaitForChild("FarmView"))
local VisitView = require(script.Parent:WaitForChild("VisitView"))

local BuildView = {}

local player = Players.LocalPlayer
local C = UI.C
local fmtNum, fmtBig = UI.fmtNum, UI.fmtBig

local kit -- briques du script principal

function BuildView.Init(k)
	kit = k
end

-- Modèle d'un de mes bâtiments dans le monde (pour le masquer pendant un déplacement)
function BuildView.FindModel(id)
	local plots = workspace:FindFirstChild("DragonHaven") and workspace.DragonHaven:FindFirstChild("Plots")
	for _, plot in ipairs(plots and plots:GetChildren() or {}) do
		if plot:GetAttribute("OwnerUserId") == player.UserId then
			local folder = plot:FindFirstChild("Dynamic") and plot.Dynamic:FindFirstChild("Buildings")
			return folder and folder:FindFirstChild("Building" .. id)
		end
	end
	return nil
end

function BuildView.Start(kind, element)
	-- on construit chez soi : retour automatique depuis le hub ou une visite
	if not VisitView.EnsureHome() then
		return
	end
	local state = kit.getState()
	local cost = Config.BuildCost(kind, element, state)
	local name = kind == "habitat" and (Config.Elements[element].name .. " Habitat") or Config.FarmTiers[1].name
	kit.closeView()
	Placement.Start({
		kind = kind,
		element = element,
		level = 1,
		cost = cost,
		title = "🔨 " .. name .. " · " .. (cost > 0 and ("💰 " .. cost) or "FREE"),
		getData = kit.getState,
		onConfirm = function(gx, gz, rot)
			return kit.tryAct("build", kind, element or "", gx, gz, rot)
		end,
	})
end

local function startMove(id)
	local b = kit.getState().buildings[id]
	if not b or not VisitView.EnsureHome() then
		return
	end
	kit.closeView()
	Placement.Start({
		kind = b.kind,
		element = b.element,
		level = b.level,
		rot = b.rot,
		buildingId = id,
		original = BuildView.FindModel(id),
		title = "📦 Move: " .. Config.BuildingTitle(b),
		getData = kit.getState,
		onConfirm = function(gx, gz, rot)
			return kit.tryAct("move", id, gx, gz, rot)
		end,
	})
end

-- Pourquoi un bouton de prix est grisé ; nil s'il ne l'est pas
local function whyNot(cost, minLevel)
	if minLevel and kit.playerLevel() < minLevel then
		return "Reach level " .. minLevel .. " first ⭐"
	end
	local missing = cost - kit.getState().gold
	return missing > 0 and ("Not enough gold: " .. fmtBig(math.ceil(missing)) .. " 💰 more to go") or nil
end

local function buildView()
	local state = kit.getState()
	kit.readyRows("build")
	kit.addText("Pick a building, then place it on your island.")
	local level = kit.playerLevel()
	for _, element in ipairs(Config.ElementOrder) do
		local e = Config.Elements[element]
		local unlocked = level >= e.minLevel
		local row = kit.addRow({
			title = e.name .. " Habitat",
			subtitle = "For " .. e.emoji .. " dragons · " .. Config.HabitatLevels[1].capacity .. " slots",
			color = e.color,
			icon = e.emoji,
			buttons = {
				{
					text = unlocked and ("💰 " .. e.habitatCost) or ("⭐ Lv " .. e.minLevel),
					color = C.gold,
					width = 110,
					enabled = unlocked and state.gold >= e.habitatCost,
					why = whyNot(e.habitatCost, e.minLevel),
					onClick = function()
						BuildView.Start("habitat", element)
					end,
				},
			},
		})
		kit.mark(row, "habitat:" .. element)
	end
	local farmCost = Config.BuildCost("farm", nil, state)
	local farmRow = kit.addRow({
		title = Config.FarmTiers[1].name,
		subtitle = "Grows food 🍖 for your dragons",
		color = C.brown,
		icon = "🌾",
		buttons = {
			{
				text = farmCost > 0 and ("💰 " .. farmCost) or "FREE",
				color = C.gold,
				width = 110,
				enabled = state.gold >= farmCost,
				why = whyNot(farmCost),
				onClick = function()
					BuildView.Start("farm")
				end,
			},
		},
	})
	kit.mark(farmRow, "farm")
	kit.addText("💡 Out of space? Unlock new land 🔒 at the edges of your island.")
end

-- Amélioration, déplacement et vente d'un bâtiment (commun aux habitats et aux fermes)
function BuildView.ManageSection(id, b)
	local state = kit.getState()
	kit.sectionTitle("Building · Lv " .. b.level .. "/" .. Config.MaxBuildingLevel(b.kind), 220)
	local cost, minLevel = Config.UpgradeInfo(b)
	if cost then
		local nextLevel = b.level + 1
		local subtitle
		if b.kind == "habitat" then
			local row = Config.HabitatLevels[nextLevel]
			subtitle = string.format("Lv %d: %d slots · holds %d 💰", nextLevel, row.capacity, row.goldCap)
		else
			subtitle = Config.FarmTiers[nextLevel].slots .. " slots · 3 new foods · crops keep growing"
		end
		local levelOk = kit.playerLevel() >= minLevel
		kit.addRow({
			full = true,
			title = b.kind == "farm" and Config.FarmTiers[nextLevel].name or "Upgrade",
			subtitle = subtitle,
			color = b.kind == "farm" and Config.FarmTiers[nextLevel].color or C.purple,
			icon = "⬆️",
			model = b.kind == "farm" and function()
				return FarmView.FarmModel(nextLevel)
			end or nil,
			buttons = {
				{
					text = levelOk and ("💰 " .. fmtBig(cost)) or ("⭐ Lv " .. minLevel),
					color = C.gold,
					width = 110,
					enabled = levelOk and state.gold >= cost,
					why = whyNot(cost, minLevel),
					onClick = function()
						kit.act("upgrade", id)
					end,
				},
			},
		})
	else
		kit.addText("✨ Max level reached.")
	end
	kit.addButtons({
		{
			text = "📦 Move",
			color = C.blue,
			onClick = function()
				startMove(id)
			end,
		},
		-- ferme plantée : la culture est perdue à la vente, on le dit avant de confirmer
		kit.confirmButton({ text = "Sell", color = C.red }, "+" .. Config.BuildingSellValue(b) .. " 💰" .. (b.jobs and next(b.jobs) and ", crops lost?" or "?"), function()
			if kit.tryAct("sellBuilding", id) then
				kit.closeView()
			end
		end),
	})
end

local function habitatView(id)
	local state = kit.getState()
	local b = state.buildings[id]
	if not b or b.kind ~= "habitat" then
		kit.addText("This habitat no longer exists.")
		return
	end
	local stats = Config.HabitatStats(b)
	local mult = Config.IslandGoldMult(b)
	local isle = Config.BuildingIsland(b)
	local bonusText = mult > 1 and string.format(" · %s +%d%%", isle.emoji, math.floor((mult - 1) * 100 + 0.5)) or ""
	kit.addRow({
		full = true,
		title = "Stored gold",
		subtitle = function()
			local latest = kit.getState()
			return string.format("%d / %d 💰 · +%s/min%s", math.floor(Config.HabitatGold(latest, id, kit.now())), stats.goldCap,
				fmtNum(math.floor(Config.HabitatRate(latest, id) * 600) / 10), bonusText)
		end,
		color = C.gold,
		icon = "💰",
		buttons = {
			{
				text = "Collect",
				color = C.gold,
				width = 110,
				onClick = function()
					kit.act("collect", id)
				end,
			},
		},
	})
	local ids = Config.HabitatDragons(state, id)
	kit.sectionTitle(string.format("Dragons %d/%d", #ids, stats.capacity))
	if #ids == 0 then
		kit.addText("No dragons here yet. Buy an egg 🥚, then place it from your hatchery!")
	end
	for _, dragonId in ipairs(ids) do
		kit.dragonRow(dragonId)
	end
	BuildView.ManageSection(id, b)
end

function BuildView.OpenBuilding(id)
	local b = kit.getState().buildings[id]
	if not b then
		return
	end
	if b.kind == "habitat" then
		kit.openView(Config.BuildingTitle(b), Config.Elements[b.element].color, function()
			habitatView(id)
		end)
	else
		-- en-tête repris à chaque affichage : il change quand la ferme est améliorée
		kit.openView(Config.BuildingTitle(b), Config.FarmTier(b).color, function()
			local current = kit.getState().buildings[id]
			if current then
				kit.setHeader(Config.BuildingTitle(current), Config.FarmTier(current).color)
			end
			FarmView.Farm(id)
		end)
	end
end

local function expandView(zoneId)
	local state = kit.getState()
	local zone = Config.ZoneById[zoneId]
	if not zone then
		kit.addText("This land doesn't exist.")
		return
	end
	if Config.ZoneUnlocked(state, zone) then
		kit.addText("✨ You already own this land. Build on it with the 🔨 Build menu!")
		return
	end
	local levelOk = kit.playerLevel() >= (zone.minLevel or 1)
	local isle = zone.island and Config.Islands[zone.island]
	local needs = zone.requires and Config.ZoneById[zone.requires]
	local waiting = needs and not Config.ZoneUnlocked(state, needs)
	kit.addRow({
		full = true,
		title = (isle and not zone.requires) and (isle.emoji .. " " .. isle.name) or zone.name,
		subtitle = string.format("%d × %d tiles · level %d required", zone.x1 - zone.x0, zone.z1 - zone.z0, zone.minLevel or 1),
		color = C.green,
		icon = isle and isle.emoji or "🏝️",
		buttons = {
			{
				text = waiting and "🔒" or (levelOk and ("💰 " .. zone.cost) or ("⭐ Lv " .. zone.minLevel)),
				color = C.gold,
				width = 120,
				enabled = not waiting and levelOk and state.gold >= zone.cost,
				onClick = function()
					if kit.tryAct("expand", zoneId) then
						kit.closeView()
					end
				end,
			},
		},
	})
	if waiting then
		kit.addText("Unlock the " .. needs.name .. " first, then buy its other plots.", C.orange)
	elseif isle then
		local e = Config.Elements[isle.element]
		kit.addText(string.format("%s %s habitats built on the %s make +%d%% gold!", e.emoji, e.name, isle.name, math.floor(isle.bonus * 100)))
		if not zone.requires then
			kit.addText("Unlocking the island gives you its first plot. Its 3 other plots can be bought later.")
		end
	else
		kit.addText("Expand your island to build more habitats and farms.")
	end
end

function BuildView.OpenExpand(zoneId)
	local zone = Config.ZoneById[zoneId]
	kit.openView("🏝️ " .. (zone and zone.name or "Land"), C.green, function()
		expandView(zoneId)
	end)
end

function BuildView.Open()
	kit.openView("🔨 Build", C.orange, buildView)
end

return BuildView
