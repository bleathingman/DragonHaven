-- Dragon Haven : montre les bâtiments actuels dans Studio sans lancer Play.
--
-- À lancer en mode Edit (barre de commande ou execute_luau), et à relancer quand un bâtiment change dans le code.
-- Ensuite, enregistrer la place pour garder l'aperçu.
--
-- 1. Boutique, sanctuaire et couveuse des 6 îles : posés là où le jeu les pose (PlotService). Au lancement, le
--    jeu efface et reconstruit ces bâtiments, donc pas de doublon. L'ancien décor est gardé une fois pour toutes
--    dans ServerStorage.DH_Backup.Decor_PreEditPreview.
-- 2. Workspace.DH_EditPreview : monument des classements, et exemples d'habitats et de fermes sur l'île 1.
--    Ce ne sont pas les bâtiments d'un joueur. PlotService supprime ce dossier au lancement.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

assert(RunService:IsEdit(), "À lancer en mode Edit, pas pendant Play")

local HABITATS = { -- élément, niveau, dragons (espèce, niveau)
	{ "Fire", 3, { { "Emberwing", 10 }, { "Emberwing", 1 } } },
	{ "Water", 2, { { "Aquafin", 5 } } },
	{ "Nature", 1, { { "Thornback", 1 } } },
}
local FARMS = { 1, 2, 3 } -- paliers

local root = workspace:WaitForChild("DragonHaven")
local report = {}

-- Copie des modules : require garde en mémoire la première version lue d'un module
local lib = Instance.new("Folder")
lib.Name = "DH_TmpPreviewLib"
for _, m in ipairs(ReplicatedStorage.DragonHaven:GetChildren()) do
	m:Clone().Parent = lib
end
lib.Parent = ReplicatedStorage

local function run()
	local BuildingBuilder = require(lib.BuildingBuilder)
	local DragonBuilder = require(lib.DragonBuilder)
	local Config = require(lib.Config)
	local Grid = require(lib.Grid)

	-- Tout est construit avant de toucher à la place : une erreur ici ne laisse rien à moitié fait
	local fixed = {
		{ holder = "Shop", keep = "Counter", model = BuildingBuilder.BuildShop(), ground = true },
		{ holder = "Sanctuary", keep = "Base", model = BuildingBuilder.BuildSanctuary(), ground = true },
		{ holder = "Hatchery", keep = "Base", model = (BuildingBuilder.BuildHatchery(1)) },
	}
	fixed[3].model:SetAttribute("Level", 1)

	local preview = Instance.new("Folder")
	preview.Name = "DH_EditPreview"

	-- même place que LeaderboardMonument.Place
	local angle = math.rad(330)
	local monument = BuildingBuilder.BuildLeaderboard()
	monument:PivotTo(CFrame.lookAt(Vector3.new(math.cos(angle) * 40, 4, math.sin(angle) * 40), Vector3.new(0, 4, 0)))
	monument.Parent = preview

	local first
	for _, plot in ipairs(root.Plots:GetChildren()) do
		if plot:GetAttribute("PlotIndex") == 1 then
			first = plot
		end
	end
	local origin = Grid.PlotOrigin(first)
	local data = { buildings = {}, zones = {} }
	local center = Config.Zones[1]
	local count = 0
	-- premier emplacement libre du terrain de départ, à partir de la rangée startZ et de `step` en `step` cases
	local function place(kind, element, level, startZ, step)
		for z = startZ, center.z1 - 1 do
			for x = center.x0 + 1, center.x1 - 1, step do
				if Grid.CanPlace(data, kind, x, z, 0) then
					count += 1
					data.buildings[tostring(count)] = { kind = kind, x = x, z = z, rot = 0 }
					local cf = origin * Grid.LocalCFrame(kind, x, z, 0)
					local model, refs = BuildingBuilder.Build(kind, element, level)
					model.Name = "Exemple_" .. kind .. "_" .. (element or level)
					model:PivotTo(cf)
					model.Parent = preview
					return model, refs, cf
				end
			end
		end
		table.insert(report, "pas de place pour " .. kind .. " " .. tostring(element or level))
		return nil
	end
	for _, h in ipairs(HABITATS) do
		local model, _, cf = place("habitat", h[1], h[2], center.z0, 7)
		if model then
			for i, d in ipairs(h[3]) do
				local dragon = DragonBuilder.Build(d[1], d[2])
				dragon:PivotTo(cf * CFrame.new(BuildingBuilder.DragonSpot(i, d[1], d[2])))
				dragon.Parent = model
			end
		end
	end
	for _, f in ipairs(FARMS) do
		place("farm", nil, f, center.z0 + 7, 7)
	end

	local backup = ServerStorage:WaitForChild("DH_Backup")
	local old = backup:FindFirstChild("Decor_PreEditPreview")
	if not old then
		old = Instance.new("Folder")
		old.Name = "Decor_PreEditPreview"
		for _, plot in ipairs(root.Plots:GetChildren()) do
			local copy = Instance.new("Folder")
			copy.Name = plot.Name
			for _, f in ipairs(fixed) do
				plot[f.holder]:Clone().Parent = copy
			end
			copy.Parent = old
		end
		old.Parent = backup
		table.insert(report, "ancien décor gardé dans DH_Backup.Decor_PreEditPreview")
	end

	for _, plot in ipairs(root.Plots:GetChildren()) do
		for _, f in ipairs(fixed) do
			local holder = plot[f.holder]
			local keep = holder[f.keep]
			for _, child in ipairs(holder:GetChildren()) do
				if child ~= keep then
					child:Destroy()
				end
			end
			keep.Transparency = 1
			local building = f.model:Clone()
			building:PivotTo(f.ground and keep.CFrame * CFrame.new(0, -keep.Size.Y / 2, 0) or keep.CFrame)
			building.Parent = holder
		end
		task.wait()
	end
	for _, f in ipairs(fixed) do
		f.model:Destroy()
	end

	local previous = workspace:FindFirstChild("DH_EditPreview")
	if previous then
		previous:Destroy()
	end
	preview.Parent = workspace
	table.insert(report, #root.Plots:GetChildren() .. " îles à jour, monument posé, " .. count .. " exemples sur " .. first.Name)
end

local ok, err = xpcall(run, debug.traceback)
lib:Destroy()
if not ok then
	table.insert(report, "ERREUR : " .. tostring(err))
end
return table.concat(report, "\n")
