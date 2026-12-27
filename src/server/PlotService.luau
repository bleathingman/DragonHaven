-- Dragon Haven : attribution des îles et affichage de leur contenu
-- (bâtiments sur la grille, dragons, œufs, terrains à débloquer).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local Shared = ReplicatedStorage:WaitForChild("DragonHaven")
local Config = require(Shared:WaitForChild("Config"))
local Grid = require(Shared:WaitForChild("Grid"))
local DragonBuilder = require(Shared:WaitForChild("DragonBuilder"))
local BuildingBuilder = require(Shared:WaitForChild("BuildingBuilder"))
local FoodBuilder = require(Shared:WaitForChild("FoodBuilder"))
local SanctuaryBuilder = require(Shared:WaitForChild("SanctuaryBuilder"))

local PlotService = {}

-- Dragons dont le surnom n'a pas pu être filtré à l'arrivée du joueur : on affiche le nom de l'espèce.
-- Non enregistré (clés faibles : disparaît avec la table du dragon).
PlotService.HiddenNicknames = setmetatable({}, { __mode = "k" })

local plotsFolder = workspace:WaitForChild("DragonHaven"):WaitForChild("Plots")

local newPart = BuildingBuilder.NewPart

local plotOwner = {} -- plot -> player
local playerPlot = {} -- player -> plot
local buildingRefs = {} -- player -> { [id] = { model, label, prompt, crops, cf, stage } }
local staticRefs = {} -- player -> { hatcheryLabel, sanctuaryLabel }

local function billboard(adornee, offsetY, w, h, maxDist)
	local gui = Instance.new("BillboardGui")
	gui.Name = "DH_Label"
	gui.Size = UDim2.fromOffset(w, h)
	gui.StudsOffset = Vector3.new(0, offsetY, 0)
	gui.MaxDistance = maxDist or 90
	gui.LightInfluence = 0
	-- style du jeu (docs/ARCHITECTURE.md) : FredokaOne, texte blanc à contour foncé épais
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.TextScaled = true
	label.Font = Enum.Font.FredokaOne
	label.TextColor3 = Color3.new(1, 1, 1)
	label.Text = ""
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 2
	stroke.Color = Color3.fromRGB(30, 22, 48)
	stroke.Parent = label
	label.Parent = gui
	gui.Parent = adornee
	return label
end

-- Panneaux « vivants » (habitats, fermes, couveuse, sanctuaire) : le serveur ne pose que des attributs
-- (heures, quantités), qui changent rarement ; le texte et ses comptes à rebours sont calculés par
-- chaque client (src/client/IslandLabels.luau). Attribut LiveKind = habitat | farm | hatchery | sanctuary.
local LIVE_TAG = "DH_LiveLabel"
local renderDragons -- défini plus bas (section Rendu)

local function setAttr(inst, name, value)
	if inst:GetAttribute(name) ~= value then
		inst:SetAttribute(name, value)
	end
end

local function makeLive(label, kind)
	label:SetAttribute("LiveKind", kind)
	CollectionService:AddTag(label, LIVE_TAG)
	return label
end

local function addPrompt(att, owner, action, key, actionText, objectText, keyCode, padKey)
	local p = Instance.new("ProximityPrompt")
	p.ActionText = actionText
	p.ObjectText = objectText or ""
	p.KeyboardKeyCode = keyCode or Enum.KeyCode.E
	p.GamepadKeyCode = padKey or Enum.KeyCode.ButtonX
	p.HoldDuration = 0
	p.MaxActivationDistance = 16
	p.RequiresLineOfSight = false
	p:SetAttribute("DH_Owner", owner.UserId)
	p:SetAttribute("DH_Action", action)
	if key then
		p:SetAttribute("DH_Slot", key)
	end
	p.Parent = att
	return p
end

local function newAttachment(parent, pos)
	local att = Instance.new("Attachment")
	att.Name = "DH_Prompt"
	att.Position = pos
	att.Parent = parent
	return att
end

local function dynamicFolder(plot, name)
	local dyn = plot:FindFirstChild("Dynamic")
	local folder = dyn:FindFirstChild(name)
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = name
		folder.Parent = dyn
	end
	return folder
