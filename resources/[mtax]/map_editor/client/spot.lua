---@alias Element userdata

local FILL, TIGHT = 0.6, 0.95
local NEAR_MIN = 3
local REACH = { 1, 0.75, 1.35, 0.5, 1.8 }
local STAND_FROM, STAND_TO, STAND_NEAR = 0.6, 1.35, 8
local OFF_CENTER = 0.5
local SINK, SINK_EXTRA = 0.2, 0.3
local BACK, RISE = { 0.5, 1 }, { 1, 2, 4, 7, 12 }
local RISE_MIN, MOVE_LIMIT, MOVE_FACTOR = 3, 90, 1.6
local GROUND_RANGE, MARK_RANGE = 200, 60
local ROOM = 0.4
local FLOOR_SLOPE = 0.5
local UNEVEN, UNEVEN_FACTOR = 0.3, 0.05
local EDGE, SIDE = 0.9, 0.6
local CROSSINGS = { { -1, -1, 1, 1 }, { -1, 1, 1, -1 }, { -1, 0, 1, 0 }, { 0, -1, 0, 1 } }
local LEAVES_FROM, LEAVES_WIDE, LEAVES_STEPS, LEAVES_RANGE = 0.35, 0.4, 12, 110
local DOWN, UP = { 0, 0, -1 }, { 0, 0, 1 }

local _MTAX = {}

_MTAX.__index = _MTAX

function _MTAX:New()
    local Instance = setmetatable({}, self)
    return Instance
end

function _MTAX:Init()
    self.Trees = {}

    for _, Model in ipairs(ModelData.Trees) do
        self.Trees[Model] = true
    end
end

---@param From table
---@param To table
---@param Ignored? Element
---@return boolean
function _MTAX:IsOpen(From, To, Ignored)
    local Way = Geometry:Minus(To, From)
    local Distance = Geometry:Length(Way)
    return Distance < 0.01 or Scene:Cast(From, Geometry:Normalize(Way), Ignored, Distance) == nil
end

