-- Knox Visitor 0.5.7 : chez le joueur, son nombre de zombies tués envoyé par le serveur après un coup mortel du Rayon
-- ou de la Lame (KV.sendKills, shared/KnoxVisitor/KV_Core.lua). Le jeu du joueur ne compte que les zombies qu'il tue
-- lui-même ; ceux-là, c'est le serveur qui les tue. Sans cet envoi, l'écran du personnage (« Zombies tués ») ne les
-- voyait qu'à la reconnexion. Le compte ne baisse jamais.

KnoxVisitor = KnoxVisitor or {}
local KV = KnoxVisitor

local function onServerCommand(module, command, args)
    if module ~= KV.MODULE or command ~= KV.CMD_KILLS then return end
    KV.receiveKills(KV.localPlayer(type(args) == "table" and args.onlineID or nil), args)
end
Events.OnServerCommand.Add(onServerCommand)
