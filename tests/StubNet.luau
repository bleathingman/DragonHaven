-- Remplace Net pendant les tests : garde les messages au lieu de les envoyer.
local Net = { sent = {} }
function Net.Notify(_, message, kind)
	table.insert(Net.sent, { message = message, kind = kind })
end
return Net
