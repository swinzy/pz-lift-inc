-- Stand-alone tests: lua tests/run.lua [doors.txt]
-- doors.txt lists the elevator doors of the game's map (made from the map files, not part of this repository):
-- x y z tile, then room, floor and solid for the door's own side and the side across, then the shaft's side if known.
local MOD = (arg[0]:match("^(.*)/tests/") or ".") .. "/Contents/mods/LiftInc/42/media/lua/"

local squares = {}
local function key(x, y, z) return x .. "," .. y .. "," .. z end
local Square = {}
Square.__index = Square
function Square:getX() return self.x end
function Square:getY() return self.y end
function Square:getZ() return self.z end
function Square:getRoom() return self.room and { getName = function() return self.room end } end
function Square:TreatAsSolidFloor() return self.floor end
function Square:isSolid() return self.solid end
function Square:isSolidTrans() return false end
function Square:hasGridPower() return self.grid end
function Square:haveElectricity() return self.generator end
function Square:getObjects()
    local list = self.sprites
    return {
        size = function() return #list end,
        get = function(_, i) return { getSprite = function() return { getName = function() return list[i + 1] end } end } end,
    }
end
local function square(x, y, z)
    local k = key(x, y, z)
    squares[k] = squares[k] or setmetatable({ x = x, y = y, z = z, sprites = {}, grid = true }, Square)
    return squares[k]
end
function getCell() return { getGridSquare = function(_, x, y, z) return squares[key(x, y, z)] end } end
SandboxVars = { LiftInc = { NeedsPower = true, WaitSeconds = 0.5, SecondsPerFloor = 0.25, ExitSeconds = 1 } }
dofile(MOD .. "shared/LiftInc/LiftInc.lua")

local function player(sq, dx, dy)
    local p = { x = sq.x + 0.5, y = sq.y + 0.5, z = sq.z }
    function p:getX() return self.x end
    function p:getY() return self.y end
    function p:getZ() return self.z end
    function p:getCurrentSquare() return squares[key(math.floor(self.x), math.floor(self.y), self.z)] end
    function p:getForwardDirectionX() return dx or 0 end
    function p:getForwardDirectionY() return dy or 0 end
    function p:isDead() return false end
    function p:getVehicle() return nil end
    function p:isDraggingCorpse() return self.drags or false end
    function p:setCurrentSquareFromPosition() end
    function p:setMovingSquareNow() end
    for _, axis in ipairs({ "X", "Y", "Z" }) do
        p["set" .. axis] = function(self, v) self[axis:lower()] = v end
        p["setLast" .. axis] = function(self, v) self["last" .. axis] = v end
    end
    return p
end

-- A small tower: door on the north edge, shaft to the north without a floor, z -1 to 2.
for z = -1, 2 do
    local lobby, shaft = square(10, 10, z), square(10, 9, z)
    lobby.floor, lobby.sprites, shaft.room = true, { "wall", "fixtures_escalators_01_50" }, "elevator"