end

----------------------------------------------------------------------
-- Cultures
----------------------------------------------------------------------

-- Plants d'un emplacement de ferme (bed : BuildingBuilder, refs.beds) ; reconstruits seulement quand la
-- production ou son stade change. Stade : 0 vide, 1 pousse, 2 jeune plant, 3 prêt (fruits visibles).
local function renderBed(ref, slot, foodId, stage)
	local name = "Slot" .. slot
	local old = ref.crops:FindFirstChild(name)
	if old then
		old:Destroy()
	end
	local bed = ref.beds[slot]
	if stage == 0 or not bed then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = name
	for i, spot in ipairs(bed) do
		FoodBuilder.BuildPlant(folder, ref.cf * CFrame.new(spot) * CFrame.Angles(0, i * 1.7, 0), foodId, stage)
	end
	folder.Parent = ref.crops
end

local function jobStage(job, now)
	if not job then
		return 0
	end
	local left = job.readyAt - now
	if left <= 0 then
		return 3
	end
	return left <= (job.readyAt - job.startedAt) / 2 and 2 or 1
end

----------------------------------------------------------------------
-- Attribution des îles
----------------------------------------------------------------------

local function setSign(plot, text)
	local sign = plot:FindFirstChild("OwnerSign")
	if sign then
		for _, d in ipairs(sign:GetDescendants()) do
			if d:IsA("TextLabel") then
				d.Text = text
			end
		end
	end
end

-- Tour de la couveuse (BuildingBuilder.BuildHatchery), reconstruite seulement quand le niveau change.
-- Renvoie les emplacements des œufs (repère du socle).
local towerSpots = {} -- plot -> { Vector3 }
local function buildTower(plot, level)
	local hatchery = plot.Hatchery
	local old = hatchery:FindFirstChild("Tower")
	if old and old:GetAttribute("Level") == level and towerSpots[plot] then
		return towerSpots[plot]
	end
	if old then
		old:Destroy()
	end
	local tower, spots = BuildingBuilder.BuildHatchery(level)
	tower:SetAttribute("Level", level)
	tower:PivotTo(hatchery.Base.CFrame)
	tower.Parent = hatchery
	towerSpots[plot] = spots
	return spots
end

