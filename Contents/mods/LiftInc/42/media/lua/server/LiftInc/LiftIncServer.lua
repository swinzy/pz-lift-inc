if not isServer() then return end

require "LiftInc/LiftInc"

-- Riders whose client has not said yet that it moved them.
local pending = {}

--- Send the rider first. The others are told after the rider's client has
--- moved, so that a late packet with the old position cannot undo it.
function LiftInc.sendRider(player, stop)
    local args = { id = player:getOnlineID(), x = stop:getX(), y = stop:getY(), z = stop:getZ() }
    pending[args.id] = args
    sendServerCommand(player, LiftInc.MODULE, "Ride", args)
end

local function onClientCommand(module, command, player)
    if module ~= LiftInc.MODULE or command ~= "Arrived" then return end
    local args = pending[player:getOnlineID()]
    if not args then return end
    pending[args.id] = nil
    sendServerCommand(LiftInc.MODULE, "Arrive", args)
end

local function onServerStarted()
    local option = getServerOptions():getOptionByName("AntiCheatNoClip")
    if option and option:getValue() ~= 4 then
        print("[LiftInc] WARNING: AntiCheatNoClip is on. It can refuse elevator rides; set it to 4 (disabled).")
    end
end

Events.OnClientCommand.Add(onClientCommand)
Events.OnServerStarted.Add(onServerStarted)
