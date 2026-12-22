-- Dragon Haven : visite d'îles. Barre sous le niveau (« Visit », île où l'on se trouve, retour chez soi)
-- et liste des joueurs du serveur. Le voyage est décidé et fait par le serveur (VisitService) ;
-- ici, seulement l'affichage, le fondu et la caméra.
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local UI = require(script.Parent:WaitForChild("UI"))
local Sfx = require(script.Parent:WaitForChild("Sfx"))
local ProfileView = require(script.Parent:WaitForChild("ProfileView"))

local VisitView = {}

local C, D = UI.C, UI.D
local new, label, corner, outline = UI.new, UI.label, UI.corner, UI.outline
local MUTED = Color3.fromRGB(190, 195, 225)
local LEFT = Enum.TextXAlignment.Left
local HEADER = Color3.fromRGB(45, 160, 215)

local player = Players.LocalPlayer
local kit
local travelling = false
local friends = {} -- userId -> true / false (absent : pas encore demandé)
local listMarker = nil -- présent tant que la liste est affichée

----------------------------------------------------------------------
-- Voyage
----------------------------------------------------------------------

local function fade()
	local screen = new("ScreenGui", {
		Name = "DH_Travel", DisplayOrder = 35, IgnoreGuiInset = true, ResetOnSpawn = false, Parent = player:WaitForChild("PlayerGui"),
	})
	local cover = new("Frame", {
		Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(120, 200, 245), BackgroundTransparency = 1, Active = true, Parent = screen,
	})
	local text = label({
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, -20, 0, 60), Text = "☁️ Flying…",
		Font = UI.TITLE_FONT, TextSize = 38, Stroke = 3, TextTransparency = 1, Parent = cover,
	})
	local function to(alpha, duration)
		local info = TweenInfo.new(duration)
		TweenService:Create(text, info, { TextTransparency = alpha }):Play()
		local tween = TweenService:Create(cover, info, { BackgroundTransparency = alpha })
		tween:Play()
		tween.Completed:Wait()
	end
	to(0, 0.25)
	return function()
		to(1, 0.4)
		screen:Destroy()
	end
end

-- Caméra derrière le personnage, tournée vers l'île
local function faceIsland()
	local character, camera = player.Character, workspace.CurrentCamera
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or not camera or camera.CameraType ~= Enum.CameraType.Custom then
		return
	end
	local look = root.CFrame.LookVector
	camera.CameraType = Enum.CameraType.Scriptable
	camera.CFrame = CFrame.lookAt(root.Position - look * 16 + Vector3.new(0, 7, 0), root.Position + Vector3.new(0, 2, 0))
	task.wait()
	camera.CameraType = Enum.CameraType.Custom
end

-- action : "visit" (avec userId) ou "goHome". Renvoie true à l'arrivée.
local function travel(action, userId)
	if travelling then
		return false
	end
	travelling = true
	kit.stopPlacement()
	kit.closeView()
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local from = root and root.Position
	local reveal = fade()
	local res = kit.act(action, userId)
	local ok = res ~= nil and res.ok == true
	if ok then
		-- la nouvelle position met un instant à arriver du serveur
		local start = os.clock()
		while root and root.Parent and (root.Position - from).Magnitude < 8 and os.clock() - start < 1 do
			task.wait()
		end
		faceIsland()
		Sfx.Play("twinkle", 1)
	end
	reveal()
	travelling = false
	return ok
end

function VisitView.IsHome()
	return player:GetAttribute("DH_Island") == player.UserId
end

-- Ramène le joueur chez lui s'il n'y est pas ; renvoie true s'il est (ou arrive) chez lui
function VisitView.EnsureHome()
	return VisitView.IsHome() or travel("goHome")
end

----------------------------------------------------------------------
-- Liste des joueurs
----------------------------------------------------------------------

local function stat(other, name)
	local folder = other:FindFirstChild("leaderstats")
	local value = folder and folder:FindFirstChild(name)
	return value and value.Value or 0
end

local function refresh()
	if listMarker and listMarker.Parent then
		kit.rerender()
	end
end

-- Amis Roblox : demandé une fois par joueur, la liste se réordonne à la réponse
local function checkFriend(other)
	if friends[other.UserId] ~= nil then
		return
	end
	friends[other.UserId] = false
	task.spawn(function()
		local ok, isFriend = pcall(player.IsFriendsWithAsync, player, other.UserId)
		if ok and isFriend then
			friends[other.UserId] = true
			refresh()
		end
	end)
end