-- Bâtiments fixes (sanctuaire, boutique) : l'ancien décor enregistré dans la place est retiré, sa pièce
-- principale devient un repère invisible (elle garde les invites et l'étiquette), et le nouveau
-- bâtiment est posé au sol à la même place.
local function replaceDecor(holder, keepName, template)
	local keep = holder and holder:FindFirstChild(keepName)
	if not keep then
		return
	end
	for _, child in ipairs(holder:GetChildren()) do
		if child ~= keep then
			child:Destroy()
		end
	end
	for _, d in ipairs(keep:GetDescendants()) do
		if d:IsA("BasePart") or d:IsA("GuiBase") then
			d:Destroy()
		end
	end
	keep.Transparency = 1
	keep.CanCollide = false
	keep.CanQuery = false
	local building = template:Clone()
	building:PivotTo(keep.CFrame * CFrame.new(0, -keep.Size.Y / 2, 0))
	building.Parent = holder
end

local sanctuaryTemplate, shopTemplate = BuildingBuilder.BuildSanctuary(), BuildingBuilder.BuildShop()
CollectionService:AddTag(sanctuaryTemplate, "DH_Sanctuary") -- animé par le client (SanctuaryFx)
for _, plot in ipairs(plotsFolder:GetChildren()) do
	replaceDecor(plot:FindFirstChild("Sanctuary"), "Base", sanctuaryTemplate)
	replaceDecor(plot:FindFirstChild("Shop"), "Counter", shopTemplate)
end
sanctuaryTemplate:Destroy()
shopTemplate:Destroy()

-- Exemples montrés en mode Edit seulement (tools/studio/edit_preview.luau)
local editPreview = workspace:FindFirstChild("DH_EditPreview")
if editPreview then
	editPreview:Destroy()
end

-- Au démarrage : l'ancien décor fixe de la couveuse (enregistré dans la place) est retiré, le socle
-- devient invisible (il garde les invites et l'étiquette) et chaque île reçoit une tour de niveau 1.
for _, plot in ipairs(plotsFolder:GetChildren()) do
	local hatchery = plot:FindFirstChild("Hatchery")
	if hatchery and hatchery:FindFirstChild("Base") then
		for _, child in ipairs(hatchery:GetChildren()) do
			if child.Name ~= "Base" then
				child:Destroy()
			end
		end
		hatchery.Base.Transparency = 1
		buildTower(plot, 1)
	end
end

function PlotService.Assign(player)
	local plots = plotsFolder:GetChildren()
	table.sort(plots, function(a, b)
		return (a:GetAttribute("PlotIndex") or 0) < (b:GetAttribute("PlotIndex") or 0)
	end)
	for _, plot in ipairs(plots) do
		if not plotOwner[plot] then
			plotOwner[plot] = player
			playerPlot[player] = plot
			buildingRefs[player] = {}
			staticRefs[player] = {}
			plot:SetAttribute("OwnerUserId", player.UserId)

			local dyn = Instance.new("Folder")
			dyn.Name = "Dynamic"
			dyn.Parent = plot
			setSign(plot, player.DisplayName .. "'s Island")

			local refs = staticRefs[player]
			local hBase = plot.Hatchery.Base
			addPrompt(newAttachment(hBase, Vector3.new(0, 3, -9)), player, "hatchery", nil, "Open", "Hatchery")
			refs.hatcheryLabel = makeLive(billboard(hBase, 22, 260, 110, 70), "hatchery") -- au-dessus du toit de la tour

			local sBase = plot.Sanctuary.Base
			addPrompt(newAttachment(sBase, Vector3.new(0, 3, -9)), player, "sanctuary", nil, "Open", "Breeding Sanctuary")
			refs.sanctuaryLabel = makeLive(billboard(sBase, 22, 260, 76, 70), "sanctuary") -- au-dessus de la grande gemme
			refs.sanctuaryLabel:SetAttribute("MinLevel", Config.BreedMinLevel)

			local counter = plot.Shop.Counter
			addPrompt(newAttachment(counter, Vector3.new(0, 1, -2.5)), player, "shop", nil, "Browse", "Dragon Haven Shop")
			return plot
		end
	end
	return nil
end

function PlotService.Release(player)
	local plot = playerPlot[player]
	if not plot then
		return
	end
	local dyn = plot:FindFirstChild("Dynamic")
	if dyn then
		dyn:Destroy()
	end
	for _, d in ipairs(plot:GetDescendants()) do
		if d.Name == "DH_Prompt" or d.Name == "DH_Label" then
			d:Destroy()
		end
	end
	local sanctuary = plot.Sanctuary:FindFirstChild("SanctuaryBuilding")
	if sanctuary then
		setAttr(sanctuary, "BreedReadyAt", nil)
	end
	setSign(plot, "Free Island")
	buildTower(plot, 1)
	plot:SetAttribute("OwnerUserId", nil)
	plotOwner[plot] = nil
	playerPlot[player] = nil
	buildingRefs[player] = nil
	staticRefs[player] = nil
end

function PlotService.GetSpawn(player)
	local plot = playerPlot[player]
	-- 10 studs vers l'intérieur de l'île pour que la caméra ne passe pas derrière l'arche d'entrée
	return plot and plot.Spawn.CFrame * CFrame.new(0, 0, 10) * CFrame.Angles(0, math.pi, 0)
end

-- Joueur qui possède une île sur ce serveur, d'après son identifiant
function PlotService.FindOwner(userId)
	for owner in pairs(playerPlot) do
		if owner.UserId == userId then
			return owner
		end
	end
	return nil
end

-- Propriétaire (UserId) de l'île située à cette position, îles bonus comprises ; 0 = île libre,
-- nil = ni sur une île ni sur ses îles bonus (hub, ponts, vide)
local ISLAND_RADIUS, BONUS_RADIUS = 116, 70 -- studs : îles de 220 et 128 de diamètre, avec une marge
function PlotService.OwnerAt(position)
	for _, plot in ipairs(plotsFolder:GetChildren()) do
		local p = plot.Origin.CFrame:PointToObjectSpace(position)
		local inside = Vector2.new(p.X, p.Z).Magnitude < ISLAND_RADIUS
		for _, isle in pairs(Config.Islands) do
			inside = inside or Vector2.new(p.X - isle.cx * Config.GridCell, p.Z - isle.cz * Config.GridCell).Magnitude < BONUS_RADIUS
		end
		if inside then
			return plot:GetAttribute("OwnerUserId") or 0
		end
	end
	return nil
end

----------------------------------------------------------------------
-- Rendu
----------------------------------------------------------------------

function PlotService.RemoveBuilding(player, id)
	local refs = buildingRefs[player]
	local old = refs and refs[id]
	if old then
		old.model:Destroy()
		refs[id] = nil
	end
end

-- Dragons d'un habitat, mis à jour pièce par pièce : seul un dragon nouveau, parti, qui a changé de
-- niveau (taille) ou de place est reconstruit ; un renommage ne change que son étiquette.
-- ref.dragons : dragonId -> { model, tag, level, spot }
renderDragons = function(data, id, ref)
	local seen = {}
	local busy = Config.BreedingParents(data) -- parents en croisement : ils sont au sanctuaire
	for i, dragonId in ipairs(Config.HabitatDragons(data, id)) do
		local dragon = data.dragons[dragonId]
		local spot = BuildingBuilder.DragonSpot(i, dragon.species, dragon.level)
		if spot and not busy[dragonId] then
			seen[dragonId] = true
			local def = Config.Dragons[dragon.species]
			local cur = ref.dragons[dragonId]
			-- changer de place = reconstruire : le client anime chaque dragon autour de sa pose d'arrivée
			if cur and (cur.level ~= dragon.level or cur.spot ~= i) then
				cur.model:Destroy()
				cur = nil
			end
			if not cur then
				local dm = DragonBuilder.Build(dragon.species, dragon.level)
				dm:SetAttribute("Level", dragon.level)
				dm.Name = "Dragon" .. dragonId
				dm.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
				dm:PivotTo(ref.cf * CFrame.new(spot))
				-- place au sol dans l'habitat : le client y pose les dragons à profil (DragonProfiles)
				local ground = BuildingBuilder.GroundSpots[i]
				dm:SetAttribute("GroundSpot", ref.cf * Vector3.new(ground.X, BuildingBuilder.FloorHeight, ground.Y))
				dm:SetAttribute("Spot", i) -- le client décale les atterrissages selon la place
				local tag = billboard(dm.PrimaryPart, 4.5, 170, 28, 40)
				tag.TextColor3 = Config.Rarities[def.rarity].color
				CollectionService:AddTag(dm, "DH_Dragon")
				dm.Parent = ref.model
				cur = { model = dm, tag = tag, level = dragon.level, spot = i }
				ref.dragons[dragonId] = cur
			end
			local shown = PlotService.HiddenNicknames[dragon] and def.name or Config.DragonDisplayName(dragon)
			local text = shown .. " · Lv " .. dragon.level
			if cur.tag.Text ~= text then
				cur.tag.Text = text
			end
		end
	end
	for dragonId, cur in pairs(ref.dragons) do
		if not seen[dragonId] then
			cur.model:Destroy()
			ref.dragons[dragonId] = nil
		end
	end
end

-- Après un changement de dragons (éclosion, nourrissage, surnom, libération) : sans reconstruire l'habitat
function PlotService.RenderDragons(player, data, id, now)
	local ref = buildingRefs[player] and buildingRefs[player][id]
	if not ref or not ref.dragons then
		PlotService.RenderBuilding(player, data, id, now)
		return
	end
	renderDragons(data, id, ref)
	PlotService.UpdateBuilding(player, data, id, now)
end

function PlotService.RenderBuilding(player, data, id, now)
	local plot = playerPlot[player]
	if not plot or not buildingRefs[player] then
		return
	end
	PlotService.RemoveBuilding(player, id)
	local b = data.buildings[id]
	if not b then
		return
	end

	local model, parts = BuildingBuilder.Build(b.kind, b.element, b.level)
	model.Name = "Building" .. id
	local cf = Grid.PlotOrigin(plot) * Grid.LocalCFrame(b.kind, b.x, b.z, b.rot)
	model:PivotTo(cf)
	local ref = { model = model, cf = cf, dragons = {} }
	local title = Config.BuildingTitle(b)
	local att = newAttachment(parts.base, Vector3.new(0, 2.5, -11))
	ref.label = makeLive(billboard(parts.sign, 3.5, b.kind == "farm" and 260 or 230, b.kind == "farm" and 56 or 70, 55), b.kind)

	if b.kind == "habitat" then
		addPrompt(att, player, "collect", id, "Collect gold", title)
		addPrompt(att, player, "building", id, "Manage", title, Enum.KeyCode.F, Enum.KeyCode.ButtonY)
		renderDragons(data, id, ref)
	else
		ref.crops = parts.crops
		ref.beds = parts.beds
		ref.shown = {} -- emplacement -> "aliment:stade" affiché
		ref.prompt = addPrompt(att, player, "building", id, "Grow food", title)
		-- à côté de la récolte directe (E), F ouvre toujours le menu de la ferme
		addPrompt(att, player, "farmMenu", id, "Manage", title, Enum.KeyCode.F, Enum.KeyCode.ButtonY)
	end
	model.Parent = dynamicFolder(plot, "Buildings")
	buildingRefs[player][id] = ref
	PlotService.UpdateBuilding(player, data, id, now)
end

-- Terrains pas encore débloqués : plaque sombre, bordure, panneau et prompt « Agrandir »
function PlotService.RenderZones(player, data)
	local plot = playerPlot[player]
	if not plot then
		return
	end
	local folder = dynamicFolder(plot, "Zones")
	folder:ClearAllChildren()
	local origin = Grid.PlotOrigin(plot)
	local cell = Config.GridCell
	for _, zone in ipairs(Config.Zones) do
		if not Config.ZoneUnlocked(data, zone) then
			local w, d = (zone.x1 - zone.x0) * cell, (zone.z1 - zone.z0) * cell
			local center = origin * CFrame.new((zone.x0 + zone.x1) / 2 * cell, zone.y or 0, (zone.z0 + zone.z1) / 2 * cell)
			local model = Instance.new("Model")
			model.Name = "Zone_" .. zone.id
			local common = { CanCollide = false, CanQuery = false, CastShadow = false, Material = Enum.Material.SmoothPlastic }
			local plate = newPart(model, center * CFrame.new(0, 0.12, 0), {
				Name = "Plate", Size = Vector3.new(w, 0.2, d), Color = Color3.fromRGB(40, 40, 60), Transparency = 0.72,
				CanCollide = false, CanQuery = false, CastShadow = false, Material = Enum.Material.SmoothPlastic,
			})
			-- terrain sauvage (herbes, fleurs, rochers… ou lave / neige sur les îles bonus), retiré à l'achat
			BuildingBuilder.BuildWildLand(model, center * CFrame.new(0, 0.05, 0), w, d, zone.island or "meadow", zone.id)
			local border = Color3.fromRGB(255, 175, 40)
			for _, s in ipairs({ -1, 1 }) do
				local props = table.clone(common)
				props.Name, props.Color, props.Size = "Border", border, Vector3.new(w, 0.3, 0.5)
				newPart(model, center * CFrame.new(0, 0.2, s * (d / 2 - 0.25)), props)
				props = table.clone(common)
				props.Name, props.Color, props.Size = "Border", border, Vector3.new(0.5, 0.3, d)
				newPart(model, center * CFrame.new(s * (w / 2 - 0.25), 0.2, 0), props)
			end
			local isle = zone.island and Config.Islands[zone.island]
			local waiting = zone.requires and not Config.ZoneUnlocked(data, Config.ZoneById[zone.requires])
			local label = billboard(plate, 5, 220, isle and not zone.requires and 95 or 70, 80)
			if waiting then
				-- parcelle d'une île pas encore débloquée : rien à acheter ici
				label.Text = "🔒 Unlock the " .. isle.name .. " first"
			elseif isle and not zone.requires then
				label.Text = string.format("🔒 %s %s\n💰 %d · Level %d\n%s +%d%% gold", isle.emoji, isle.name, zone.cost, zone.minLevel or 1,
					Config.Elements[isle.element].emoji, math.floor(isle.bonus * 100))
			else
				label.Text = string.format("🔒 %s\n💰 %d · Level %d", zone.name, zone.cost, zone.minLevel or 1)
			end
			label.TextColor3 = Color3.fromRGB(255, 225, 120)
			if not waiting then
				addPrompt(newAttachment(plate, Vector3.new(0, 2.5, 0)), player, "expand", zone.id, isle and not zone.requires and "Unlock" or "Expand", zone.name)
			end
			model.Parent = folder
		end
	end
end

function PlotService.RenderHatchery(player, data, now)
	local plot = playerPlot[player]
	if not plot then
		return
	end
	local old = plot.Dynamic:FindFirstChild("HatcheryEggs")
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "HatcheryEggs"
	local base = plot.Hatchery.Base
	local spots = buildTower(plot, Config.HatcheryLevelFor(data))
	for i, egg in ipairs(data.eggs) do
		local spot = spots[i]
		if spot then
			local em = DragonBuilder.BuildEgg(egg.species)
			em.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
			em:PivotTo(base.CFrame * CFrame.new(spot))
			-- heure (serveur) d'éclosion : le client affiche la version fissurée une fois l'heure passée
			em:SetAttribute("ReadyAt", egg.readyAt)
			CollectionService:AddTag(em, "DH_IdleEgg") -- flottement côté client (EggIdle)
			em.Parent = folder
		end
	end
	folder.Parent = plot.Dynamic
	PlotService.UpdateStatic(player, data, now)
end

-- Parent posé sur son socle (1 = premier choisi) : tourné vers l'œuf et un peu vers l'entrée
local PARENT_SIZE = 7.6 -- longueur maximale sur le socle (studs), quel que soit le stade
local function renderParent(folder, origin, side, species, level)
	local spot = SanctuaryBuilder.Pads[side]
	local dm = DragonBuilder.Build(species, level)
	local _, size = dm:GetBoundingBox()
	dm:ScaleTo(dm:GetScale() * math.min(1, PARENT_SIZE / math.max(size.X, size.Z)))
	local box, scaled = dm:GetBoundingBox()
	local pos = spot + Vector3.new(0, dm:GetPivot().Y - (box.Y - scaled.Y / 2), 0)
	dm:PivotTo(origin * CFrame.lookAt(pos, Vector3.new(0, pos.Y, -3)))
	dm.Name = "Parent" .. side
	dm.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	CollectionService:AddTag(dm, "DH_SanctuaryDragon") -- animé par le client (SanctuaryFx)
	dm.Parent = folder
end

function PlotService.RenderSanctuary(player, data, now)
	local plot = playerPlot[player]
	if not plot then
		return
	end
	for _, name in ipairs({ "SanctuaryEgg", "SanctuaryParents" }) do
		local old = plot.Dynamic:FindFirstChild(name)
		if old then
			old:Destroy()
		end
	end
	local base = plot.Sanctuary.Base
	local origin = base.CFrame * CFrame.new(0, -base.Size.Y / 2, 0) -- repère de SanctuaryBuilder
	local br = data.breeding
	if br then
		local egg = DragonBuilder.BuildEgg(nil)
		egg.Name = "SanctuaryEgg"
		egg.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
		egg:PivotTo(origin * CFrame.new(SanctuaryBuilder.EggSpot))
		egg:SetAttribute("ReadyAt", br.readyAt) -- fissuré par EggIdle une fois prêt
		CollectionService:AddTag(egg, "DH_IdleEgg")
		egg.Parent = plot.Dynamic
		-- parents inconnus sur les tout premiers croisements : l'œuf est alors affiché seul
		if br.a and br.b then
			local folder = Instance.new("Folder")
			folder.Name = "SanctuaryParents"
			renderParent(folder, origin, 1, br.a, br.levelA or Config.BreedMinLevel)
			renderParent(folder, origin, 2, br.b, br.levelB or Config.BreedMinLevel)
			folder.Parent = plot.Dynamic
		end
	end
	local building = plot.Sanctuary:FindFirstChild("SanctuaryBuilding")
	if building then
		setAttr(building, "BreedReadyAt", br and br.readyAt)
	end
	PlotService.UpdateStatic(player, data, now)
end

function PlotService.RenderAll(player, data, now)
	for id in pairs(data.buildings) do
		PlotService.RenderBuilding(player, data, id, now)
	end
	PlotService.RenderZones(player, data)
	PlotService.RenderHatchery(player, data, now)
	PlotService.RenderSanctuary(player, data, now)
end

----------------------------------------------------------------------
-- Mise à jour des textes (chaque seconde)
----------------------------------------------------------------------

-- Chaque seconde (et après chaque action) : le serveur ne met à jour que des attributs, et seulement
-- s'ils changent (rien n'est répliqué quand rien ne change). Les fermes changent aussi d'aspect ici.
function PlotService.UpdateBuilding(player, data, id, now)
	local ref = buildingRefs[player] and buildingRefs[player][id]
	local b = data.buildings[id]
	if not ref or not b then
		return
	end
	local label = ref.label
	setAttr(label, "Title", b.kind == "farm" and Config.BuildingTitle(b) or (Config.BuildingTitle(b) .. " · Lv " .. b.level))
	if b.kind == "habitat" then
		local stats = Config.HabitatStats(b)
		setAttr(label, "Stored", b.stored or 0)
		setAttr(label, "Since", b.since) -- nil : rien d'accumulé depuis
		setAttr(label, "Rate", Config.HabitatRate(data, id))
		setAttr(label, "Cap", stats.goldCap)
		setAttr(label, "Count", #Config.HabitatDragons(data, id))
		setAttr(label, "Capacity", stats.capacity)
	elseif b.kind == "farm" then
		local slots = Config.FarmTier(b).slots
		setAttr(label, "Slots", slots)
		for slot = 1, slots do
			local job = b.jobs and b.jobs[tostring(slot)]
			local food = job and Config.FoodById[job.food]
			setAttr(label, "Food" .. slot, food and food.id)
			setAttr(label, "ReadyAt" .. slot, food and job.readyAt)
			local stage = jobStage(job, now)
			local key = (food and food.id or "") .. ":" .. stage
			if ref.shown[slot] ~= key then
				ref.shown[slot] = key
				renderBed(ref, slot, food and food.id, stage)
			end
		end
		local ready, total = Config.FarmStatus(b, now)
		local text = ready > 0 and "Harvest" or (total < slots and "Grow food" or "View")
		if ref.prompt.ActionText ~= text then
			ref.prompt.ActionText = text
		end
	end
end

function PlotService.UpdateStatic(player, data, now)
	local refs = staticRefs[player]
	if not refs then
		return
	end
	local hatch = refs.hatcheryLabel
	setAttr(hatch, "Count", #data.eggs)
	setAttr(hatch, "Capacity", Config.HatcheryCapacityFor(data))
	setAttr(hatch, "Level", Config.HatcheryLevelFor(data))
	for i = 1, Config.HatcheryMaxLevel do
		local egg = data.eggs[i]
		setAttr(hatch, "Egg" .. i .. "Name", egg and Config.Dragons[egg.species].name)
		setAttr(hatch, "Egg" .. i .. "ReadyAt", egg and egg.readyAt)
	end
	setAttr(refs.sanctuaryLabel, "BreedReadyAt", data.breeding and data.breeding.readyAt)
end

function PlotService.UpdateAll(player, data, now)
	local refs = buildingRefs[player]
	if not refs then
		return
	end
	for id in pairs(refs) do
		PlotService.UpdateBuilding(player, data, id, now)
	end
	PlotService.UpdateStatic(player, data, now)
end

return PlotService
