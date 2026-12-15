-- Dragon Haven : création des remotes et envoi des messages au client.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("DragonHaven")

local Remotes = Shared:FindFirstChild("Remotes")
if not Remotes then
	Remotes = Instance.new("Folder")
	Remotes.Name = "Remotes"
	Remotes.Parent = Shared
end

local function getRemote(class, name)
	local r = Remotes:FindFirstChild(name)
	if not r then
		r = Instance.new(class)
		r.Name = name
		r.Parent = Remotes
	end
	return r
end

local Net = {
	Action = getRemote("RemoteFunction", "Action"), -- requêtes du client (validées par le serveur)
	State = getRemote("RemoteEvent", "State"), -- données du joueur, envoyées à lui seul
	NotifyRemote = getRemote("RemoteEvent", "Notify"), -- notifications (toasts)
}

function Net.Notify(player, message, kind)
	Net.NotifyRemote:FireClient(player, message, kind)
end

return Net
