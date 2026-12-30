--[[
    Choose a floor. In front of an elevator, the Interact key goes one floor up
    and Shift + Interact one floor down. With a controller, the Interact button
    opens the dial and the D-pad goes up and down. An old-fashioned dial turns the choice into its wooden frame, with the current floor in
    wooden digits below. The ride starts when no key was pressed for a moment. Choosing the current floor or walking away cancels.

    The rest of the mod gives its elevator logic with LiftIncDial.setHost(host):
      host.find(player)               the elevator that the player can use from here, and the
                                      direction to it: elevator, dx, dy (one is 0, the other
                                      1 or -1), or nil
      host.getFloors(elevator)        number of floors and the current one, both from 1,
                                      or nil and a text that says why it does not run
      host.getLabel(elevator, floor)  what the dial shows for a floor: digits and "B"
      host.ride(player, elevator, floor)   start the ride; false if it cannot
      host.isRiding(player)           is the ride still going on?
      host.getProblem(player)         a text that says why it does not run now, or nil
      host.getCurrentFloor(player, elevator)   the player's floor now, or nil
    `elevator` is any value that the host likes; the dial only passes it on.
]]

require "ISUI/ISUIElement"
require "ISUI/ISButtonPrompt"

LiftIncDial = LiftIncDial or {}
local host

function LiftIncDial.setHost(newHost)
    host = newHost
end

local CONFIRM_MS = 1000
local FADE_MS = 200
local LINGER_MS = 700 -- after the ride

-- All sizes are in art pixels. The textures have 8 x 8 pixels for each.
local WIDTH, HEIGHT = 122, 64
local HUB_X, HUB_Y = 61, 71.5
local NUMBER_RADIUS = 51
local FACE_ANGLE, CELL_ANGLE = 51, 25.5 -- degrees; the face ends at +/- FACE_ANGLE
local WOOD_WIDTH, WOOD_HEIGHT, WOOD_Y = 14, 20, 44

local DIGIT_WIDTH, DIGIT_HEIGHT = 6, 9
local DIGITS = {
    [0] = { "011110", "111111", "110011", "110011", "110011", "110011", "110011", "111111", "011110" },
    { "001100", "011100", "111100", "001100", "001100", "001100", "001100", "111111", "111111" },
    { "011110", "111111", "110011", "000011", "000110", "001100", "011000", "111111", "111111" },
    { "111110", "111111", "000011", "000011", "011110", "000011", "000011", "111111", "111110" },
    { "000110", "001110", "011110", "110110", "110110", "111111", "111111", "000110", "000110" },
    { "111111", "111111", "110000", "111110", "111111", "000011", "000011", "111111", "111110" },
    { "011110", "111111", "110000", "111110", "111111", "110011", "110011", "111111", "011110" },
    { "111111", "111111", "000011", "000110", "000110", "001100", "001100", "011000", "011000" },
    { "011110", "111111", "110011", "110011", "011110", "110011", "110011", "111111", "011110" },
    { "011110", "111111", "110011", "110011", "111111", "011111", "000011", "111111", "011110" },
    B = { "111110", "111111", "110011", "110011", "111110", "110011", "110011", "111111", "111110" },
}
local NARROW = 0.75 -- three characters have to fit into the frame

local STATE_CHOOSING, STATE_RIDING, STATE_CLOSING = 1, 2, 3

local TEXTURES = "media/ui/LiftInc/"

local Dial = ISUIElement:derive("LiftIncDial")
LiftIncDial.Dial = Dial

local dials = {} -- the open ones, by player number

function LiftIncDial.getDial(player)
    return dials[player:getPlayerNum()]
end