end
local rider = player(square(10, 10, 0), 0, -1)
local door, dx, dy = LiftInc.findDoor(rider)
assert(door.north and door.isOwnSide and dx == 0 and dy == -1)
assert(#LiftInc.getStops(10, 10, true, true) == 4)
assert(LiftInc.getStops(10, 10, true, false)[1] == square(10, 10, -1), "a rider in the shaft gets out into the lobby")
local stop = LiftInc.getDestination(rider, 10, 10, true, true, -1)
assert(stop == square(10, 10, -1))
assert(not LiftInc.getDestination(rider, 10, 10, true, true, 0), "same floor")
assert(not LiftInc.getDestination(rider, 10, 10, true, true, 3), "no such floor")
LiftInc.move(rider, 10, 10, -1)
assert(rider.z == -1 and rider.lastZ == -1 and rider.x == 10.5 and rider.lastX == 10.5)
rider.drags = true
assert(LiftInc.getProblem(rider) == "IGUI_LiftInc_Corpse")
rider.drags = false
square(10, 10, -1).grid = false
assert(LiftInc.getProblem(rider) == "IGUI_LiftInc_NoPower")
assert(not LiftInc.getDestination(rider, 10, 10, true, true, 1), "no power")
square(10, 10, -1).generator = true
assert(not LiftInc.getProblem(rider), "generator")
rider.x = 14.5
assert(not LiftInc.getDestination(rider, 10, 10, true, true, 1), "too far away")
assert(LiftInc.getSecondsToArrival(3) == 1.25 and LiftInc.getSeconds(3) == 2.25)
assert(LiftInc.getFloorLabel(0) == "1" and LiftInc.getFloorLabel(25) == "26")
assert(LiftInc.getFloorLabel(-1) == "B1" and LiftInc.getFloorLabel(-17) == "B17")

-- Doors elsewhere on some floors: opposite side of a shaft of 3 squares on floor 0, one square along the wall on floor 2.
local function door(x, y, z, isOwn)
    square(x, y, z).sprites = { "fixtures_escalators_01_48" }
    square(isOwn and x or x - 1, y, z).floor = true
end
door(50, 50, 0, true) door(47, 50, 1, false) door(47, 51, 2, false)
door(50, 60, 0, true) door(45, 60, 1, false) -- 5 squares: another elevator
local function listStops(...)
    local list = {}
    for _, s in ipairs(LiftInc.getStops(...)) do list[#list + 1] = key(s.x, s.y, s.z) end
    return table.concat(list, " ")
end
assert(listStops(50, 50, false, true) == "50,50,0 46,50,1", listStops(50, 50, false, true))
assert(listStops(47, 50, false, false) == "50,50,0 46,50,1 46,51,2", listStops(47, 50, false, false))
assert(listStops(47, 51, false, false) == "46,50,1 46,51,2")
assert(listStops(50, 60, false, true) == "50,60,0")
print("logic ok")

local path = arg[1]
if not path then return end
squares = {}
local doors = {}
for line in io.lines(path) do
    local f = {}
    for word in line:gmatch("%S+") do f[#f + 1] = word end
    local x, y, z, tile = tonumber(f[1]), tonumber(f[2]), tonumber(f[3]), tonumber(f[4])
    local north = tile >= 50
    local own, across = square(x, y, z), north and square(x, y - 1, z) or square(x - 1, y, z)
    table.insert(own.sprites, "fixtures_escalators_01_" .. tile)
    own.room, own.floor, own.solid = f[5] ~= "-" and f[5] or nil, f[6] == "1", f[7] == "1"
    across.room, across.floor, across.solid = f[8] ~= "-" and f[8] or nil, f[9] == "1", f[10] == "1"
    doors[#doors + 1] = { x = x, y = y, z = z, north = north, own = own, across = across, shaft = f[11] }
end
local rides, elsewhere, single, blocked = 0, 0, 0, 0
for _, d in ipairs(doors) do
    for _, isOwn in ipairs({ true, false }) do
        -- Start in the lobby; where the map does not tell which side that is, try both.
        if d.shaft ~= (isOwn and "own" or "across") then
            local start = isOwn and d.own or d.across
            if not start.floor or start.solid then
                blocked = blocked + 1
            else
                local sign = isOwn and -1 or 1
                local p = player(start, d.north and 0 or sign, d.north and sign or 0)
                local found = LiftInc.findDoor(p)
                assert(found.x == d.x and found.y == d.y and found.north == d.north and found.isOwnSide == isOwn)
                local stops = LiftInc.getStops(d.x, d.y, d.north, isOwn)
                if #stops < 2 then single = single + 1 if os.getenv("LIST") then print("single", key(d.x, d.y, d.z), isOwn) end end
                for _, s in ipairs(stops) do
                    if s.x ~= start.x or s.y ~= start.y then
                        -- One square along the wall, or straight across the shaft. And the way back exists.
                        local along = d.north and s.x - start.x or s.y - start.y
                        local over = (d.north and s.y - start.y or s.x - start.x) * (isOwn and -1 or 1)
                        assert(math.abs(along) == 1 and over == 0 or along == 0 and (over == 4 or over == 5),
                            "left the lobby at " .. key(d.x, d.y, d.z) .. " to " .. key(s.x, s.y, s.z))
                        local back = player(s, 0, 0)
                        local e = LiftInc.findDoor(back)
                        local home = LiftInc.getDestination(back, e.x, e.y, e.north, e.isOwnSide, d.z)
                        assert(home, "no way back to " .. key(d.x, d.y, d.z))
                        elsewhere = elsewhere + 1
                    end
                    assert(s.floor and not s.solid)
                    if s.z ~= d.z then
                        assert(LiftInc.getDestination(p, d.x, d.y, d.north, isOwn, s.z) == s)
                        rides = rides + 1
                    end
                end
            end
        end
    end
end
print(#doors .. " door squares, " .. rides .. " rides ok (" .. elsewhere .. " to doors elsewhere), " .. single .. " starts without another floor, " .. blocked .. " blocked starts")
