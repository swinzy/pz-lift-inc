require "LiftInc/LiftInc"
require "LiftInc/LiftIncDial"
require "TimedActions/LiftIncRideAction"
require "TimedActions/ISTimedActionQueue"

local SECOND_DING_SECONDS = 0.6 -- after the first
-- Just after the move the game does not know yet what the rider sees, and
-- muffles sounds as if they came from behind a wall.
local CLOSE_DELAY_SECONDS = 0.3
local ARRIVAL_TIMEOUT_MS = 2000

local delayedSounds = {}

--- `rider` is the character if they play on this computer. The sounds before
--- they get out go along with them, or they would stay behind on the old floor.
local function play(square, sound, rider)
    if rider then
        rider:playSoundLocal(sound)
    elseif square then
        square:playSoundLocal(sound)
    end
end

local function playLater(id, square, sound, seconds, rider)
    table.insert(delayedSounds,
        { id = id, square = square, sound = sound, time = getTimestampMs() + seconds * 1000, rider = rider })
end

--- The sounds of a ride until the elevator is there: the door opens, then the
--- bell rings once on the way up and twice on the way down. A square that is
--- not loaded here can be nil.
function LiftInc.playRide(id, from, to, fromZ, toZ, rider)
    LiftInc.cancelRide(id)
    local arrival = LiftInc.getSecondsToArrival(math.abs(toZ - fromZ))
    play(from, "LightSwitch", rider)
    playLater(id, from, "MetalDoorOpen", SandboxVars.LiftInc.WaitSeconds, rider)
    playLater(id, to, "LiftIncDing", arrival, rider)
    if toZ < fromZ then playLater(id, to, "LiftIncDing", arrival + SECOND_DING_SECONDS, rider) end
end

function LiftInc.cancelRide(id)
    for i = #delayedSounds, 1, -1 do
        if delayedSounds[i].id == id then table.remove(delayedSounds, i) end
    end
end

--- The rider is out and the door closes behind them.
function LiftInc.playArrival(id, square)
    playLater(id, square, "MetalDoorClose", CLOSE_DELAY_SECONDS)
end

local function onTick()
    if #delayedSounds == 0 then return end
    local now = getTimestampMs()
    for i = #delayedSounds, 1, -1 do
        local delayed = delayedSounds[i]
        if now >= delayed.time then
            table.remove(delayedSounds, i)
            play(delayed.square, delayed.sound, delayed.rider)
        end
    end
end

local rides = {} -- the last one of each player on this computer, by player number

local function getLocalRider(id)
    local player = getPlayerByOnlineID(id)
    return player and player:isLocalPlayer() and player or nil
end

local function onServerCommand(module, command, args)
    if module ~= LiftInc.MODULE then return end
    if command == "Cancel" then return LiftInc.cancelRide(args.id) end
    local square = getCell():getGridSquare(args.x, args.y, args.z)
    if command == "Depart" then
        LiftInc.playRide(args.id, square, getCell():getGridSquare(args.toX, args.toY, args.toZ),
            args.z, args.toZ, getLocalRider(args.id))
    elseif command == "Ride" then
        local player = getLocalRider(args.id)
        if not player then return end
        LiftInc.move(player, args.x, args.y, args.z)
        local ride = rides[player:getPlayerNum()]
        if ride then ride.hasEnded = true end
        sendClientCommand(player, LiftInc.MODULE, "Arrived", {})
    elseif command == "Arrive" then
        -- The game does not correct a standing player who is one floor off, so
        -- the others would see the rider on the old floor.
        local player = getPlayerByOnlineID(args.id)
        if player and not player:isLocalPlayer() then LiftInc.move(player, args.x, args.y, args.z) end
        LiftInc.playArrival(args.id, square)
    end
end

Events.OnTick.Add(onTick)
Events.OnServerCommand.Add(onServerCommand)

local host = {}

function host.find(player)
    local door, dx, dy = LiftInc.findDoor(player)
    if not door then return nil end
    door.player = player
    return door, dx, dy
end

function host.getProblem(player)
    local problem = LiftInc.getProblem(player)
    return problem and getText(problem)
end

--- The dial counts the stops from 1 at the bottom and shows their labels.
function host.getFloors(door)
    local problem = host.getProblem(door.player)
    if problem then return nil, problem end
    door.stops = LiftInc.getStops(door.x, door.y, door.north, door.isOwnSide)
    local here = host.getCurrentFloor(door.player, door)
    if not here or #door.stops < 2 then return nil, getText("IGUI_LiftInc_NoOtherFloor") end
    return #door.stops, here
end

function host.getCurrentFloor(player, door)
    local z = math.floor(player:getZ())
    for floor, stop in ipairs(door.stops) do
        if stop:getZ() == z then return floor end
    end
    return nil
end

function host.getLabel(door, floor)
    return LiftInc.getFloorLabel(door.stops[floor]:getZ())
end

function host.ride(player, door, floor)
    local z = door.stops[floor]:getZ()
    if not LiftInc.getDestination(player, door.x, door.y, door.north, door.isOwnSide, z) then return false end
    local ride = LiftIncRideAction:new(player, door.x, door.y, door.north, door.isOwnSide, z)
    rides[player:getPlayerNum()] = ride
    ISTimedActionQueue.add(ride)
    return true
end

function host.isRiding(player)
    local ride = rides[player:getPlayerNum()]
    if not ride or ride.hasEnded then return false end
    if not ride.performedAt then return ISTimedActionQueue.hasAction(ride) end
    -- The server's order to move can come a little after the action ended.
    return getTimestampMs() - ride.performedAt < ARRIVAL_TIMEOUT_MS
end

LiftIncDial.setHost(host)
