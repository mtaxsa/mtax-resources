---@alias Element userdata

local AXES = { RZ = "RX", RX = "RY", RY = "RZ" }
local AXIS_LABEL = { RX = "X", RY = "Y", RZ = "Z" }
local FREE_DISTANCE = 20
local LIFT_SPEED = 3
local TURN_STEP, TURN_BIG, TURN_FINE = 15, 45, 1
local SHOW_SPEED = 0.04
local BOXED = { object = true, vehicle = true, ped = true }

local _MTAX = {}

_MTAX.__index = _MTAX

function _MTAX:New()
    local Instance = setmetatable({}, self)
    return Instance
end

function _MTAX:Init()
    self.Now = nil
end

---@param Hold table
function _MTAX:FinishGhosts(Hold)
    for _, Ghost in ipairs(Hold.Ghosts) do
        if isElement(Ghost) then
            destroyElement(Ghost)
        end
    end
end

---@return boolean
function _MTAX:Cancel()
    if not self.Now then
        return false
    end

    self:FinishGhosts(self.Now)
    self.Now = nil
    return true
end

---@param Templates table
---@param Options? table
---@return boolean
function _MTAX:Begin(Templates, Options)
    self:Cancel()
    local Hold = {
        Templates = {},
        Ghosts = {},
        Axis = "RZ",
        RX = 0,
        RY = 0,
        RZ = 0,
        Lift = 0,
        Distance = FREE_DISTANCE,
        Surface = true,
        Turned = 0,
        Keep = Options and Options.Keep or false,
        Label = Options and Options.Label or Scene:ItemLabel(Templates[1]),
    }

    local Low, High = Geometry:ItemsBox(Templates)
    for Index, Item in ipairs(Templates) do
        local Ghost, Allowed = Scene:CreateGhost(Item)
        if not Allowed then
            self:FinishGhosts(Hold)
            return false
        end

        Hold.Templates[Index] = Types:Copy(Item)
        Hold.Templates[Index].locked = false
        if Ghost then
            Hold.Ghosts[Index] = Ghost
        end
    end

    if #Templates > 1 then
        Hold.Anchor = { (Low[1] + High[1]) / 2, (Low[2] + High[2]) / 2, Low[3] }
    else
        local Item = Templates[1]
        Hold.Anchor = { Item.x, Item.y, Item.z }
        Hold.RX, Hold.RY, Hold.RZ = Item.rx, Item.ry, Item.rz
    end

    Hold.Radius = math.max(0.5, Geometry:Length(Geometry:Minus(High, Low)) / 2)
    self.Now = Hold
    return true
end

---@return table
function _MTAX:Items()
    local Hold, List = self.Now, {}
    if #Hold.Templates == 1 then
        local Item = Types:Copy(Hold.Templates[1])
        Item.x, Item.y, Item.z = Hold.Place[1], Hold.Place[2], Hold.Place[3]
        Item.rx, Item.ry, Item.rz = Hold.RX, Hold.RY, Hold.RZ
        if not Types.Turns[Item.type] then
            Item.rx, Item.ry, Item.rz = 0, 0, 0
        end

        return { Item }
    end

    for Index, Template in ipairs(Hold.Templates) do
        local Item = Types:Copy(Template)
        local Offset = Geometry:Spin(
            { Item.x - Hold.Anchor[1], Item.y - Hold.Anchor[2], Item.z - Hold.Anchor[3] }, { 0, 0, 1 }, Hold.RZ
        )

        Item.x, Item.y, Item.z = Hold.Place[1] + Offset[1], Hold.Place[2] + Offset[2], Hold.Place[3] + Offset[3]
        if Types.Turns[Item.type] and Hold.RZ ~= 0 then
            local Right, Front, Up = Geometry:ItemAxes(Item)
            local Axis = { 0, 0, 1 }
            Item.rx, Item.ry, Item.rz = Geometry:AnglesOf(
                Item.type, Geometry:Spin(Right, Axis, Hold.RZ), Geometry:Spin(Front, Axis, Hold.RZ),
                Geometry:Spin(Up, Axis, Hold.RZ)
            )
        end

        List[Index] = Item
    end

    return List
end

