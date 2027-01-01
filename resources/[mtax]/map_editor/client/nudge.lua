---@alias Element userdata

local TAP_PIXELS, TAP_MIN, TAP_MAX = 5, 0.01, 1
local WALK_WAIT, WALK_RAMP, WALK_START, WALK_TOP = 220, 1200, 0.15, 0.9
local WALK_NEAR, WALK_FAR, WALK_FAST, WALK_SLOW = 2, 300, 4, 0.2
local NUDGES = {
    arrow_u = function(Ahead)
        return Ahead
    end,
    arrow_d = function(Ahead)
        return { -Ahead[1], -Ahead[2], 0 }
    end,
    arrow_r = function(_, Right)
        return Right
    end,
    arrow_l = function(_, Right)
        return { -Right[1], -Right[2], 0 }
    end,
    pgup = function()
        return { 0, 0, 1 }
    end,
    pgdn = function()
        return { 0, 0, -1 }
    end,
}

local _MTAX = {}

_MTAX.__index = _MTAX

function _MTAX:New()
    local Instance = setmetatable({}, self)
    return Instance
end

function _MTAX:Init()
    self.Walk = nil
end

---@param Key string
---@return boolean
function _MTAX:IsKey(Key)
    return NUDGES[Key] ~= nil
end

---@param Vector table
---@return table
function _MTAX:NearestAxis(Vector)
    if math.abs(Vector[1]) > math.abs(Vector[2]) then
        return { Vector[1] > 0 and 1 or -1, 0, 0 }
    end

    return { 0, Vector[2] > 0 and 1 or -1, 0 }
end

function _MTAX:Pose()
    for _, Mover in ipairs(self.Walk.Movers) do
        if Scene.List[Mover.Subject.id] then
            local Item, Moved = Types:Copy(Mover.Start), {}
            for Axis = 1, 3 do
                Moved[Axis] = Gizmo.Tool.snap
                    and math.floor(self.Walk.Moved[Axis] / Gizmo.Tool.step + 0.5) * Gizmo.Tool.step
                    or self.Walk.Moved[Axis]
            end

            Item.x, Item.y, Item.z = Item.x + Moved[1], Item.y + Moved[2], Item.z + Moved[3]
            Scene:SetLive(Mover.Subject, Item)
        end
    end
end

function _MTAX:Finish()
    if not self.Walk then
        return
    end

    local Operations = {}
    for _, Mover in ipairs(self.Walk.Movers) do
        local Id, Item = Mover.Subject.id, Mover.Subject.item
        if Scene.List[Id] then
            Scene.List[Id], Scene.Live[Id] = Item, nil
            Operations[#Operations + 1] = { op = "update", id = Id, fields = { x = Item.x, y = Item.y, z = Item.z } }
        end
    end

    self.Walk = nil
    Scene:Send(Operations)
    Page:Changed()
end

---@param Key string
---@param Amount number
function _MTAX:Go(Key, Amount)
    local Right, _, Ahead = Camera:Axes()
    self.Walk.Moved = Geometry:Along(
        self.Walk.Moved,
        NUDGES[Key](self:NearestAxis(Ahead), self:NearestAxis(Right)),
        Amount
    )
end

---@param Distance number
---@return number
function _MTAX:TapSize(Distance)
    if Gizmo.Tool.snap then
        return Gizmo.Tool.step
    end

    local Wanted = Distance * TAP_PIXELS / Camera:Focal()
    local Power = 10 ^ math.floor(math.log(Wanted, 10))
    local Size = Power
    for _, Factor in ipairs({ 2, 5, 10 }) do
        if Power * Factor <= Wanted * 1.0001 then
            Size = Power * Factor
        end
    end

    return math.max(TAP_MIN, math.min(TAP_MAX, Size))
end

---@param Key string
function _MTAX:Press(Key)
    if not self.Walk then
        local Movers = {}
        for _, Subject in ipairs(Scene:ChosenItems()) do
            if not Subject.item.locked and Subject.item.type ~= "removal" then
                Movers[#Movers + 1] = { Subject = Subject, Start = Types:Copy(Subject.item) }
            end
        end

        if #Movers == 0 then
            return
        end

        local Distance = Geometry:Length(Geometry:Minus(
            Geometry:ItemMiddle(Movers[#Movers].Start, Scene:Element(Movers[#Movers].Subject.id)),
            Camera:Place()
        ))

        self.Walk = {
            Movers = Movers,
            Keys = {},
            Moved = { 0, 0, 0 },
            Distance = math.max(WALK_NEAR, math.min(WALK_FAR, Distance)),
        }
    end

    self.Walk.Keys[Key] = getTickCount()
    self:Go(
        Key,
        self:TapSize(self.Walk.Distance) * (Input:IsDown("lshift") and 10 or Input:IsDown("lalt") and 0.1 or 1)
    )

    self:Pose()
end

---@param Now number
---@param Milliseconds number
function _MTAX:Keep(Now, Milliseconds)
    if not self.Walk then
        return
    end

    local Pace = Input:IsDown("lshift") and WALK_FAST or Input:IsDown("lalt") and WALK_SLOW or 1
    local Step = math.min(Milliseconds, 100) / 1000 * self.Walk.Distance * Pace
    for Key, Since in pairs(self.Walk.Keys) do
        if not getKeyState(Key) then
            self.Walk.Keys[Key] = nil
        elseif Now - Since > WALK_WAIT then
            self:Go(
                Key,
                Step * (WALK_START + (WALK_TOP - WALK_START) * math.min(1, (Now - Since - WALK_WAIT) / WALK_RAMP))
            )
        end
    end

    if next(self.Walk.Keys) then
        return self:Pose()
    end

    self:Finish()
end

Nudge = _MTAX:New()

Nudge:Init()
