-- Dragon Haven : allège le décor enregistré dans la place (Workspace.DragonHaven).
--
-- À lancer en mode Edit (barre de commande ou execute_luau). Relançable sans effet de bord : il ne fait que retirer
-- des ombres. Avant le premier lancement, une copie du décor est gardée dans ServerStorage.DH_Backup.World_avant_T06.
--
-- Règle : pas d'ombre pour les petites pièces (plus grand côté sous 2 studs) ni pour les pièces plates (moins de
-- 0,3 stud de haut). La même règle vaut pour les bâtiments construits par code (BuildingBuilder, trimShadows) ;
-- les dragons sont traités par DragonBuilder.
-- Essayé puis écarté, faute de gain mesuré : CanTouch, CanQuery, lumières (voir docs/PERFORMANCE_REPORT.md).
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

assert(RunService:IsEdit(), "À lancer en mode Edit, pas pendant Play")

local world = workspace:WaitForChild("DragonHaven")

local backups = ServerStorage:FindFirstChild("DH_Backup")
if not backups then
	backups = Instance.new("Folder")
	backups.Name = "DH_Backup"
	backups.Parent = ServerStorage
end
if not backups:FindFirstChild("World_avant_T06") then
	local folder = Instance.new("Folder")
	folder.Name = "World_avant_T06"
	world:Clone().Parent = folder
	folder.Parent = backups
end

local changed = 0
for index, p in world:GetDescendants() do
	if p:IsA("BasePart") and p.CastShadow then
		local s, cf = p.Size, p.CFrame
		local height = math.abs(cf.RightVector.Y) * s.X + math.abs(cf.UpVector.Y) * s.Y + math.abs(cf.LookVector.Y) * s.Z
		if math.max(s.X, s.Y, s.Z) < 2 or height < 0.3 then
			p.CastShadow = false
			changed += 1
		end
	end
	if index % 1000 == 0 then
		task.wait()
	end
end

return `ombres retirées : {changed}`
