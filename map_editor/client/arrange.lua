---@alias Element userdata

local COPY_LIMIT = 1000
local DROP_RANGE = 1000
local COPY_ABOVE, SCATTER_ABOVE = 3, 40
local REVIEW_LIMIT = 200
local CLEAR_LIMIT = 2000
local WIDE_REMOVAL = 20
local CROWD_CELL, CROWD_LIMIT = 100, 600

local _MTAX = {}

_MTAX.__index = _MTAX

function _MTAX:New()
    local Instance = setmetatable({}, self)
    return Instance
end

function _MTAX:Init()

end

---@return table
function _MTAX:Movable()
    local List = {}
    for _, Subject in ipairs(Scene:ChosenItems()) do
        if not Subject.item.locked and Subject.item.type ~= "removal" then
            List[#List + 1] = Subject
        end
    end

    return List
end

---@param Subject table
---@return table
function _MTAX:BoxOf(Subject)
    local Low, High = Geometry:WorldBox(Subject.item, Subject.element)
    return { Low = Low, High = High }
end

---@param Changed table
---@return boolean
function _MTAX:Commit(Changed)
    local Operations = {}
    for _, Entry in ipairs(Changed) do
        local Fields = {}
        for _, Key in ipairs(Types.TransformKeys) do
            Fields[Key] = Entry.item[Key]
        end

        Operations[#Operations + 1] = { op = "update", id = Entry.subject.id, fields = Fields }
        Scene:SetLive(Entry.subject, Entry.item)
    end

    Scene:Send(Operations)
    return #Operations > 0
end

---@param Subject table
---@param X number
---@param Y number
---@param Z number
---@return table
function _MTAX:Shifted(Subject, X, Y, Z)
    local Item = Types:Copy(Subject.item)
    Item.x, Item.y, Item.z = Item.x + X, Item.y + Y, Item.z + Z
    return { subject = Subject, item = Item }
end

---@param Subject table
---@param Axis string
---@param Amount number
---@return table
function _MTAX:ShiftAlong(Subject, Axis, Amount)
    return self:Shifted(Subject, Axis == 1 and Amount or 0, Axis == 2 and Amount or 0, Axis == 3 and Amount or 0)
end

---@param Box table
---@param Axis string
---@param Side string
---@return number
function _MTAX:EdgeOf(Box, Axis, Side)
    if Side == "low" then
        return Box.Low[Axis]
    end

    if Side == "high" then
        return Box.High[Axis]
    end

    return (Box.Low[Axis] + Box.High[Axis]) / 2
end

---@param Axis string
---@param Side string
---@param ToGroup? boolean
---@return boolean
---@return string|nil
function _MTAX:Align(Axis, Side, ToGroup)
    local Subjects = self:Movable()
    if #Subjects < 2 then
        return false, Language.Text.ChooseTwo
    end

    local Target
    if ToGroup then
        local Whole = { Low = { math.huge, math.huge, math.huge }, High = { -math.huge, -math.huge, -math.huge } }
        for _, Subject in ipairs(Subjects) do
            local Box = self:BoxOf(Subject)
            Whole.Low[Axis], Whole.High[Axis] =
                math.min(Whole.Low[Axis], Box.Low[Axis]), math.max(Whole.High[Axis], Box.High[Axis])
        end

        Target = self:EdgeOf(Whole, Axis, Side)
    else
        Target = self:EdgeOf(self:BoxOf(Subjects[#Subjects]), Axis, Side)
    end

    local Changed = {}
    for Index, Subject in ipairs(Subjects) do
        if ToGroup or Index < #Subjects then
            local Edge = self:EdgeOf(self:BoxOf(Subject), Axis, Side)
            Changed[#Changed + 1] = self:ShiftAlong(Subject, Axis, Target - Edge)
        end
    end

    return self:Commit(Changed)
end

---@param Axis string
---@param Gap? boolean
---@return boolean
---@return string|nil
function _MTAX:Spread(Axis, Gap)
    local Subjects = self:Movable()
    if #Subjects < (Gap and 2 or 3) then
        return false, Gap and Language.Text.ChooseTwo or Language.Text.ChooseThree
    end

    local Rows, Filled = {}, 0
    for Index, Subject in ipairs(Subjects) do
        Rows[Index] = { Subject = Subject, Box = self:BoxOf(Subject) }
        Filled = Filled + Rows[Index].Box.High[Axis] - Rows[Index].Box.Low[Axis]
    end

    table.sort(Rows, function(A, B)
        return self:EdgeOf(A.Box, Axis, "middle") < self:EdgeOf(B.Box, Axis, "middle")
    end)

    local Space = Gap or (Rows[#Rows].Box.High[Axis] - Rows[1].Box.Low[Axis] - Filled) / (#Rows - 1)
    local At, Changed = Rows[1].Box.Low[Axis], {}
    for Index, Row in ipairs(Rows) do
        Changed[Index] = self:ShiftAlong(Row.Subject, Axis, At - Row.Box.Low[Axis])
        At = At + Row.Box.High[Axis] - Row.Box.Low[Axis] + Space
    end

    return self:Commit(Changed)
end

---@param Axis string
---@param Side string
---@return boolean
---@return string|nil
function _MTAX:Against(Axis, Side)
    local Subjects = self:Movable()
    if #Subjects < 2 then
        return false, Language.Text.ChooseStill
    end

    local Last, Changed = self:BoxOf(Subjects[#Subjects]), {}
    for Index = 1, #Subjects - 1 do
        local Box = self:BoxOf(Subjects[Index])
        local Amount = Side == "high" and Last.High[Axis] - Box.Low[Axis] or Last.Low[Axis] - Box.High[Axis]
        Changed[Index] = self:ShiftAlong(Subjects[Index], Axis, Amount)
    end

    return self:Commit(Changed)
end

---@param What string
---@return boolean
---@return string|nil
function _MTAX:Match(What)
    local Subjects = self:Movable()
    if #Subjects < 2 then
        return false, Language.Text.ChooseExample
    end

    local Last, Changed = Subjects[#Subjects].item, {}
    for Index = 1, #Subjects - 1 do
        local Item = Types:Copy(Subjects[Index].item)
        if What == "place" then
            Item.x, Item.y, Item.z = Last.x, Last.y, Last.z
        elseif What == "turn" then
            Item.rx, Item.ry, Item.rz = Last.rx, Last.ry, Last.rz
        else
            Item.sx, Item.sy, Item.sz = Last.sx, Last.sy, Last.sz
        end

        Changed[Index] = { subject = Subjects[Index], item = Item }
    end

    return self:Commit(Changed)
end

---@param What string
---@return boolean
---@return string|nil
function _MTAX:Reset(What)
    local Changed = {}
    for _, Subject in ipairs(self:Movable()) do
        local Item = Types:Copy(Subject.item)
        if What == "turn" then
            Item.rx, Item.ry, Item.rz = 0, 0, 0
        elseif What == "level" then
            Item.rx, Item.ry = 0, 0
        else
            Item.sx, Item.sy, Item.sz = 1, 1, 1
        end

        if What ~= "size" or Item.type == "object" then
            Changed[#Changed + 1] = { subject = Subject, item = Item }
        end
    end

    return self:Commit(Changed)
end

---@param Item table
---@param Element? Element
---@param Above number
---@return number|nil
function _MTAX:GroundUnder(Item, Element, Above)
    local Low, High = Geometry:WorldBox(Item, Element)
    local X, Y = (Low[1] + High[1]) / 2, (Low[2] + High[2]) / 2
    local Start = Above and High[3] + Above or Low[3] + 0.3
    local Hit = Scene:Cast({ X, Y, Start }, { 0, 0, -1 }, Element)
    if not Hit or Start - Hit.place[3] > DROP_RANGE then
        return nil
    end

    return Hit.place[3] - Low[3]
end

---@return boolean
---@return string|nil
function _MTAX:Drop()
    local Changed, Missing = {}, 0
    for _, Subject in ipairs(self:Movable()) do
        local Amount = self:GroundUnder(Subject.item, Subject.element)
        if Amount then
            Changed[#Changed + 1] = self:Shifted(Subject, 0, 0, Amount)
        else
            Missing = Missing + 1
        end
    end

    if #Changed == 0 then
        return false, Language.Text.NoGroundBelow
    end

    self:Commit(Changed)
    return true, Missing > 0 and Language.Text.StayedInPlace:format(Missing) or nil
end

---@return table
function _MTAX:Templates()
    local List = {}
    for _, Subject in ipairs(Scene.Chosen) do
        if Subject.item.type ~= "removal" then
            List[#List + 1] = Types:Copy(Subject.item)
        end
    end

    return List
end

---@param Item table
---@param Middle table
---@param Degrees number
---@param Offset table
---@return table
function _MTAX:SpunCopy(Item, Middle, Degrees, Offset)
    local Copy = Types:Copy(Item)
    local Axis = { 0, 0, 1 }
    local Place = Geometry:Spin({ Item.x - Middle[1], Item.y - Middle[2], Item.z - Middle[3] }, Axis, Degrees)
    Copy.x, Copy.y, Copy.z =
        Middle[1] + Place[1] + Offset[1], Middle[2] + Place[2] + Offset[2], Middle[3] + Place[3] + Offset[3]
    if Types.Turns[Item.type] and Degrees % 360 ~= 0 then
        local Right, Front, Up = Geometry:ItemAxes(Item)
        Copy.rx, Copy.ry, Copy.rz = Geometry:AnglesOf(
            Item.type, Geometry:Spin(Right, Axis, Degrees), Geometry:Spin(Front, Axis, Degrees),
            Geometry:Spin(Up, Axis, Degrees)
        )
    end

    return Copy
end

---@param Copies table
---@param Above number
---@return boolean
---@return string|nil
function _MTAX:SendCopies(Copies, Above)
    if #Copies == 0 then
        return false, Language.Text.NothingToCopy
    end

    if #Copies > COPY_LIMIT then
        return false, Language.Text.TooManyCopies:format(#Copies, COPY_LIMIT)
    end

    local Operations = {}
    for Index, Copy in ipairs(Copies) do
        if Above then
            local Amount = self:GroundUnder(Copy, nil, Above)
            if Amount then
                Copy.z = Copy.z + Amount
            end
        end

        Copy.locked = false
        Operations[Index] = { op = "create", item = Copy }
    end

    Scene:Send(Operations, { Choose = true })
    return true, Language.Text.CopiesMade:format(#Copies)
end

---@param Data table
---@return boolean
---@return string|nil
function _MTAX:Row(Data)
    local List, Copies = self:Templates(), {}
    local Lead = Scene:Leading()
    if #List == 0 then
        return false, Language.Text.ChooseRepeat
    end

    local Axes = Data.own and { Geometry:ItemAxes(Lead.item) } or { { 1, 0, 0 }, { 0, 1, 0 }, { 0, 0, 1 } }
    local function Add(X, Y, Z)
        for _, Item in ipairs(List) do
            local Place = Geometry:Along(
                Geometry:Along(Geometry:Along({ Item.x, Item.y, Item.z }, Axes[1], X), Axes[2], Y), Axes[3], Z
            )

            local Copy = Types:Copy(Item)
            Copy.x, Copy.y, Copy.z = Place[1], Place[2], Place[3]
            Copies[#Copies + 1] = Copy
        end
    end

    local Total = Data.countX * Data.countY * Data.countZ * #List
    if Total > COPY_LIMIT + #List then
        return false, Language.Text.TooManyCopies:format(Total, COPY_LIMIT)
    end

    for Z = 0, Data.countZ - 1 do
        for Y = 0, Data.countY - 1 do
            for X = 0, Data.countX - 1 do
                if X + Y + Z > 0 then
                    Add(X * Data.stepX, Y * Data.stepY, Z * Data.stepZ)
                end
            end
        end
    end

    return self:SendCopies(Copies, Data.onGround and COPY_ABOVE)
end

---@param Data table
---@return boolean
---@return string|nil
function _MTAX:Circle(Data)
    local List, Copies = self:Templates(), {}
    if #List == 0 then
        return false, Language.Text.ChooseRepeat
    end

    local Total = (Data.count - 1) * #List
    if Total > COPY_LIMIT then
        return false, Language.Text.TooManyCopies:format(Total, COPY_LIMIT)
    end

    local Lead = Scene:Leading().item
    local Middle = { Lead.x, Lead.y + Data.radius, Lead.z }
    for Index = 1, Data.count - 1 do
        local Degrees = Data.sweep / (Data.sweep % 360 == 0 and Data.count or math.max(1, Data.count - 1)) * Index
        for _, Item in ipairs(List) do
            local Copy = self:SpunCopy(Item, Middle, Degrees, { 0, 0, Data.rise * Index })
            if not Data.face then
                Copy.rx, Copy.ry, Copy.rz = Item.rx, Item.ry, Item.rz
            end

            Copies[#Copies + 1] = Copy
        end
    end

    return self:SendCopies(Copies, Data.onGround and COPY_ABOVE)
end

---@param Data table
---@return boolean
---@return string|nil
function _MTAX:Scatter(Data)
    local List, Copies = self:Templates(), {}
    if #List == 0 then
        return false, Language.Text.ChooseScatter
    end

    local Lead = Scene:Leading().item
    for _ = 1, Data.count do
        local Item = List[math.random(#List)]
        local Angle, Distance = math.random() * 2 * math.pi, math.sqrt(math.random()) * Data.radius
        local Degrees = Data.spin and math.random() * 360 or 0
        local Copy = self:SpunCopy(Item, { Item.x, Item.y, Item.z }, Degrees, { 0, 0, 0 })
        Copy.x, Copy.y = Lead.x + math.cos(Angle) * Distance, Lead.y + math.sin(Angle) * Distance
        if Item.type == "object" then
            local Scale = Data.scaleMin + math.random() * (Data.scaleMax - Data.scaleMin)
            Copy.sx, Copy.sy, Copy.sz = Copy.sx * Scale, Copy.sy * Scale, Copy.sz * Scale
        end

        Copies[#Copies + 1] = Copy
    end

    return self:SendCopies(Copies, SCATTER_ABOVE)
end

---@param Place table
---@param Radius number
---@param OnlyModel? number
---@return number
function _MTAX:ClearArea(Place, Radius, OnlyModel)
    local Known, Operations = {}, {}
    for _, Item in pairs(Scene.List) do
        if Item.type == "removal" then
            Known[("%d:%.1f:%.1f:%.1f"):format(Item.model, Item.x, Item.y, Item.z)] = true
        end
    end

    for _, Prop in ipairs(getWorldPropsWithinRange(Place[1], Place[2], Place[3], Radius) or {}) do
        local Model = math.floor(Prop.model)
        local Key = ("%d:%.1f:%.1f:%.1f"):format(Model, Prop.x, Prop.y, Prop.z)
        if not Known[Key] and (not OnlyModel or OnlyModel == Model) and #Operations < CLEAR_LIMIT then
            Known[Key] = true
            Operations[#Operations + 1] = {
                op = "create",
                item = Scene:RemovalOf({
                    model = Model,
                    x = Prop.x,
                    y = Prop.y,
                    z = Prop.z,
                    rx = Prop.rx,
                    ry = Prop.ry,
                    rz = Prop.rz,
                }),
            }
        end
    end

    Scene:Send(Operations)
    return #Operations
end

---@param Item table
---@return string
function _MTAX:Describe(Item)
    return Item.name ~= "" and Item.name or Scene:ItemLabel(Item)
end

--- Two items with the same key are copies of each other in the same place
---@param Item table
---@return string
function _MTAX:DoubleKey(Item)
    local Parts = {
        ("%s:%d:%d:%d"):format(Item.type, Item.model or 0, Item.interior, Item.dimension),
        ("%.2f:%.2f:%.2f"):format(Item.x, Item.y, Item.z),
        ("%.1f:%.1f:%.1f"):format(Item.rx, Item.ry, Item.rz),
        ("%.2f:%.2f:%.2f"):format(Item.sx, Item.sy, Item.sz),
    }

    for _, Point in ipairs(Item.points or {}) do
        Parts[#Parts + 1] = ("%.2f:%.2f:%.2f"):format(Point[1], Point[2], Point[3])
    end

    local Extras = {}
    for Key, Value in pairs(Item.attributes) do
        Extras[#Extras + 1] = ("%s=%q"):format(Key, tostring(Value))
    end

    table.sort(Extras)
    return table.concat(Parts, "|") .. "|" .. table.concat(Extras, "|")
end

---@return table
function _MTAX:Review()
    local Issues, Places, Crowds, Total = {}, {}, {}, 0
    local function Add(Kind, Item, Text)
        Total = Total + 1
        if #Issues < REVIEW_LIMIT then
            Issues[#Issues + 1] = { kind = Kind, id = Item.id, name = self:Describe(Item), text = Text }
        end
    end

    local Ids = {}
    for Id in pairs(Scene.List) do
        Ids[#Ids + 1] = Id
    end

    table.sort(Ids)
    for _, Id in ipairs(Ids) do
        local Item = Scene.List[Id]
        if Item.type == "removal" then
            if Item.radius > WIDE_REMOVAL then
                Add("wide", Item, Language.Text.WideRemoval:format(Item.radius))
            end
        else
            local Key = self:DoubleKey(Item)
            if Places[Key] then
                Add("double", Item, Language.Text.Double)
            end

            Places[Key] = true

            if Item.z < -100 then
                Add("deep", Item, Language.Text.TooDeep:format(Item.z))
            end

            if Item.type == "object" and math.max(Item.sx, Item.sy, Item.sz) > 50 then
                Add("huge", Item, Language.Text.TooBig)
            end

            if Item.type == "object" then
                local Cell = math.floor(Item.x / CROWD_CELL) .. ":" .. math.floor(Item.y / CROWD_CELL)
                Crowds[Cell] = (Crowds[Cell] or 0) + 1
                if Crowds[Cell] == CROWD_LIMIT then
                    Add("crowd", Item, Language.Text.Crowded:format(CROWD_LIMIT))
                end
            end
        end
    end

    return { issues = Issues, total = Total }
end

---@return number
function _MTAX:Doubles()
    local Ids, Places = {}, {}
    local Operations = {}
    for Id in pairs(Scene.List) do
        Ids[#Ids + 1] = Id
    end

    table.sort(Ids)
    for _, Id in ipairs(Ids) do
        local Item = Scene.List[Id]
        if Item.type ~= "removal" then
            local Key = self:DoubleKey(Item)
            if Places[Key] then
                Operations[#Operations + 1] = { op = "delete", id = Id }
            end

            Places[Key] = true
        end
    end

    Scene:Send(Operations)
    return #Operations
end

Arrange = _MTAX:New()

Arrange:Init()