---@param Direction number
function _MTAX:Wheel(Direction)
    local Hold = self.Now
    local Step = getKeyState("lshift") and TURN_BIG or getKeyState("lalt") and TURN_FINE or TURN_STEP
    local Axis = #Hold.Templates == 1 and Hold.Axis or "RZ"
    Hold[Axis] = (Hold[Axis] + Step * Direction) % 360
end

function _MTAX:NextAxis()
    self.Now.Axis = AXES[self.Now.Axis]
end

---@return string
function _MTAX:AxisLabel()
    return self.Now and AXIS_LABEL[self.Now.Axis] or ""
end

---@param Value number
---@return number
function _MTAX:Snapped(Value)
    return math.floor(Value / Gizmo.Tool.step + 0.5) * Gizmo.Tool.step
end

---@param Hold table
---@param Pointer table
---@return table
function _MTAX:FollowSurface(Hold, Pointer)
    local Hit = Pointer.Hit or Scene:Cast(Pointer.From, Pointer.Way)
    if not Hit then
        return Geometry:Along(Pointer.From, Pointer.Way, Hold.Distance)
    end

    local Normal = Hit.normal
    if Normal[3] > 0.5 and not Gizmo.Tool.lean then
        Normal = { 0, 0, 1 }
    end

    if #Hold.Templates > 1 then
        return Hit.place
    end

    local Item = self:Items()[1]
    if Gizmo.Tool.lean and Types.Turns[Item.type] and Item.type ~= "ped" then
        local Right, Front, Up = Geometry:RotationAxes(0, 0, Hold.RZ)
        local Axis = Geometry:Cross(Up, Normal)
        if Geometry:Length(Axis) > 1e-6 then
            local Degrees = math.deg(math.acos(math.max(-1, math.min(1, Geometry:Dot(Up, Normal)))))
            Axis = Geometry:Normalize(Axis)
            Hold.Leaned = {
                Geometry:AnglesOf(
                    Item.type, Geometry:Spin(Right, Axis, Degrees), Geometry:Spin(Front, Axis, Degrees),
                    Geometry:Spin(Up, Axis, Degrees)
                ),
            }

            Item.rx, Item.ry, Item.rz = Hold.Leaned[1], Hold.Leaned[2], Hold.Leaned[3]
        end
    end

    local Place = Hit.place
    if Scene:IsMarked(Item) then
        return Item.type == "blip" and Geometry:Along(Place, Normal, 1)
            or Item.type == "pickup" and Geometry:Along(Place, Normal, 0.6) or Place
    end

    if Item.type == "ped" then
        return Geometry:Along(Place, { 0, 0, 1 }, 1)
    end

    return Geometry:Along(
        Place,
        Normal,
        Geometry:SupportDistance(Item, Hold.Ghosts[1], Normal[1], Normal[2], Normal[3])
    )
end

---@param Hold table
---@return table
---@return table
function _MTAX:BoxOf(Hold)
    local List = self:Items()
    if #List > 1 then
        return Geometry:ItemsBox(List)
    end

    return Geometry:WorldBox(List[1], Hold.Ghosts[1])
end

---@param Hold table
---@return number
---@return number
function _MTAX:WholeBox(Hold)
    local Low, High = self:BoxOf(Hold)
    local Mesh = #Hold.Templates == 1 and Hold.Templates[1].type == "object"
        and Geometry:MeshSize(Hold.Templates[1].model)
    if not Mesh then
        return Low, High
    end

    for _, Corner in ipairs(Geometry:CornersOf(self:Items()[1], Mesh)) do
        for Axis = 1, 3 do
            Low[Axis], High[Axis] = math.min(Low[Axis], Corner[Axis]), math.max(High[Axis], Corner[Axis])
        end
    end

    return Low, High
end

---@param Hold table
function _MTAX:Show(Hold)
    local List = self:Items()
    for Index, Item in ipairs(List) do
        if Hold.Shown and Types.Turns[Item.type] and #List == 1 then
            local Low, High = Geometry:WorldBox(Item, Hold.Ghosts[1])
            Item.x, Item.y, Item.z =
                Item.x * 2 - (Low[1] + High[1]) / 2,
                Item.y * 2 - (Low[2] + High[2]) / 2,
                Item.z * 2 - (Low[3] + High[3]) / 2
            Item.rx, Item.ry, Item.rz = 0, 0, Hold.Turned
        elseif Hold.Leaned then
            Item.rx, Item.ry, Item.rz = Hold.Leaned[1], Hold.Leaned[2], Hold.Leaned[3]
        end

        if Hold.Ghosts[Index] then
            Scene:PoseGhost(Hold.Ghosts[Index], Item)
        end
    end

    Hold.Items = List
