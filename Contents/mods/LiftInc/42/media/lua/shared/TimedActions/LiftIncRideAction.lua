require "TimedActions/ISBaseTimedAction"
require "LiftInc/LiftInc"

--- The ride. In multiplayer complete() runs on the server, which checks
--- everything again and tells the rider's client where to go.
LiftIncRideAction = ISBaseTimedAction:derive("LiftIncRideAction")

local UNITS_PER_SECOND = 48

function LiftIncRideAction:isValid()
    return not self.character:isDraggingCorpse()
end

function LiftIncRideAction:getStop()
    return LiftInc.getDestination(self.character, self.doorX, self.doorY, self.north, self.isOwnSide, self.targetZ)
end

--- Tells the rides apart. Without a server, players on a split screen have no
--- online IDs of their own.
function LiftIncRideAction:getRiderId()
    if isClient() or isServer() then return self.character:getOnlineID() end
    return self.character:getPlayerNum()
end

function LiftIncRideAction:start()
    if isClient() then return end
    local stop = self:getStop()
    if not stop then return end
    LiftInc.playRide(self:getRiderId(), self.character:getCurrentSquare(), stop,
        self.startZ, self.targetZ, self.character)
end

function LiftIncRideAction:serverStart()
    local square, stop = self.character:getCurrentSquare(), self:getStop()
    if not square or not stop then return end
    sendServerCommand(LiftInc.MODULE, "Depart", {
        id = self.character:getOnlineID(),
        x = square:getX(), y = square:getY(), z = square:getZ(),
        toX = stop:getX(), toY = stop:getY(), toZ = stop:getZ(),
    })
end

--- The ride was cancelled or refused.
function LiftIncRideAction:serverStop()
    if self.isComplete then return end
    sendServerCommand(LiftInc.MODULE, "Cancel", { id = self.character:getOnlineID() })
end

function LiftIncRideAction:stop()
    self.hasEnded = true
    if not isClient() then LiftInc.cancelRide(self:getRiderId()) end
    ISBaseTimedAction.stop(self)
end

function LiftIncRideAction:forceCancel()
    self.hasEnded = true
end

function LiftIncRideAction:perform()
    self.performedAt = getTimestampMs()
    ISBaseTimedAction.perform(self)
end

function LiftIncRideAction:complete()
    local stop = self:getStop()
    if not stop then return false end
    self.isComplete = true
    if isServer() then
        LiftInc.sendRider(self.character, stop)
    else
        LiftInc.move(self.character, stop:getX(), stop:getY(), stop:getZ())
        LiftInc.playArrival(self:getRiderId(), stop)
        self.hasEnded = true
    end
    return true
end

--- Moods and wounds don't slow an elevator down.
function LiftIncRideAction:adjustMaxTime(maxTime)
    return maxTime
end

function LiftIncRideAction:getDuration()
    return math.max(1, LiftInc.getSeconds(math.abs(self.targetZ - self.startZ)) * UNITS_PER_SECOND)
end

-- The game sends the parameters to the server by name, so each needs a field
-- of the same name.
function LiftIncRideAction:new(character, doorX, doorY, north, isOwnSide, targetZ)
    local o = ISBaseTimedAction.new(self, character)
    o.doorX, o.doorY, o.north, o.isOwnSide, o.targetZ = doorX, doorY, north, isOwnSide, targetZ
    o.startZ = math.floor(character:getZ())
    o.stopOnWalk = true
    o.stopOnRun = true
    o.stopOnAim = false
    o.maxTime = o:getDuration()
    return o
end