local function playerRow(other)
	local isMe = other == player
	local here = player:GetAttribute("DH_Island") == other.UserId
	local row = new("Frame", { Size = UDim2.new(1, 0, 0, 84), BackgroundColor3 = D.tile, LayoutOrder = kit.nextOrder(), Parent = kit.content },
		{ corner(16), outline(here and 4 or 3, here and D.gold or D.edge) })
	ProfileView.Avatar(row, other.UserId, 64, UDim2.new(0, 10, 0.5, 0), Vector2.new(0, 0.5))
	label({
		Position = UDim2.fromOffset(86, 12), Size = UDim2.new(1, -282, 0, 28), Text = other.DisplayName .. (friends[other.UserId] and " 💙" or ""),
		TextSize = 20, TextXAlignment = LEFT, TextTruncate = Enum.TextTruncate.AtEnd, Stroke = 2, Parent = row,
	})
	local level, dragons = stat(other, "Level"), stat(other, "Dragons")
	label({
		Position = UDim2.fromOffset(86, 44), Size = UDim2.new(1, -282, 0, 24), Text = string.format("⭐ Level %d  ·  🐉 %d", level, dragons),
		TextSize = 16, TextColor3 = MUTED, TextXAlignment = LEFT, TextTruncate = Enum.TextTruncate.AtEnd, Parent = row,
	})
	local button = UI.makeButton(row, {
		text = here and "Here" or (isMe and "🏠 Home" or "Visit"), color = isMe and C.green or C.blue, enabled = not here,
		size = UDim2.fromOffset(116, 50), textSize = 20,
		onClick = function()
			if isMe then
				travel("goHome")
			else
				travel("visit", other.UserId)
			end
		end,
	})
	button.AnchorPoint = Vector2.new(1, 0.5)
	button.Position = UDim2.new(1, -12, 0.5, 0)
	local profile = UI.makeButton(row, {
		text = "👤", color = C.orange, size = UDim2.fromOffset(52, 50), textSize = 24,
		onClick = function()
			ProfileView.Open(other, { text = "Islands", onClick = VisitView.Open })
		end,
	})
	profile.AnchorPoint = Vector2.new(1, 0.5)
	profile.Position = UDim2.new(1, -136, 0.5, 0)
end

local function render()
	listMarker = new("Folder", { Parent = kit.content })
	kit.hint("Walk around other players' islands and see their dragons.")
	playerRow(player)
	local others = {}
	for _, other in ipairs(Players:GetPlayers()) do
		if other ~= player then
			checkFriend(other)
			table.insert(others, other)
		end
	end
	-- amis d'abord, puis les plus avancés
	table.sort(others, function(a, b)
		local fa, fb = friends[a.UserId] == true, friends[b.UserId] == true
		if fa ~= fb then
			return fa
		end
		local la, lb = stat(a, "Level"), stat(b, "Level")
		if la ~= lb then
			return la > lb
		end
		return a.UserId < b.UserId
	end)
	kit.sectionTitle("Players here", 170)
	for _, other in ipairs(others) do
		playerRow(other)
	end
	if #others == 0 then
		kit.addText("Nobody else is here right now. Islands appear in this list as soon as players join.", MUTED, 17)
	end
end

function VisitView.Open()
	kit.openView("🧭 Visit Islands", HEADER, function()
		render()
	end)
end

----------------------------------------------------------------------
-- Barre sous le niveau
----------------------------------------------------------------------

local function buildBar(bar)
	new("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center,
		Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = bar,
	})
	local visit, visitText = UI.makeButton(bar, {
		text = "🧭 Visit", color = HEADER, size = UDim2.fromOffset(110, 42), textSize = 18, order = 1,
		onClick = function()
			if kit.getState() and not travelling then
				kit.stopPlacement()
				VisitView.Open()
			end
		end,
	})
	local place, placeText = UI.pill({ Text = "", Size = UDim2.fromOffset(156, 42), TextSize = 17, Color = D.edge, LayoutOrder = 2, Parent = bar })
	placeText.TextTruncate = Enum.TextTruncate.AtEnd
	placeText.Position, placeText.Size = UDim2.fromOffset(10, 0), UDim2.new(1, -20, 1, 0)
	-- un clic sur le nom de l'île ouvre la fiche de son propriétaire
	new("TextButton", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", ZIndex = 5, Parent = place }).Activated:Connect(function()
		local owner = Players:GetPlayerByUserId(player:GetAttribute("DH_Island") or 0)
		if owner and kit.getState() and not travelling then
			kit.stopPlacement()
			ProfileView.Open(owner)
		end
	end)
	local home = UI.makeButton(bar, {
		text = "🏠 Home", color = C.green, size = UDim2.fromOffset(110, 42), textSize = 18, order = 3,
		onClick = function()
			travel("goHome")
		end,
	})
	local function update()
		local island = player:GetAttribute("DH_Island")
		local away = island ~= nil and island ~= player.UserId -- sur l'île d'un autre, ou une île libre
		local owner = away and Players:GetPlayerByUserId(island)
		place.Visible = away
		placeText.Text = owner and "📍 " .. owner.DisplayName .. "'s Island" or "📍 Free Island"
		home.Visible = island ~= player.UserId
		-- à l'étroit chez les autres : le bouton Visit se réduit à son icône
		visitText.Text = away and "🧭" or "🧭 Visit"
		visit.Size = UDim2.fromOffset(away and 50 or 110, 42)
		refresh()
	end
	player:GetAttributeChangedSignal("DH_Island"):Connect(update)
	update()
end

function VisitView.Init(k, bar)
	kit = k
	kit.visit = function(userId)
		return travel("visit", userId)
	end
	buildBar(bar)
	Players.PlayerRemoving:Connect(function(other)
		friends[other.UserId] = nil
		task.defer(refresh)
	end)
	-- niveau et nombre de dragons arrivent après le joueur
	local function watch(other)
		task.spawn(function()
			local folder = other:WaitForChild("leaderstats", 30)
			for _, name in ipairs({ "Level", "Dragons" }) do
				local value = folder and folder:WaitForChild(name, 10)
				if value then
					value.Changed:Connect(refresh)
				end
			end
			refresh()
		end)
	end
	Players.PlayerAdded:Connect(watch)
	for _, other in ipairs(Players:GetPlayers()) do
		watch(other)
	end
end

return VisitView
