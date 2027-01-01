---@alias Element userdata

local CLOSE_RANGE, CLOSE_EDGE = 250, 0.5
local STEP_MIN = 0.05
local STILL = 0.001
local SAME_SPOT = 0.05
local STEPS_LIMIT = 500
local UPRIGHT = 0.7
local STAYED, TURNED = 0.5, 0.02

local _MTAX = {}

_MTAX.__index = _MTAX

function _MTAX:New()
    local Instance = setmetatable({}, self)
    return Instance
end

function _MTAX:Init()
    self:Reset()
end

function _MTAX:Reset()
    self.Trail = { Ids = {} }
    self.Fresh, self.Pending, self.Wanted, self.Home = nil, nil, nil, nil
end

---@param A table
---@param B table
---@param Times? number
---@return table
function _MTAX:Plus(A, B, Times)
    return { A[1] + B[1] * (Times or 1), A[2] + B[2] * (Times or 1), A[3] + B[3] * (Times or 1) }
end

---@param Item table
---@return table
function _MTAX:PlaceOf(Item)
    return { Item.x, Item.y, Item.z }
end

---@param Item table
---@return boolean
function _MTAX:IsHere(Item)
    return Item.interior == getElementInterior(localPlayer)
        and (Item.dimension == getElementDimension(localPlayer) or Item.dimension == -1)
end

---@param Item table
---@return boolean
function _MTAX:IsClose(Item)
    local Middle = Geometry:ItemMiddle(Item)
    local X, _, Depth = getScreenFromWorldPosition(Middle[1], Middle[2], Middle[3], CLOSE_EDGE)
    return self:IsHere(Item) and X and Depth < CLOSE_RANGE
end

---@param Place table
---@return boolean
function _MTAX:IsSeen(Place)
    local X, Y = getScreenFromWorldPosition(Place[1], Place[2], Place[3])
    local Width, Height, View = Camera:Screen()
    View = Input.View
    return X and X >= View.left * Width and X <= View.right * Width and Y >= View.top * Height
        and Y <= View.bottom * Height
end

---@param List table
---@return number
function _MTAX:SideStep(List)
    local Right = Camera:Axes()
    local Best, Step = -1, nil
    local function Try(Axis, Size)
        local Facing = Geometry:Dot(Axis, Right)
        if math.abs(Axis[3]) > UPRIGHT or math.abs(Facing) <= Best then
            return
        end

        Best, Step = math.abs(Facing), self:Plus({ 0, 0, 0 }, Axis, (Facing < 0 and -1 or 1) * math.max(STEP_MIN, Size))
    end

    if #List == 1 then
        local Axes, Sizes = { Geometry:ItemAxes(List[1]) }, { Geometry:ItemSize(List[1]) }
        for Axis = 1, 3 do
            Try(Axes[Axis], Sizes[Axis])
        end
    else
        local Low, High = Geometry:ItemsBox(List)
        Try({ 1, 0, 0 }, High[1] - Low[1])
        Try({ 0, 1, 0 }, High[2] - Low[2])
    end

    return Step
end

---@return boolean
function _MTAX:IsTrail()
    if #self.Trail.Ids == 0 or #self.Trail.Ids ~= #Scene.Chosen then
        return false
    end

    for _, Id in ipairs(self.Trail.Ids) do
        if not Scene:IsChosen("i" .. Id) then
            return false
        end
    end

    return true
end

---@param Now number
---@return number|nil
function _MTAX:StepSince(Now)
    local Step = self.Trail.From and Geometry:Minus(Now, self.Trail.From)
    return Step and Geometry:Length(Step) > STILL and Step or nil
end

