--!strict
-- Dragon Haven : textes des panneaux d'île (habitats, fermes, couveuse, sanctuaire), côté client.
-- Le serveur (PlotService) ne pose que des attributs sur les TextLabel tagués "DH_LiveLabel" : heures
-- serveur et quantités, qui changent rarement. Ici, chaque client compose le texte et fait tourner les
-- comptes à rebours, seulement pour les panneaux proches de la caméra.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("DragonHaven"):WaitForChild("Config"))
local Layout = require(script.Parent:WaitForChild("Layout"))

local TAG = "DH_LiveLabel"
local REFRESH = 0.5 -- s
local MAX_DISTANCE = 120 -- studs : au-delà, tous les panneaux sont masqués (leur MaxDistance est plus courte) et pas recalculés

local function attr(label: Instance, name: string): any
	return label:GetAttribute(name)
end

local function habitatText(label: Instance, now: number): string
	local stored = attr(label, "Stored") or 0
	local since = attr(label, "Since")
	local rate = attr(label, "Rate") or 0
	local cap = attr(label, "Cap") or 0
	-- même calcul que Config.HabitatGold
	local elapsed = if since then math.max(0, now - since) else 0
	local gold = math.floor(math.min(cap, stored + rate * elapsed))
	return string.format("%s\n💰 %d/%d · 🐉 %d/%d", attr(label, "Title") or "", gold, cap,
		attr(label, "Count") or 0, attr(label, "Capacity") or 0)
end

local function farmText(label: Instance, now: number): string
	local status = {} -- une seule ligne pour tous les emplacements : l'étiquette reste compacte
	for slot = 1, attr(label, "Slots") or 0 do
		local food = Config.FoodById[attr(label, "Food" .. slot) or ""]
		local readyAt = attr(label, "ReadyAt" .. slot)
		if food and readyAt then
			local left = readyAt - now
			table.insert(status, food.icon .. " " .. (if left > 0 then Config.FormatTime(left) else "Ready!"))
		end
	end
	local title = attr(label, "Title") or ""
	return title .. "\n" .. (if #status > 0 then table.concat(status, "  ") else "Ready to plant")
end

local function hatcheryText(label: Instance, now: number): string
	local count = attr(label, "Count") or 0
	local lines = { string.format("🥚 Hatchery Lv %d (%d/%d)", attr(label, "Level") or 1, count, attr(label, "Capacity") or 0) }
	for i = 1, count do
		local name, readyAt = attr(label, "Egg" .. i .. "Name"), attr(label, "Egg" .. i .. "ReadyAt")
		if name and readyAt then
			local left = readyAt - now
			table.insert(lines, name .. " : " .. (if left > 0 then Config.FormatTime(left) else "ready!"))
		end
	end
	if count == 0 then
		table.insert(lines, "Buy eggs at the shop")
	end
	return table.concat(lines, "\n")
end

local function sanctuaryText(label: Instance, now: number): string
	local readyAt = attr(label, "BreedReadyAt")
	local status
	if not readyAt then
		status = "Pick 2 dragons, level " .. tostring(attr(label, "MinLevel") or Config.BreedMinLevel) .. "+"
	elseif readyAt <= now then
		status = "Egg ready!"
	else
		status = "⏱ " .. Config.FormatTime(readyAt - now)
	end
	return "💞 Breeding Sanctuary\n" .. status
end

local BUILDERS: { [string]: (Instance, number) -> string } = {
	habitat = habitatText,
	farm = farmText,
	hatchery = hatcheryText,
	sanctuary = sanctuaryText,
}

local function refresh(label: TextLabel, now: number)
	local build = BUILDERS[attr(label, "LiveKind") or ""]
	if build then
		local text = build(label, now)
		if label.Text ~= text then
			label.Text = text
		end
	end
end

local labels: { [TextLabel]: boolean } = {}

local function add(inst: Instance)
	if inst:IsA("TextLabel") and not labels[inst] then
		labels[inst] = true
		refresh(inst, workspace:GetServerTimeNow())
		-- nouvel état (action du joueur) : affiché tout de suite, sans attendre le prochain tour
		inst.AttributeChanged:Connect(function()
			refresh(inst, workspace:GetServerTimeNow())
		end)
	end
end

for _, inst in CollectionService:GetTagged(TAG) do
	add(inst)
end
CollectionService:GetInstanceAddedSignal(TAG):Connect(add)
CollectionService:GetInstanceRemovedSignal(TAG):Connect(function(inst)
	labels[inst :: TextLabel] = nil
end)

-- Toutes les étiquettes du monde (BillboardGui "DH_Label" posés par le serveur) : sur un petit écran,
-- plus petites et visibles de moins loin. Réglage local : les valeurs du serveur sont gardées en attributs.
local billboards: { [BillboardGui]: boolean } = {}
local labelScale, labelRange = 1, 1

local function fitBillboard(gui: BillboardGui)
	local size = gui:GetAttribute("BaseSize")
	local distance = gui:GetAttribute("BaseDistance")
	if not size then
		size, distance = gui.Size, gui.MaxDistance
		gui:SetAttribute("BaseSize", size)
		gui:SetAttribute("BaseDistance", distance)
	end
	gui.Size = UDim2.fromOffset(math.floor(size.X.Offset * labelScale), math.floor(size.Y.Offset * labelScale))
	-- jamais sous 40 studs : les noms des dragons restent visibles avec la caméra par défaut
	gui.MaxDistance = math.max(distance * labelRange, math.min(distance, 40))
end

local function watchBillboard(inst: Instance)
	if inst:IsA("BillboardGui") and inst.Name == "DH_Label" and not billboards[inst] then
		billboards[inst] = true
		fitBillboard(inst)
	end
end

local function fitLabels()
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local screen = camera.ViewportSize
	local layout = Layout.compute(screen.X, screen.Y, UserInputService.PreferredInput.Name)
	if layout.labelScale == labelScale and layout.labelRange == labelRange then
		return
	end
	labelScale, labelRange = layout.labelScale, layout.labelRange
	for gui in billboards do
		if gui.Parent then
			fitBillboard(gui)
		else
			billboards[gui] = nil
		end
	end
end

task.spawn(function()
	local map = workspace:WaitForChild("DragonHaven")
	map.DescendantAdded:Connect(watchBillboard)
	for _, inst in map:GetDescendants() do
		watchBillboard(inst)
	end
end)

task.spawn(function()
	while true do
		task.wait(REFRESH)
		fitLabels() -- écran tourné ou autre appareil
		local camera = workspace.CurrentCamera
		local camPos = camera and camera.CFrame.Position
		local now = workspace:GetServerTimeNow()
		for gui in billboards do
			if not gui:IsDescendantOf(workspace) then
				billboards[gui] = nil -- étiquette détruite : on ne la retient pas
			end
		end
		for label in labels do
			if not label.Parent then
				labels[label] = nil
				continue
			end
			local gui = label.Parent
			local adornee = gui and gui.Parent
			local near = true
			if camPos and adornee and adornee:IsA("BasePart") then
				near = (adornee.Position - camPos).Magnitude < MAX_DISTANCE
			end
			if near then
				refresh(label, now)
			end
		end
	end
end)

return {}