---@param From table
---@param Reach number
---@param Ignored? Element
---@return table
function _MTAX:LeavesAround(From, Reach, Ignored)
    local List, Removed = {}, {}
    local function Add(Tree, Scale)
        local Size = Geometry:MeshSize(Tree.model)
        local Height = (Size[6] - Size[3]) * Scale
        List[#List + 1] = {
            X = Tree.x,
            Y = Tree.y,
            Radius = math.max(Size[4] - Size[1], Size[5] - Size[2]) * Scale * LEAVES_WIDE,
            Low = Tree.z + Size[3] * Scale + Height * LEAVES_FROM,
            High = Tree.z + Size[6] * Scale,
        }
    end

    local Interior, Dimension = getElementInterior(localPlayer), getElementDimension(localPlayer)
    for Id, Item in pairs(Scene.List) do
        if self.Trees[Item.model] and Item.type == "removal" then
            Removed[#Removed + 1] = Item
        elseif self.Trees[Item.model] and Item.type == "object" and not Scene.Hidden[Id]
            and FarView:IsHere(Item, Interior, Dimension)
            and Scene.Elements[Id] ~= Ignored
            and Geometry:Length(Geometry:Minus({ Item.x, Item.y, Item.z }, From)) < Reach
        then
            Add(Item, Item.sz)
        end
    end

    for _, Prop in ipairs(getWorldPropsWithinRange(From[1], From[2], From[3], Reach, ModelData.Trees) or {}) do
        local Gone = false
        for _, Item in ipairs(Removed) do
            Gone = Gone
                or Geometry:Length(Geometry:Minus({ Item.x, Item.y, Item.z }, { Prop.x, Prop.y, Prop.z })) < 0.5
        end

        if not Gone and self.Trees[math.floor(Prop.model)] then
            Add({ model = math.floor(Prop.model), x = Prop.x, y = Prop.y, z = Prop.z }, 1)
        end
    end

    return List
end

---@param Leaves table
---@param From table
---@param X number
---@param Y number
---@param Low number
---@param High number
---@return boolean
function _MTAX:IsUnderLeaves(Leaves, From, X, Y, Low, High)
    local Middle = (Low + High) / 2
    for _, Crown in ipairs(Leaves) do
        for Step = 1, LEAVES_STEPS do
            local Share = Step / LEAVES_STEPS
            local PX, PY, PZ =
                From[1] + (X - From[1]) * Share, From[2] + (Y - From[2]) * Share, From[3] + (Middle - From[3]) * Share
            if PZ > Crown.Low and PZ < Crown.High and (PX - Crown.X) ^ 2 + (PY - Crown.Y) ^ 2 < Crown.Radius ^ 2 then
                return true
            end
        end

        if High > Crown.Low and Low < Crown.High and (X - Crown.X) ^ 2 + (Y - Crown.Y) ^ 2 < Crown.Radius ^ 2 then
            return true
        end
    end

    return false
end

---@param X number
---@param Y number
---@param Z number
---@param Sight table
---@return number|nil
---@return table|nil
function _MTAX:FloorAt(X, Y, Z, Sight)
    local Hit = Scene:Cast({ X, Y, Z }, DOWN, Sight.Ignored, GROUND_RANGE)
    local Water = getWaterLevel(X, Y, Z, true)
    if Water and Water < Sight.From[3] and Z - Water < GROUND_RANGE and (not Hit or Water > Hit.place[3]) then
        return Water, UP
    end

    if Hit then
        return Hit.place[3], Hit.normal
    end
end

---@param Box table
---@param Sight table
---@return table
function _MTAX:Framing(Box, Sight)
    local Right, Up, Ahead = Camera:Axes()
    local function Reach(Axis)
        return math.abs(Axis[1]) * Box.Wide[1] + math.abs(Axis[2]) * Box.Wide[2] + math.abs(Axis[3]) * Box.Height / 2
    end

    local View = Sight.View
    local Across, Tall = (View.right - View.left) / 2, (View.top - View.bottom) / 2
    local Size, Deep = math.max(Reach(Right) / Across, Reach(Up) / Tall), Reach(Ahead)
    return {
        Right = Right,
        Up = Up,
        Ahead = Ahead,
        Across = Across,
        Tall = Tall,
        Deep = Deep,
        X = (View.left + View.right) / 2,
        Y = (View.top + View.bottom) / 2,
        Distance = math.max(NEAR_MIN, Size / FILL + Deep),
        Tightest = Size / TIGHT + Deep + ROOM,
    }
end

---@param Frame table
---@param Eye table
---@param Place table
---@return number
function _MTAX:OffCenter(Frame, Eye, Place)
    local Way = Geometry:Minus(Place, Eye)
    local Depth = Geometry:Dot(Way, Frame.Ahead)
    if Depth <= 0.1 then
        return math.huge
    end

    return math.max(
        math.abs(Geometry:Dot(Way, Frame.Right) / Depth - Frame.X) / Frame.Across,
        math.abs(Geometry:Dot(Way, Frame.Up) / Depth - Frame.Y) / Frame.Tall
    )
end

---@param Box table
---@param X number
---@param Y number
---@param Base number
---@param Sight table
---@return number
function _MTAX:HighestUnder(Box, X, Y, Base, Sight)
    local Top, Highest = Base + Box.Height + ROOM, Base
    for Across = -1, 1 do
        for Deep = -1, 1 do
            if Across ~= 0 or Deep ~= 0 then
                local Hit = Scene:Cast(
                    { X + Across * Box.Wide[1] * EDGE, Y + Deep * Box.Wide[2] * EDGE, Top }, DOWN, Sight.Ignored,
                    Top - Base
                )

                if Hit then
                    Highest = math.max(Highest, Hit.place[3])
                end
            end
        end
    end

    return Highest
end

---@param Box table
---@param X number
---@param Y number
---@param Base number
---@param Uneven number
---@param Sight table
---@return boolean
function _MTAX:IsCrossed(Box, X, Y, Base, Uneven, Sight)
    for _, Height in ipairs({ math.min(Uneven + 0.1, Box.Height * EDGE), Box.Height / 2, Box.Height * EDGE }) do
        for _, Line in ipairs(CROSSINGS) do
            local A = { X + Line[1] * Box.Wide[1], Y + Line[2] * Box.Wide[2], Base + Height }
            local B = { X + Line[3] * Box.Wide[1], Y + Line[4] * Box.Wide[2], Base + Height }
            if not self:IsOpen(A, B, Sight.Ignored) or not self:IsOpen(B, A, Sight.Ignored) then
                return true
            end
        end
    end

    return false
end

---@param Box table
---@param Frame table
---@param Eye table
---@param Middle table
---@param Sight table
---@return boolean
function _MTAX:IsInSight(Box, Frame, Eye, Middle, Sight)
    if math.abs(Eye[1] - Middle[1]) < Box.Wide[1] + ROOM and math.abs(Eye[2] - Middle[2]) < Box.Wide[2] + ROOM
        and math.abs(Eye[3] - Middle[3]) < Box.Height / 2 + ROOM
    then
        return false
    end

    local Across = (math.abs(Frame.Right[1]) * Box.Wide[1] + math.abs(Frame.Right[2]) * Box.Wide[2]) * SIDE
    return self:IsOpen(Eye, Middle, Sight.Ignored)
        and self:IsOpen(Eye, Geometry:Along(Middle, UP, Box.Height * (EDGE - 0.5)), Sight.Ignored)
        and self:IsOpen(Eye, Geometry:Along(Middle, Frame.Right, Across), Sight.Ignored)
        and self:IsOpen(Eye, Geometry:Along(Middle, Frame.Right, -Across), Sight.Ignored)
end

---@param Box table
---@param Frame table
---@param Eye table
---@param Sight table
---@return number|nil
function _MTAX:Standing(Box, Frame, Eye, Sight)
    local Way = Sight.Way
    if Way[3] > -0.03 then
        return nil
    end

    local Furthest = math.max(STAND_NEAR, Frame.Distance * STAND_TO)
    local Hit = Scene:Cast(Eye, Way, Sight.Ignored, Furthest + Box.Height)
    local Reach = math.min(Frame.Distance, Hit and Geometry:Length(Geometry:Minus(Hit.place, Eye)) - 0.1 or math.huge)
    for _ = 1, 2 do
        local Place = Geometry:Along(Eye, Way, Reach)
        local Base = self:FloorAt(Place[1], Place[2], Place[3], Sight)
        if not Base then
            return nil
        end

        Reach = (Eye[3] - Base - Box.Height / 2) / -Way[3]
        if Reach < math.max(Frame.Tightest, Frame.Distance * STAND_FROM) or Reach > Furthest then
            return nil
        end

        if not self:IsOpen(Eye, Geometry:Along(Eye, Way, Reach), Sight.Ignored) then
            return nil
        end
    end

    return Reach
end

---@param Box table
---@param Frame table
---@param Eye table
---@param Reach number
---@param Sight table
---@param Leaves table
---@return table|nil
function _MTAX:Settled(Box, Frame, Eye, Reach, Sight, Leaves)
    local Middle = Geometry:Along(Eye, Sight.Way, Reach)
    if not self:IsOpen(Eye, Middle, Sight.Ignored) then
        return nil
    end

    local Base, Normal = self:FloorAt(Middle[1], Middle[2], Middle[3], Sight)
    local Bottom = Middle[3] - Box.Height / 2
    local Uneven = 0
    if Base and Bottom - Base <= SINK * Box.Height + SINK_EXTRA then
        Uneven = UNEVEN + UNEVEN_FACTOR * math.max(Box.Wide[1], Box.Wide[2])
        local Highest = self:HighestUnder(Box, Middle[1], Middle[2], Base, Sight)
        if Highest - Base > Uneven then
            Base, Normal, Uneven = Highest, nil, 0
        end

        Bottom = Base
    else
        Normal = nil
    end

    Middle[3] = Bottom + Box.Height / 2
    if self:OffCenter(Frame, Eye, Middle) > OFF_CENTER then
        return nil
    end

    if not self:IsInSight(Box, Frame, Eye, Middle, Sight)
        or self:IsCrossed(Box, Middle[1], Middle[2], Bottom, Uneven, Sight)
    then
        return nil
    end

    return {
        Eye = Eye,
        Middle = not Normal and Middle or nil,
        Place = Normal and { Middle[1], Middle[2], Bottom } or nil,
        Normal = Normal,
        Floor = Base,
        Leaves = self:IsUnderLeaves(Leaves, Eye, Middle[1], Middle[2], Bottom, Bottom + Box.Height),
    }
end

---@param Box table
---@param Frame table
---@param Sight table
---@return table
function _MTAX:MovesOf(Box, Frame, Sight)
    local List = { { 0, 0, 0 } }
    local Rise = math.max(RISE_MIN, Box.Height / 2)
    for _, Back in ipairs(BACK) do
        List[#List + 1] = Geometry:Along({ 0, 0, 0 }, Sight.Way, -Back * Frame.Distance)
    end

    for _, Up in ipairs(RISE) do
        List[#List + 1] = { 0, 0, Up * Rise }
        for _, Back in ipairs(BACK) do
            List[#List + 1] = Geometry:Along({ 0, 0, Up * Rise }, Sight.Way, -Back * Frame.Distance)
        end
    end

    table.sort(List, function(A, B)
        return Geometry:Length(A) < Geometry:Length(B)
    end)

    if Sight.Last then
        table.insert(List, 2, Geometry:Minus(Sight.Last, Sight.From))
    end

    return List
end

---@param Box table
---@param Frame table
---@param Sight table
---@return table
function _MTAX:Closest(Box, Frame, Sight)
    local From, Way = Sight.From, Sight.Way
    local Hit = Scene:Cast(From, Way, Sight.Ignored)
    local Reach = math.max(
        Box.Radius * 1.1 + 0.5,
        math.min(
            Frame.Distance, Hit and Geometry:Length(Geometry:Minus(Hit.place, From)) - Frame.Deep or math.huge
        )
    )

    local Middle = Geometry:Along(From, Way, Reach)
    local Floor = self:FloorAt(From[1], From[2], From[3], Sight)
    if Floor then
        Middle[3] = math.max(Middle[3], Floor + Box.Height / 2)
    end

    return { Eye = From, Middle = Middle, Floor = Floor }
end

---@param Box table
---@param Sight table
---@return table
function _MTAX:Find(Box, Sight)
    local Frame = self:Framing(Box, Sight)
    local Leaves = self:LeavesAround(Sight.From, math.min(LEAVES_RANGE, Frame.Distance * 2 + Box.Radius), Sight.Ignored)
    local Shaded
    for _, Move in ipairs(self:MovesOf(Box, Frame, Sight)) do
        local Distance = Geometry:Length(Move)
        local Eye = { Sight.From[1] + Move[1], Sight.From[2] + Move[2], Sight.From[3] + Move[3] }
        if Distance <= math.max(MOVE_LIMIT, Frame.Distance * MOVE_FACTOR)
            and self:IsOpen(Sight.From, Eye, Sight.Ignored)
        then
            local List = { self:Standing(Box, Frame, Eye, Sight) or Frame.Distance }
            for _, Factor in ipairs(REACH) do
                List[#List + 1] = Frame.Distance * Factor
            end

            for _, Reach in ipairs(List) do
                local Found = Reach >= Frame.Tightest and self:Settled(Box, Frame, Eye, Reach, Sight, Leaves)
                if Found and not Found.Leaves then
                    return Found
                end

                Shaded = Shaded or Found or nil
            end
        end
    end

    return Shaded or self:Closest(Box, Frame, Sight)
end

---@param Sight table
---@return table
function _MTAX:Mark(Sight)
    local Hit = Scene:Cast(Sight.From, Sight.Way, Sight.Ignored, MARK_RANGE)
    if Hit and Hit.normal[3] > FLOOR_SLOPE then
        return { Eye = Sight.From, Place = Hit.place, Normal = Hit.normal }
    end

    local Place = Geometry:Along(
        Sight.From, Sight.Way,
        math.min(NEAR_MIN * 2, Hit and Geometry:Length(Geometry:Minus(Hit.place, Sight.From)) - ROOM or math.huge)
    )

    local Floor, Normal = self:FloorAt(Place[1], Place[2], Place[3], Sight)
    if not Floor then
        return { Eye = Sight.From, Middle = Place }
    end

    return { Eye = Sight.From, Place = { Place[1], Place[2], Floor }, Normal = Normal }
end

Spot = _MTAX:New()

Spot:Init()
