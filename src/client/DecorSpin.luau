--!strict
-- Dragon Haven : pièces de décor qui tournent (ailes du moulin, moulinets, cubes arcanes), côté client
-- uniquement (purement visuel). BuildingBuilder range ces pièces dans un sous-modèle tagué "DH_Spin",
-- dont la PrimaryPart (invisible) est l'axe. Attributs : SpinAxis (Vector3, repère du pivot),
-- SpinSpeed (radians par seconde).
-- La position de repos est gardée par rapport au bâtiment parent : le groupe suit donc le fantôme
-- du mode placement quand il se déplace.
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local TAG = "DH_Spin"
local MAX_DISTANCE = 250 -- studs : au-delà, rien ne tourne (même seuil que les dragons et les œufs)

type Entry = { rel: CFrame?, axis: Vector3, speed: number, phase: number }
local groups: { [Model]: Entry } = {}

local function add(inst: Instance)
	if not inst:IsA("Model") then
		return
	end
	local axis = inst:GetAttribute("SpinAxis")
	local speed = inst:GetAttribute("SpinSpeed")
	groups[inst] = {
		rel = nil, -- calculé à la première image où le groupe et son bâtiment sont complets (streaming)
		axis = if typeof(axis) == "Vector3" and axis.Magnitude > 0 then axis.Unit else Vector3.yAxis,
		speed = if type(speed) == "number" then speed else 1,
		phase = math.random() * math.pi * 2,
	}
end

for _, inst in CollectionService:GetTagged(TAG) do
	add(inst)
end
CollectionService:GetInstanceAddedSignal(TAG):Connect(add)
CollectionService:GetInstanceRemovedSignal(TAG):Connect(function(inst)
	groups[inst :: Model] = nil
end)

RunService.PreRender:Connect(function()
	local t = os.clock()
	local camera = workspace.CurrentCamera
	local camPos = camera and camera.CFrame.Position
	for group, e in groups do
		local building = group.Parent
		if building == nil then
			groups[group] = nil
			continue
		end
		if not group.PrimaryPart or not building:IsA("Model") or not building.PrimaryPart then
			continue -- pièces pas encore reçues
		end
		local holder = building :: Model
		if not e.rel then
			e.rel = holder:GetPivot():ToObjectSpace(group:GetPivot())
		end
		local home = holder:GetPivot() * (e.rel :: CFrame)
		if camPos and (home.Position - camPos).Magnitude > MAX_DISTANCE then
			continue
		end
		group:PivotTo(home * CFrame.fromAxisAngle(e.axis, t * e.speed + e.phase))
	end
end)

return {}
