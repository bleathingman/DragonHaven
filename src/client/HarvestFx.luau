--!strict
-- Dragon Haven : aliments 3D qui s'envolent d'un point à un autre (récolte → joueur, joueur → dragon).
-- Purement visuel et local : les quantités sont déjà réglées par le serveur.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local FoodBuilder = require(ReplicatedStorage:WaitForChild("DragonHaven"):WaitForChild("FoodBuilder"))
local Sfx = require(script.Parent:WaitForChild("Sfx"))

local HarvestFx = {}

local DURATION = 0.75 -- s de vol
local MAX_ITEMS = 9

-- Fait voler n modèles de l'aliment de from vers to (fonction : la cible peut bouger)
function HarvestFx.Fly(foodId: string, n: number, from: Vector3, to: () -> Vector3?)
	for i = 1, math.clamp(n, 1, MAX_ITEMS) do
		task.delay((i - 1) * 0.06, function()
			local model = FoodBuilder.Build(foodId)
			model:ScaleTo(0.6)
			local start = from + Vector3.new(math.random() * 6 - 3, 1, math.random() * 6 - 3)
			local height = 5 + math.random() * 3
			local spin = math.random() * 6
			local t0 = os.clock()
			model:PivotTo(CFrame.new(start))
			model.Parent = workspace
			local conn: RBXScriptConnection
			conn = RunService.PreRender:Connect(function()
				local k = (os.clock() - t0) / DURATION
				local target = to()
				if k >= 1 or not target then
					conn:Disconnect()
					model:Destroy()
					return
				end
				local p = start:Lerp(target, k * k) + Vector3.yAxis * math.sin(k * math.pi) * height
				model:PivotTo(CFrame.new(p) * CFrame.Angles(0, spin + k * 7, k * 3))
			end)
		end)
	end
	Sfx.Play("twinkle", 1.25)
end

return HarvestFx
