--[[
    Finds elevators on the map and moves players between their floors.

    The doors are plain wall tiles, not door objects. An elevator here is one
    door square: x, y and the edge (north or west), the same on every floor.
    One side of that edge is the lobby and the other the shaft, on the same
    side on all floors. A rider stands in the lobby, so that tells the side.

    On some floors of a few buildings the doors are elsewhere: one square
    further along the wall, or on the opposite side of the shaft.
]]

LiftInc = LiftInc or {}

LiftInc.MODULE = "LiftInc"
local MIN_Z, MAX_Z = -32, 31
local SHAFT_DEPTHS = { 3, 4 } -- from the doors on one side to those on the opposite side

local DOOR_SPRITES = {
    fixtures_escalators_01_48 = "west",
    fixtures_escalators_01_49 = "west",
    fixtures_escalators_01_50 = "north",
    fixtures_escalators_01_51 = "north",
}

local function getSquare(x, y, z)
    return getCell():getGridSquare(x, y, z)
end

local function hasDoor(square, north)
    if not square then return false end
    local edge = north and "north" or "west"
    local objects = square:getObjects()
    for i = 0, objects:size() - 1 do
        local sprite = objects:get(i):getSprite()
        if sprite and DOOR_SPRITES[sprite:getName() or ""] == edge then return true end
    end
    return false
end

--- The square on one side of the door edge: the door's own square, or the
--- one across the edge.
local function getSide(x, y, z, north, isOwnSide)
    if isOwnSide then return getSquare(x, y, z) end
    if north then return getSquare(x, y - 1, z) end
    return getSquare(x - 1, y, z)
end

local function isShaftRoom(square)
    local room = square and square:getRoom()
    local name = room and room:getName()
    return name ~= nil and string.find(string.lower(name), "elev", 1, true) ~= nil
end

--- Which side is the lobby? `isOwnSide` is where the rider stands. Rooms named
--- "elevator" overrule it, so that someone who got into a shaft gets out.
local function findLobbySide(x, y, north, isOwnSide)
    local own, across = 0, 0
    for z = MIN_Z, MAX_Z do
        if hasDoor(getSquare(x, y, z), north) then
            if isShaftRoom(getSide(x, y, z, north, true)) then own = own + 1 end
            if isShaftRoom(getSide(x, y, z, north, false)) then across = across + 1 end
        end
    end
    if own > across then return false end
    if across > own then return true end
    return isOwnSide
end

local function canStandOn(square)
    return square ~= nil and square:TreatAsSolidFloor() and not square:isSolid() and not square:isSolidTrans()
end

--- Where the elevator's doors can be on a floor, the usual place first.
local function getDoorPlaces(x, y, north, side)
    local places = { { x = x, y = y, side = side } }
    for step = -1, 1, 2 do
        table.insert(places, { x = north and x + step or x, y = north and y or y + step, side = side })
    end
    for _, depth in ipairs(SHAFT_DEPTHS) do
        local step = side and -depth or depth
        table.insert(places, { x = north and x or x + step, y = north and y + step or y, side = not side })
    end
    return places
end

--- The squares where the elevator lets people out, from the lowest floor up.
function LiftInc.getStops(x, y, north, isOwnSide)
    local places = getDoorPlaces(x, y, north, findLobbySide(x, y, north, isOwnSide))
    local stops = {}
    for z = MIN_Z, MAX_Z do
        for _, place in ipairs(places) do
            if hasDoor(getSquare(place.x, place.y, z), north) then
                local lobby = getSide(place.x, place.y, z, north, place.side)
                if canStandOn(lobby) then table.insert(stops, lobby) end
                break
            end
        end
    end
    return stops
end

--- The elevator door beside the player, the one they face most first.
--- Returns { x, y, north, isOwnSide } and the direction to it, or nil.
function LiftInc.findDoor(player)
    local square = player:getCurrentSquare()
    if not square then return nil end
    local x, y, z = square:getX(), square:getY(), square:getZ()
    local candidates = {
        { x = x, y = y, north = false, isOwnSide = true, dx = -1, dy = 0 },
        { x = x, y = y, north = true, isOwnSide = true, dx = 0, dy = -1 },
        { x = x + 1, y = y, north = false, isOwnSide = false, dx = 1, dy = 0 },
        { x = x, y = y + 1, north = true, isOwnSide = false, dx = 0, dy = 1 },
    }
    local best, bestFacing
    for _, door in ipairs(candidates) do
        if hasDoor(getSquare(door.x, door.y, z), door.north) then
            local facing = player:getForwardDirectionX() * door.dx + player:getForwardDirectionY() * door.dy
            if not best or facing > bestFacing then best, bestFacing = door, facing end
        end
    end
    if best then return best, best.dx, best.dy end
    return nil
end

function LiftInc.isPowered(square)
    if not SandboxVars.LiftInc.NeedsPower then return true end
    return square ~= nil and (square:hasGridPower() or square:haveElectricity())
end

--- Nil if the player can ride, or the translation key of the reason.
function LiftInc.getProblem(player)
    if player:isDraggingCorpse() then return "IGUI_LiftInc_Corpse" end
    if not LiftInc.isPowered(player:getCurrentSquare()) then return "IGUI_LiftInc_NoPower" end
    return nil
end

--- The stop on level z that the player may ride to from where they stand, or nil.
function LiftInc.getDestination(player, x, y, north, isOwnSide, z)
    if player:isDead() or player:getVehicle() or LiftInc.getProblem(player) then return nil end
    local here = math.floor(player:getZ())
    if z == here or not hasDoor(getSquare(x, y, here), north) then return nil end
    if math.abs(player:getX() - (x + 0.5)) > 2.5 or math.abs(player:getY() - (y + 0.5)) > 2.5 then return nil end
    for _, stop in ipairs(LiftInc.getStops(x, y, north, isOwnSide)) do
        if stop:getZ() == z then return stop end
    end
    return nil
end

--- The name of a level: 1 is the ground, B1 the first basement. Levels where
--- the elevator does not stop keep their number, so the ground is always 1.
function LiftInc.getFloorLabel(z)
    if z < 0 then return "B" .. tostring(-z) end
    return tostring(z + 1)
end

--- From the start of a ride until the elevator is at the other floor.
function LiftInc.getSecondsToArrival(floors)
    return SandboxVars.LiftInc.WaitSeconds + SandboxVars.LiftInc.SecondsPerFloor * floors
end

--- From the start of a ride until the rider gets out.
function LiftInc.getSeconds(floors)
    return LiftInc.getSecondsToArrival(floors) + SandboxVars.LiftInc.ExitSeconds
end

--- Put a character into the middle of a square. The last position has to go
--- along, otherwise the game takes the move back, and the square too, or other
--- players see the rider fall back to the floor below.
function LiftInc.move(character, x, y, z)
    character:setX(x + 0.5)
    character:setY(y + 0.5)
    character:setZ(z)
    character:setLastX(x + 0.5)
    character:setLastY(y + 0.5)
    character:setLastZ(z)
    character:setCurrentSquareFromPosition()
    character:setMovingSquareNow()
end