function Dial:new(player, elevator, count, here)
    local num = player:getPlayerNum()
    -- Whole screen pixels keep the pixel art sharp.
    local scale = math.max(2, math.floor(getPlayerScreenHeight(num) / 270 + 0.5))
    local width, height = WIDTH * scale, HEIGHT * scale
    local x = getPlayerScreenLeft(num) + (getPlayerScreenWidth(num) - width) / 2
    local y = getPlayerScreenTop(num) + getPlayerScreenHeight(num) * 0.12
    local o = ISUIElement.new(self, math.floor(x), math.floor(y), width, height)
    o.scale = scale
    o.player, o.playerNum = player, num
    o.elevator, o.count = elevator, count
    o.startX, o.startY, o.startZ = player:getX(), player:getY(), player:getZ()
    o.here, o.index = here, here
    -- The numbers form an endless ring, so the position can go below 1 and
    -- above the number of floors.
    o.target, o.position, o.speed = here, here, 0
    o.alpha = 0
    o.state = STATE_CHOOSING
    o.lastTime = getTimestampMs()
    o.back, o.front = getTexture(TEXTURES .. "back.png"), getTexture(TEXTURES .. "front.png")
    o.wood = {}
    for digit = 0, 9 do o.wood[digit] = getTexture(TEXTURES .. "wood_" .. digit .. ".png") end
    o.wood.B = getTexture(TEXTURES .. "wood_B.png")
    return o
end

function Dial:open()
    self:initialise()
    self:instantiate()
    self:addToUIManager()
    self.javaObject:setConsumeMouseEvents(false)
    dials[self.playerNum] = self
end

function Dial:close(delay)
    self:releaseJoypad()
    self.state = STATE_CLOSING
    self.closeIn = delay or 0
end

function Dial:remove()
    self:releaseJoypad()
    self:removeFromUIManager()
    if dials[self.playerNum] == self then dials[self.playerNum] = nil end
end

--- One step (1 or -1) through 1..count, from the last back to the first and
--- the other way. No %, because the game's Lua gives -1 for -1 % count.
function LiftIncDial.nextFloor(index, count, step)
    index = index + step
    if index > count then return 1 end
    if index < 1 then return count end
    return index
end

function Dial:step(step)
    self.index = LiftIncDial.nextFloor(self.index, self.count, step)
    self.target = self.target + step
    self.confirmIn = CONFIRM_MS
end

function Dial:hasMoved()
    local dx, dy = self.player:getX() - self.startX, self.player:getY() - self.startY
    return self.player:isDead() or self.player:getZ() ~= self.startZ or dx * dx + dy * dy > 1
end

--- Something can come up after the floor was chosen, such as a power cut.
function Dial:showProblem()
    local problem = host.getProblem(self.player)
    if problem then HaloTextHelper.addBadText(self.player, problem) end
end

function Dial:confirm()
    if self.index == self.here or self.player:hasTimedActions() then return self:close() end
    if not host.ride(self.player, self.elevator, self.index) then
        self:showProblem()
        return self:close()
    end
    self:releaseJoypad()
    self.state = STATE_RIDING
end

function Dial:tick(ms)
    if self.state == STATE_CHOOSING then
        if self.hasJoypad or not self.isKeyHeld() then self.confirmIn = self.confirmIn - ms end
        if self:hasMoved() then
            self:close()
        elseif self.confirmIn <= 0 then
            self:confirm()
        end
    elseif self.state == STATE_RIDING and not host.isRiding(self.player) then
        self.here = host.getCurrentFloor(self.player, self.elevator) or self.here
        if self.here ~= self.index and not self.player:isDead() then self:showProblem() end
        self:close(LINGER_MS)
    end

    if self.state == STATE_CLOSING and self.closeIn <= 0 then
        self.alpha = self.alpha - ms / FADE_MS
        if self.alpha <= 0 then return self:remove() end
    else
        if self.closeIn then self.closeIn = self.closeIn - ms end
        self.alpha = math.min(1, self.alpha + ms / FADE_MS)
    end

    -- A spring, so that the numbers swing a little past their place.
    local seconds = ms / 1000
    local pull = 160 * (self.target - self.position) - 17 * self.speed
    self.speed = self.speed + pull * seconds
    self.position = self.position + self.speed * seconds
    if math.abs(self.target - self.position) < 0.004 and math.abs(self.speed) < 0.05 then
        self.position, self.speed = self.target, 0
    end
end

--- Digits are keyed by number, "B" by itself.
local function getCharacter(text, i)
    local character = text:sub(i, i)
    return tonumber(character) or character
end

