--!strict
-- Dragon Haven : animation de repos des œufs, côté client uniquement (purement visuelle).
-- Tout Model tagué "DH_IdleEgg" flotte doucement et tourne sur lui-même.
-- Vitesse de rotation : attribut EggKind -> EggEffects.Styles[kind].spin (degrés/s), sinon 20.
-- Attribut ReadyAt (heure serveur, posé par PlotService) : une fois l'heure passée, l'œuf se
-- fissure (EggEffects.AddCracks) et tremble régulièrement pour montrer qu'il est prêt à éclore.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local EggEffects = require(ReplicatedStorage:WaitForChild("DragonHaven"):WaitForChild("EggEffects"))

local TAG = "DH_IdleEgg"
local WOBBLE_EVERY, WOBBLE_TIME, WOBBLE_ANGLE = 2.2, 0.55, math.rad(7)

type Entry = { base: CFrame, phase: number, spin: number, bob: number, height: number, cracked: boolean }
local eggs: { [Model]: Entry } = {}

local function add(inst: Instance)
	if not inst:IsA("Model") then
		return
	end
	local style = EggEffects.Styles[inst:GetAttribute("EggKind") :: any]
	local _, size = inst:GetBoundingBox()
	eggs[inst] = {
		base = inst:GetPivot(),
		phase = math.random() * math.pi * 2,
		spin = math.rad(style and style.spin or 20),
		bob = size.Y * 0.08,
		height = size.Y,
		cracked = false,
	}
end

for _, inst in CollectionService:GetTagged(TAG) do
	add(inst)
end
CollectionService:GetInstanceAddedSignal(TAG):Connect(add)
CollectionService:GetInstanceRemovedSignal(TAG):Connect(function(inst)
	local m = inst :: Model
	local e = eggs[m]
	if e and m.Parent then
		m:PivotTo(e.base)
	end
	eggs[m] = nil
end)

local MAX_DISTANCE = 250 -- studs : au-delà, les œufs ne sont pas animés (même seuil que les dragons)

RunService.PreRender:Connect(function()
	local t = os.clock()
	local serverNow = workspace:GetServerTimeNow()
	local camera = workspace.CurrentCamera
	local camPos = camera and camera.CFrame.Position
	for model, e in eggs do
		if model.Parent == nil then
			eggs[model] = nil
			continue
		end
		if camPos and (e.base.Position - camPos).Magnitude > MAX_DISTANCE then
			continue
		end
		if e.bob == 0 then -- pièces pas encore reçues (streaming) : on recalcule
			local _, size = model:GetBoundingBox()
			e.bob = size.Y * 0.08
			e.height = size.Y
		end
		local readyAt = model:GetAttribute("ReadyAt")
		local ready = typeof(readyAt) == "number" and serverNow >= readyAt
		if ready and not e.cracked and e.bob > 0 then
			-- ajouté à la pose de repos pour que les fissures épousent la coque
			model:PivotTo(e.base)
			EggEffects.AddCracks(model) -- sans effet si le kit manque ou si déjà fissuré
			e.cracked = true
		end

		local y = (math.sin(t * 2.4 + e.phase) + 1) * 0.5 * e.bob
		local rock = CFrame.identity
		if ready then
			-- secousse amortie toutes les WOBBLE_EVERY secondes, en basculant autour de la base
			local u = ((t + e.phase) % WOBBLE_EVERY) / WOBBLE_TIME
			if u < 1 then
				local a = WOBBLE_ANGLE * math.sin(u * math.pi * 5) * (1 - u)
				local h = e.height / 2
				rock = CFrame.new(0, -h, 0) * CFrame.Angles(0, 0, a) * CFrame.new(0, h, 0)
			end
		end
		model:PivotTo(e.base * CFrame.new(0, y, 0) * CFrame.Angles(0, t * e.spin + e.phase, 0) * rock)
	end
end)

return {}
