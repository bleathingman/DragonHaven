-- Dragon Haven : menus à la manette. Sélection de départ à l'ouverture, contour bien visible, sélection
-- gardée quand la vue est reconstruite, B = retour puis fermeture, personnage immobile sous un menu.
local Players = game:GetService("Players")
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local UI = require(script.Parent:WaitForChild("UI"))
local MenuKit = require(script.Parent:WaitForChild("MenuKit"))

local new, corner = UI.new, UI.corner

local MenuNav = {}

local panel, content, close

local function gamepad()
	return UserInputService.PreferredInput == Enum.PreferredInput.Gamepad
end

----------------------------------------------------------------------
-- Commandes (Input Action System) : un contexte prioritaire qui absorbe la manette sous un menu
----------------------------------------------------------------------

local context

local function buildInputs()
	local folder = ReplicatedStorage:FindFirstChild("DH_Inputs") or new("Folder", { Name = "DH_Inputs", Parent = ReplicatedStorage })
	context = new("InputContext", { Name = "MenuKeys", Priority = 1500, Sink = true, Enabled = false, Parent = folder })
	local function action(name, actionType, keyCode)
		local a = new("InputAction", { Name = name, Type = actionType, Parent = context })
		new("InputBinding", { Name = keyCode.Name, KeyCode = keyCode, Parent = a })
		return a
	end
	action("Back", Enum.InputActionType.Bool, Enum.KeyCode.ButtonB).Pressed:Connect(function()
		if not MenuKit.back() and panel.Visible then
			close()
		end
	end)
	-- rien à faire : ces actions retiennent le stick et le saut pour que le personnage ne bouge pas
	action("HoldMove", Enum.InputActionType.Direction2D, Enum.KeyCode.Thumbstick1)
	action("HoldJump", Enum.InputActionType.Bool, Enum.KeyCode.ButtonA)
end

----------------------------------------------------------------------
-- Sélection
----------------------------------------------------------------------

local function visible(g)
	while g and g ~= panel.Parent do
		if g:IsA("GuiObject") and not g.Visible then
			return false
		end
		g = g.Parent
	end
	return true
end

-- Boutons d'un cadre, dans l'ordre de lecture (haut en bas, puis gauche à droite)
local function buttonsIn(root)
	local list = {}
	for _, d in ipairs(root:GetDescendants()) do
		if d:IsA("GuiButton") and d.Selectable and d.AbsoluteSize.X > 0 and visible(d) then
			table.insert(list, d)
		end
	end
	table.sort(list, function(a, b)
		local pa, pb = a.AbsolutePosition, b.AbsolutePosition
		if math.abs(pa.Y - pb.Y) > 6 then
			return pa.Y < pb.Y
		end
		return pa.X < pb.X
	end)
	return list
end

local function textOf(button)
	for _, d in ipairs(button:GetDescendants()) do
		if d:IsA("TextLabel") and d.Text ~= "" then
			return d.Text
		end
	end
	return ""
end

local function root()
	return MenuKit.modal() or panel
end

-- Premier bouton : d'abord dans le contenu, puis n'importe où dans la fenêtre
local function first()
	local inContent = buttonsIn(MenuKit.modal() or content)
	for _, list in ipairs({ inContent, buttonsIn(root()) }) do
		for _, button in ipairs(list) do
			if not button:GetAttribute("Disabled") then -- jamais un bouton grisé comme point de départ
				return button
			end
		end
	end
	return inContent[1]
end

-- Ce qui est sélectionné, décrit pour le retrouver après reconstruction
function MenuNav.remember()
	local current = GuiService.SelectedObject
	if not current or not current:IsDescendantOf(panel) then
		return nil
	end
	local list = buttonsIn(panel)
	local index = table.find(list, current)
	if not index then
		return nil
	end
	local text, nth = textOf(current), 0
	for i = 1, index do
		if textOf(list[i]) == text then
			nth += 1
		end
	end
	return { text = text, nth = nth, index = index }
end

local function find(key)
	local list = buttonsIn(panel)
	local nth = 0
	for _, button in ipairs(list) do
		if textOf(button) == key.text then
			nth += 1
			if nth == key.nth then
				return button
			end
		end
	end
	return list[math.min(key.index, #list)] -- texte changé (compte à rebours) : même place
end

-- Après un affichage : reprend la sélection gardée, ou en pose une (positions connues à l'image suivante)
function MenuNav.select(key)
	if not gamepad() then
		return
	end
	task.defer(function()
		if panel.Visible then
			GuiService.SelectedObject = (key and find(key)) or first()
		end
	end)
end

local function refresh()
	local open = panel.Visible or MenuKit.modal() ~= nil
	context.Enabled = open and gamepad()
	if not open then
		local current = GuiService.SelectedObject
		if current and current:IsDescendantOf(UI.gui) then
			GuiService.SelectedObject = nil
		end
	elseif not gamepad() then
		GuiService.SelectedObject = nil
	elseif not GuiService.SelectedObject then
		MenuNav.select()
	end
end

function MenuNav.Init(panelFrame, contentFrame, closeView)
	panel, content, close = panelFrame, contentFrame, closeView
	-- contour de sélection doré et épais, par-dessus n'importe quel bouton
	local frame = new("Frame", {
		Position = UDim2.fromOffset(-5, -5),
		Size = UDim2.new(1, 10, 1, 10),
		BackgroundTransparency = 1,
	}, { corner(16), new("UIStroke", { Color = UI.D.gold, Thickness = 5 }) })
	Players.LocalPlayer:WaitForChild("PlayerGui").SelectionImageObject = frame
	content.Selectable = false
	panel.SelectionGroup = true
	panel.SelectionBehaviorUp = Enum.SelectionBehavior.Stop
	panel.SelectionBehaviorDown = Enum.SelectionBehavior.Stop
	panel.SelectionBehaviorLeft = Enum.SelectionBehavior.Stop
	panel.SelectionBehaviorRight = Enum.SelectionBehavior.Stop
	buildInputs()
	panel:GetPropertyChangedSignal("Visible"):Connect(refresh)
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(refresh)
	-- la confirmation de gemmes s'ouvre par-dessus : la sélection passe sur elle, puis revient
	local before
	UI.gui.ChildAdded:Connect(function(child)
		task.defer(function()
			if child == MenuKit.modal() then
				before = MenuNav.remember()
				context.Enabled = gamepad()
				if gamepad() then
					GuiService.SelectedObject = buttonsIn(child)[1] -- « Cancel », à gauche : jamais la dépense par défaut
				end
			end
		end)
	end)
	UI.gui.ChildRemoved:Connect(function(child)
		if child:IsA("TextButton") then
			task.defer(function()
				refresh()
				MenuNav.select(before)
				before = nil
			end)
		end
	end)
end

return MenuNav