end

---@return table
function _MTAX:Box()
    local Hold = self.Now
    Hold.Place = { 0, 0, 0 }
    local Low, High = self:WholeBox(Hold)
    local Wide, Deep, Height = High[1] - Low[1], High[2] - Low[2], High[3] - Low[3]
    return {
        Wide = { math.max(0.1, Wide / 2), math.max(0.1, Deep / 2) },
        Height = math.max(0.1, Height),
        Radius = math.max(0.5, Geometry:Length({ Wide, Deep, Height }) / 2),
    }
end

---@return boolean
function _MTAX:IsMark()
    return #self.Now.Templates == 1 and not BOXED[self.Now.Templates[1].type]
end

---@param Target table
function _MTAX:Put(Target)
    local Hold = self.Now
    local Base = Target.Place or Target.Middle
    Hold.Leaned, Hold.Shown, Hold.Place = nil, false, { Base[1], Base[2], Base[3] }
    if Target.Normal then
        Hold.Place = self:FollowSurface(Hold, { Hit = { place = Target.Place, normal = Target.Normal } })
    end

    if not Hold.Leaned and (#Hold.Templates > 1 or BOXED[Hold.Templates[1].type]) then
        local Low, High = self:WholeBox(Hold)
        local Rise = Base[3] - (Target.Middle and (Low[3] + High[3]) / 2 or self:BoxOf(Hold)[3])
        if Target.Middle and Target.Floor then
            Rise = math.max(Rise, Target.Floor - Low[3])
        end

        Hold.Place = {
            Hold.Place[1] + Base[1] - (Low[1] + High[1]) / 2,
            Hold.Place[2] + Base[2] - (Low[2] + High[2]) / 2,
            Hold.Place[3] + Rise,
        }
    end

    self:Show(Hold)
end

---@param Pointer table
---@param Lift number
---@param Milliseconds number
function _MTAX:Update(Pointer, Lift, Milliseconds)
    local Hold = self.Now
    Hold.Place = Hold.Place or Camera:Place()
    Hold.Leaned = nil
    if Pointer.Inside then
        if Lift ~= 0 then
            Hold.Lift = Hold.Lift + Lift * LIFT_SPEED * (getKeyState("lshift") and 5 or 1) * Milliseconds / 1000
        end

        local Place = Hold.Surface and self:FollowSurface(Hold, Pointer)
            or Geometry:Along(Pointer.From, Pointer.Way, Hold.Distance)

        if Gizmo.Tool.snap ~= (getKeyState("lctrl") or getKeyState("rctrl")) then
            Place = { self:Snapped(Place[1]), self:Snapped(Place[2]), Place[3] }
        end

        Hold.Place = { Place[1], Place[2], Place[3] + Hold.Lift }
        Hold.Shown = false
    else
        local Ahead = { Camera:Direction() }
        Hold.Place = Geometry:Along(Camera:Place(), Ahead, Hold.Radius * 2.6 + 1.5)
        Hold.Shown = true
        Hold.Turned = (Hold.Turned + Milliseconds * SHOW_SPEED) % 360
    end

    self:Show(Hold)
end

---@param Again? boolean
---@param Options? table
---@return boolean
function _MTAX:Drop(Again, Options)
    local Hold = self.Now
    if not Hold.Items or Hold.Shown then
        return false
    end

    local Operations = Options and Options.First or {}
    for _, Item in ipairs(Hold.Items) do
        Item.interior, Item.dimension = getElementInterior(localPlayer), getElementDimension(localPlayer)
        Operations[#Operations + 1] = { op = "create", item = Item }
    end

    if Again or Hold.Keep then
        Scene:Send(Operations)
        return true
    end

    self.Now = nil
    local Ghosts = {}
    for _, Ghost in pairs(Hold.Ghosts) do
        Ghosts[#Ghosts + 1] = Ghost
    end

    Scene:Send(Operations, {
        Ghosts = Ghosts,
        Choose = true,
        After = Options and Options.After,
        Merge = Options and Options.Merge,
    })
    return true
end

Placing = _MTAX:New()

Placing:Init()