---@param Lead table
---@param From table
---@param Step number
---@return table
function _MTAX:FreeSpot(Lead, From, Step)
    local Taken = {}
    for _, Item in pairs(Scene.List) do
        if Item.type == Lead.type and Item.model == Lead.model then
            Taken[#Taken + 1] = self:PlaceOf(Item)
        end
    end

    local Place = From
    for _ = 1, STEPS_LIMIT do
        Place = self:Plus(Place, Step)
        local Free = true
        for _, Other in ipairs(Taken) do
            Free = Free and Geometry:Length(Geometry:Minus(Other, Place)) > SAME_SPOT
        end

        if Free then
            break
        end
    end

    return Place
end

---@param List table
---@param Offset table
---@param After? table
function _MTAX:Create(List, Offset, After)
    local Operations = {}
    for Index, Item in ipairs(List) do
        local Copy = Types:Copy(Item)
        Copy.x, Copy.y, Copy.z, Copy.locked = Copy.x + Offset[1], Copy.y + Offset[2], Copy.z + Offset[3], false
        Operations[Index] = { op = "create", item = Copy }
    end

    Gizmo.Tool.mode = "move"
    Scene:Send(Operations, { Choose = true, After = After })
end

---@param List table
---@param From table
---@param Step number
---@param Pasted boolean
---@param After? table
function _MTAX:Beside(List, From, Step, Pasted, After)
    local Lead = List[#List]
    if not Step then
        Step = self:SideStep(List)
        local Middle = self:Plus(Geometry:ItemMiddle(Lead), Geometry:Minus(From, self:PlaceOf(Lead)))
        if not self:IsSeen(self:Plus(Middle, Step)) and self:IsSeen(self:Plus(Middle, Step, -1)) then
            Step = self:Plus({ 0, 0, 0 }, Step, -1)
        end
    end

    local Place = self:FreeSpot(Lead, From, Step)
    self:Create(List, Geometry:Minus(Place, self:PlaceOf(Lead)), function(Ids)
        self.Trail = { Ids = Ids, From = self:Plus(Place, Step, -1), Pasted = Pasted }
        if After then
            After(Ids)
        end
    end)
end

---@param Ignored? Element
---@return table
function _MTAX:SightOf(Ignored)
    local Width, Height = Camera:Screen()
    local Focal, View = Camera:Focal(), Input.View
    local Open = {
        left = (View.left - 0.5) * Width / Focal,
        right = (View.right - 0.5) * Width / Focal,
        top = (0.5 - View.top) * Height / Focal,
        bottom = (0.5 - View.bottom) * Height / Focal,
    }

    local Right, Up, Ahead = Camera:Axes()
    local Way = self:Plus(self:Plus(Ahead, Right, (Open.left + Open.right) / 2), Up, (Open.top + Open.bottom) / 2)
    return { From = Camera:Goal(), Way = Geometry:Normalize(Way), View = Open, Ignored = Ignored }
end

---@param Ignored? Element
---@return table
---@return table
function _MTAX:Choose(Ignored)
    local Sight = self:SightOf(Ignored)
    if self.Home and Geometry:Length(Geometry:Minus(Sight.From, self.Home.Moved)) < SAME_SPOT then
        Sight.From, Sight.Last = self.Home.From, self.Home.Moved
    end

    local Target = Placing:IsMark() and Spot:Mark(Sight) or Spot:Find(Placing:Box(), Sight)
    self.Home = { From = Sight.From, Moved = Target.Eye }
    Camera:Go(Target.Eye)
    return Target, Sight.Way
end

---@param List table
---@param Options? table
---@return boolean|nil
function _MTAX:PlaceAhead(List, Options)
    if not Placing:Begin(List) then
        return false
    end

    local Known = Geometry:IsSizeKnown(List[1], Placing.Now.Ghosts[1])
    local Target, Way = self:Choose(Options.Ignored)
    Options.Target, Options.Guess = Target, not Known and { From = Target.Eye, Way = Way } or nil
    Placing:Put(Options.Target)
    Gizmo.Tool.mode = "move"
    return Placing:Drop(false, Options)
end

---@return boolean
function _MTAX:Duplicate()
    local List = Arrange:Templates()
    if #List == 0 then
        return false
    end

    local Now = self:PlaceOf(List[#List])
    self:Beside(List, Now, self:IsTrail() and self:StepSince(Now) or nil, false)
    return true
end

---@param List table
---@param Back boolean
function _MTAX:Paste(List, Back)
    local Lead = List[#List]
    local Last = self.Trail.Pasted and self:IsTrail() and Scene.List[self.Trail.Ids[#self.Trail.Ids]]
    if Last and self:IsClose(Last) then
        return self:Beside(List, self:PlaceOf(Last), self:StepSince(self:PlaceOf(Last)), true)
    end

    if self:IsClose(Lead) then
        if Back then
            return self:Create(List, { 0, 0, 0 })
        end

        return self:Beside(List, self:PlaceOf(Lead), nil, true)
    end

    self:PlaceAhead(List, {
        After = function(Ids)
            self.Trail = { Ids = Ids, Pasted = true }
        end,
    })
end

---@return boolean
function _MTAX:IsFresh()
    return self.Fresh ~= nil and Scene.List[self.Fresh.Id] == self.Fresh.Row and not Scene.Live[self.Fresh.Id]
        and #Scene.Chosen == 1 and Scene:IsChosen("i" .. self.Fresh.Id) ~= nil
end

---@param A table
---@param B table
---@return boolean
function _MTAX:IsSame(A, B)
    if A.type ~= B.type or A.model ~= B.model or A.sx ~= B.sx then
        return false
    end

    for Key, Value in pairs(A.attributes) do
        if B.attributes[Key] ~= Value then
            return false
        end
    end

    return true
end

function _MTAX:LetNext()
    self.Pending = nil
    local Another = self.Wanted
    self.Wanted = nil
    if Another then
        self:Place(table.unpack(Another, 1, 2))
    end
end

---@param Template table
---@param Passing boolean
---@return boolean
function _MTAX:Place(Template, Passing)
    if self.Pending then
        self.Wanted = { Template, Passing }
        return true
    end

    local Options = {}
    local function Arrived(Ids)
        self.Fresh = Ids[1] and {
            Id = Ids[1],
            Row = Scene.List[Ids[1]],
            Template = Template,
            Guess = Options.Guess,
            Target = Options.Target,
        } or nil

        self:LetNext()
    end

    if self:IsFresh() and self:IsSame(self.Fresh.Template, Template) then
        self.Pending = true
        local List = { Types:Copy(self.Fresh.Row) }
        self:Beside(
            List, self:PlaceOf(self.Fresh.Row),
            self:IsTrail() and self:StepSince(self:PlaceOf(self.Fresh.Row)) or nil, false, Arrived
        )
        return true
    end

    local Old = self:IsFresh() and self.Fresh.Id
    self.Pending = true
    Options.First = Old and { { op = "delete", id = Old } } or nil
    Options.Ignored = Old and Scene:Element(Old) or nil
    Options.After, Options.Merge = Arrived, Passing == true
    local Ok = self:PlaceAhead({ Template }, Options)
    if not Ok then
        self.Pending = nil
    end

    return Ok
end

function _MTAX:Settle()
    if not self.Fresh or not self.Fresh.Guess or self.Pending or Placing.Now then
        return
    end

    local Row, Element, Guess = self.Fresh.Row, Scene:Element(self.Fresh.Id), self.Fresh.Guess
    if not self:IsFresh() then
        self.Fresh.Guess = nil
        return
    end

    if not Geometry:IsSizeKnown(Row, Element) then
        return
    end

    self.Fresh.Guess = nil
    if not Placing:Begin({ Types:Copy(Row) }) then
        return
    end

    local Stayed = Geometry:Length(Geometry:Minus(Camera:Goal(), Guess.From)) < STAYED
        and Geometry:Length(Geometry:Minus(self:SightOf().Way, Guess.Way)) < TURNED

    if Stayed then
        self.Fresh.Target = self:Choose(Element)
    end

    Placing:Put(self.Fresh.Target)
    local Item = Placing.Now.Items[1]
    Placing:Cancel()
    self.Pending = true
    local Fields = { x = Item.x, y = Item.y, z = Item.z, rx = Item.rx, ry = Item.ry, rz = Item.rz }
    Scene:Send({ { op = "update", id = self.Fresh.Id, fields = Fields } }, {
        Merge = true,
        After = function()
            if self.Fresh then
                self.Fresh.Row = Scene.List[self.Fresh.Id]
            end

            self:LetNext()
        end,
    })
end

Adding = _MTAX:New()

Adding:Init()