--- Draw a label on the ring, turned by `angle`, pixel by pixel because the
--- side of the dial can cut through it.
function Dial:drawLabel(text, angle, r, g, b)
    local pixel = #text > 2 and NARROW or 1
    local rad = math.rad(angle)
    local cos, sin = math.cos(rad) * self.scale, math.sin(rad) * self.scale
    local hubX = self:getAbsoluteX() + HUB_X * self.scale
    local hubY = self:getAbsoluteY() + math.floor(HUB_Y * self.scale)
    local left = -(#text * (DIGIT_WIDTH + 1) - 1) * pixel / 2

    local function isVisible(x, y)
        return math.abs(angle + math.deg(math.atan2(x + pixel / 2, y - 0.5))) <= FACE_ANGLE
    end
    local function drawRun(x1, x2, y)
        local ax, ay = hubX + x1 * cos + y * sin, hubY + x1 * sin - y * cos
        local dx, dy = (x2 - x1) * cos, (x2 - x1) * sin
        self:drawTextureAllPoint(nil, ax, ay, ax + dx, ay + dy, ax + dx - sin, ay + dy + cos, ax - sin, ay + cos,
            r, g, b, self.alpha)
    end

    for i = 1, #text do
        local rows = DIGITS[getCharacter(text, i)]
        for row = 1, DIGIT_HEIGHT do
            local y = NUMBER_RADIUS + DIGIT_HEIGHT / 2 - (row - 1)
            local start
            for column = 0, DIGIT_WIDTH do
                local x = left + column * pixel
                -- Column DIGIT_WIDTH does not exist and ends the last run.
                if rows[row]:sub(column + 1, column + 1) == "1" and isVisible(x, y) then
                    start = start or x
                elseif start then
                    drawRun(start, x, y)
                    start = nil
                end
            end
        end
        left = left + (DIGIT_WIDTH + 1) * pixel
    end
end

function Dial:drawNumbers()
    local count = self.count
    local middle = math.floor(self.position + 0.5)
    for place = middle - 3, middle + 3 do
        local angle = (place - self.position) * CELL_ANGLE
        if math.abs(angle) < FACE_ANGLE + 9 then
            local label = host.getLabel(self.elevator, place - math.floor((place - 1) / count) * count)
            if math.abs(angle) < CELL_ANGLE / 2 then
                self:drawLabel(label, angle, 0.59, 0.11, 0.08)
            else
                self:drawLabel(label, angle, 0.25, 0.16, 0.08)
            end
        end
    end
end

--- The current floor, in wooden digits that share their outlines.
function Dial:drawCurrentFloor()
    local text = host.getLabel(self.elevator, self.here)
    local x = HUB_X - math.floor((#text * (WOOD_WIDTH - 1) + 1) / 2)
    for i = 1, #text do
        self:drawTextureScaled(self.wood[getCharacter(text, i)], x * self.scale, WOOD_Y * self.scale,
            WOOD_WIDTH * self.scale, WOOD_HEIGHT * self.scale, self.alpha, 1, 1, 1)
        x = x + WOOD_WIDTH - 1
    end
end

function Dial:prerender()
    local now = getTimestampMs()
    -- Long frames would make the spring unstable.
    local ms = math.min(now - self.lastTime, 50)
    self.lastTime = now
    if not isGamePaused() then self:tick(ms) end
end

function Dial:render()
    if self.alpha <= 0 then return end
    self:drawTextureScaled(self.back, 0, 0, self.width, self.height, self.alpha, 1, 1, 1)
    self:drawNumbers()
    self:drawTextureScaled(self.front, 0, 0, self.width, self.height, self.alpha, 1, 1, 1)
    self:drawCurrentFloor()
end

local function open(player, elevator, step)
    local count, here = host.getFloors(elevator)
    if not count then
        HaloTextHelper.addBadText(player, here)
        return
    end
    local old = LiftIncDial.getDial(player)
    if old then old:remove() end
    local dial = Dial:new(player, elevator, count, here)
    dial:step(step)
    dial:open()
    return dial
end

local function canUseElevator(player)
    return not player:isDead() and not player:getVehicle() and not player:isAiming() and not player:isSitting()
        and not player:hasTimedActions() and player:getCurrentSquare() ~= nil
end

--- The keyboard player if they could use an elevator now, or nil.
local function getRider()
    local player = getSpecificPlayer(0)
    if not player or JoypadState.players[1] or not canUseElevator(player) then return nil end
    return player
end

--- True if the player looks at the elevator and not at an ordinary door or
--- window beside it.
local function isFacing(player, dx, dy)
    if player:getForwardDirectionX() * dx + player:getForwardDirectionY() * dy < 0.75 then return false end
    local square = player:getCurrentSquare()
    local ahead = square:getCell():getGridSquare(square:getX() + dx, square:getY() + dy, square:getZ())
    return not ahead or not (square:getDoorTo(ahead) or square:getWindowTo(ahead))
end

-- The game acts when the key is released, on anything around the player, even
-- a door behind them or a bench. So the dial takes the key as soon as it goes
-- down if the player faces the elevator or the dial is already open, and the
-- game has to ignore it. Otherwise the game goes first, and OnContextKey tells
-- that it found nothing. That event repeats while the key is held down.
local heldKey, step, isPending
local ignoreFrames

function Dial.isKeyHeld()
    return heldKey ~= nil and isKeyDown(heldKey)
end

local function takeKey(player)
    isPending = false
    ignoreFrames = 2
    player:setIgnoreContextKey(true)
end

local function onKeyStartPressed(key)
    if not host or not getCore():isKey(KeybindId.INTERACT, key) or isGamePaused() then return end
    heldKey, step, isPending = key, isShiftKeyDown() and -1 or 1, true

    local dial = dials[0]
    if dial and dial.state == STATE_CHOOSING and not dial.hasJoypad then
        takeKey(dial.player)
        return dial:step(step)
    end
    local player = getRider()
    if not player then return end
    local elevator, dx, dy = host.find(player)
    if elevator and isFacing(player, dx, dy) then
        takeKey(player)
        open(player, elevator, step)
    end
end

local function onContextKey(player)
    if not isPending or player ~= getRider() then return end
    isPending = false
    local elevator = host.find(player)
    if elevator then open(player, elevator, step) end
end

--- Give the key back to the game, but only after it has seen the release.
local function onTick()
    if not ignoreFrames or Dial.isKeyHeld() then return end
    ignoreFrames = ignoreFrames - 1
    if ignoreFrames > 0 then return end
    ignoreFrames = nil
    local player = getSpecificPlayer(0)
    if player then player:setIgnoreContextKey(false) end
end

Events.OnKeyStartPressed.Add(onKeyStartPressed)
Events.OnContextKey.Add(onContextKey)
Events.OnTick.Add(onTick)

-- With a controller the game shows what each button does now, so the elevator
-- gets a prompt of its own on the Interact button. While the player chooses,
-- the dial has the controller's focus.

local function isInteractButton(button)
    return button == CharacterJoypadButtonBinding.Interact:getJoypadButton()
end

local function openWithJoypad(prompt)
    local player = getSpecificPlayer(prompt.player)
    if not player or not canUseElevator(player) then return end
    local elevator = host.find(player)
    local dial = elevator and open(player, elevator, 1)
    if not dial then return end
    dial.hasJoypad = true
    setJoypadFocus(prompt.player, dial)
end

local getBestInteractButtonAction = ISButtonPrompt.getBestInteractButtonAction
function ISButtonPrompt:getBestInteractButtonAction(dir)
    getBestInteractButtonAction(self, dir)
    local player = getSpecificPlayer(self.player)
    if not host or not player or not canUseElevator(player) then return end
    local elevator, dx, dy = host.find(player)
    if elevator and isFacing(player, dx, dy) then
        self:setButtonBindingPrompt(CharacterJoypadButtonBinding.Interact, getText("IGUI_LiftInc_ChooseFloor"), openWithJoypad)
    end
end

Dial.disableJoypadNavigation = true

function Dial:releaseJoypad()
    if self.hasJoypad and getJoypadFocus(self.playerNum) == self then setJoypadFocus(self.playerNum, nil) end
end

function Dial:onJoypadDirUp()
    if self.state == STATE_CHOOSING then self:step(1) end
end

function Dial:onJoypadDirDown()
    if self.state == STATE_CHOOSING then self:step(-1) end
end

function Dial:onJoypadDown(button)
    if self.state ~= STATE_CHOOSING then return end
    if isInteractButton(button) then
        self:step(1)
    elseif button == Joypad.BButton then
        self:close()
    end
end
