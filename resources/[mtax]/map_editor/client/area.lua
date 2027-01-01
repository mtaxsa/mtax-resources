---@alias Element userdata

local RANGE = 400
local PROPS_FULL = 4096
local RANGE_MIN = 40
local WORLD_LIMIT = 500
local SMALLEST = 8
local COVER = 0.5
local REACH_ERROR = 0.35
local SAME_PLACE = 0.05
local ANY_INTERIOR = 13
local MEASURED_PER_STEP, SEEN_PER_STEP = 60, 40
local EDGE = 1

local _MTAX = {}

_MTAX.__index = _MTAX

function _MTAX:New()
    local Instance = setmetatable({}, self)
    return Instance
end

function _MTAX:Init()
    self.Now = nil
end

---@param X number
---@param Y number
---@return boolean
function _MTAX:IsInside(X, Y)
    local Now = self.Now
    return X >= Now.Low[1] and X <= Now.High[1] and Y >= Now.Low[2] and Y <= Now.High[2]
end

---@return table
function _MTAX:OwnEntries()
    local List = {}
    local Interior, Dimension = getElementInterior(localPlayer), getElementDimension(localPlayer)
    for Id in pairs(Scene.List) do
        local Item = Scene:ItemOf(Id)
        if Item.type ~= "removal" and not Scene.Hidden[Id] and not Item.locked
            and FarView:IsHere(Item, Interior, Dimension)
            and getScreenFromWorldPosition(Item.x, Item.y, Item.z, EDGE)
        then
            local Middle = Scene:IsMarked(Item) and { Item.x, Item.y, Item.z }
                or Geometry:ItemMiddle(Item, Scene.Elements[Id])

            local X, Y, Depth = getScreenFromWorldPosition(Middle[1], Middle[2], Middle[3])
            if X then
                List[#List + 1] = { Id = Id, X = X, Y = Y, Depth = Depth }
            end
        end
    end

    return List
end

---@return table
function _MTAX:PropsAhead()
    local Reach = RANGE
    while true do
        local Middle = Geometry:Along(Camera:Place(), { Camera:Direction() }, Reach / 2)
        local Props = getWorldPropsWithinRange(Middle[1], Middle[2], Middle[3], Reach / 2) or {}
        if #Props < PROPS_FULL or Reach <= RANGE_MIN then
            return Props
        end

        Reach = Reach / 2
    end
end

---@param Unit number
---@return table
function _MTAX:WorldEntries(Unit)
    local List, Focal, Interior = {}, Camera:Focal(), getElementInterior(localPlayer)
    for _, Prop in ipairs(self:PropsAhead()) do
        if (Prop.interior == Interior or Prop.interior == ANY_INTERIOR) and Bare:IsShown(math.floor(Prop.model)) then
            local X, Y, Depth = getScreenFromWorldPosition(Prop.x, Prop.y, Prop.z, EDGE)
            local Size = X and Prop.radius * 2 * Focal / Depth
            if X and Size >= SMALLEST * Unit then
                List[#List + 1] = { Prop = Prop, X = X, Y = Y, Depth = Depth, Size = Size }
            end
        end
    end

    return List
end

---@param X number
---@param Y number
---@param Mode? number
---@param Unit number
function _MTAX:Begin(X, Y, Mode, Unit)
    self.Now = {
        X = X,
        Y = Y,
        Low = { X, Y },
        High = { X, Y },
        Mode = Mode,
        Unit = Unit,
        Own = self:OwnEntries(),
        World = Gizmo.Tool.onlyMap and {} or self:WorldEntries(Unit),
        Found = {},
    }
end

---@param Entry table
function _MTAX:Measure(Entry)
    local Prop = Entry.Prop
    Entry.Subject = Scene:WorldSubject(Prop.model, 0, Prop.x, Prop.y, Prop.z, Prop.rx, Prop.ry, Prop.rz)
    local Item = Entry.Subject.item
    local Half = Prop.radius * 0.577
    Entry.Bounds = Geometry:ModelBounds(Item.model) or { -Half, -Half, -Half, Half, Half, Half }

    local Low, High = { math.huge, math.huge }, { -math.huge, -math.huge }
    for _, Corner in ipairs(Geometry:CornersOf(Item, Entry.Bounds)) do
        local X, Y = getScreenFromWorldPosition(Corner[1], Corner[2], Corner[3], 10)
        if not X then
            Entry.Dropped = true
            return
        end

        Low[1], Low[2], High[1], High[2] =
            math.min(Low[1], X), math.min(Low[2], Y), math.max(High[1], X), math.max(High[2], Y)
    end

    Entry.Low, Entry.High = Low, High
    Entry.Dropped = math.max(High[1] - Low[1], High[2] - Low[2]) < SMALLEST * self.Now.Unit
end

---@param Entry table
---@return boolean
function _MTAX:Covered(Entry)
    local Now, Share = self.Now, 1
    for Axis = 1, 2 do
        local Size = math.max(1, Entry.High[Axis] - Entry.Low[Axis])
        local Shared = math.min(Now.High[Axis], Entry.High[Axis]) - math.max(Now.Low[Axis], Entry.Low[Axis])
        if Shared <= 0 then
            return false
        end

        Share = Share * math.min(1, Shared / Size)
    end

    return Share >= COVER
end

---@param Hit table
---@param Item table
---@return boolean
function _MTAX:IsItself(Hit, Item)
    return Hit.model == Item.model and Hit.root[1] and math.abs(Hit.root[1] - Item.x) < SAME_PLACE
        and math.abs(Hit.root[2] - Item.y) < SAME_PLACE and math.abs(Hit.root[3] - Item.z) < SAME_PLACE
end

---@param Entry table
function _MTAX:Look(Entry)
    Entry.Seen = false
    local Item, Bounds, From = Entry.Subject.item, Entry.Bounds, Camera:Place()
    for _, Height in ipairs({ 0.5, 0.9, 0.15 }) do
        local Place = Geometry:PointIn(Item, Bounds, 0.5, 0.5, Height)
        local Away = Geometry:Minus(Place, From)
        local Hit = Scene:Cast(From, Geometry:Normalize(Away))
        if Hit and Hit.model and self:IsItself(Hit, Item) then
            Item.lodModel = math.floor(Hit.root[7] or 0)
            Entry.Seen = true
            return
        end

        if not Hit or Geometry:Length(Geometry:Minus(Hit.place, From)) >= Geometry:Length(Away) - REACH_ERROR then
            Entry.Seen = true
        end
    end
end

---@param Entry table
---@return boolean
function _MTAX:IsNear(Entry)
    local Now = self.Now
    return Entry.X > Now.Low[1] - Entry.Size and Entry.X < Now.High[1] + Entry.Size
        and Entry.Y > Now.Low[2] - Entry.Size and Entry.Y < Now.High[2] + Entry.Size
end

---@param Measures number
---@param Looks number
function _MTAX:Gather(Measures, Looks)
    local Now, Found = self.Now, {}
    for _, Entry in ipairs(Now.Own) do
        if self:IsInside(Entry.X, Entry.Y) then
            Found[#Found + 1] = Entry
        end
    end

    for _, Entry in ipairs(Now.World) do
        if not Entry.Dropped and self:IsNear(Entry) then
            if not Entry.Subject and Measures > 0 then
                Measures = Measures - 1
                self:Measure(Entry)
            end

            if Entry.Low and not Entry.Dropped and self:Covered(Entry) then
                if Entry.Seen == nil and Looks > 0 then
                    Looks = Looks - 1
                    self:Look(Entry)
                end

                if Entry.Seen then
                    Found[#Found + 1] = Entry
                end
            end
        end
    end

    Now.Found = Found
end

---@param X number
---@param Y number
function _MTAX:Stretch(X, Y)
    local Now = self.Now
    Now.Low = { math.min(Now.X, X), math.min(Now.Y, Y) }
    Now.High = { math.max(Now.X, X), math.max(Now.Y, Y) }
end

function _MTAX:Search()
    self:Gather(MEASURED_PER_STEP, SEEN_PER_STEP)
end

---@return table
---@return number|nil
function _MTAX:Finish()
    self:Gather(math.huge, math.huge)
    local Found = self.Now.Found
    self.Now = nil
    table.sort(Found, function(A, B)
        return A.Depth < B.Depth
    end)

    local Subjects, World = {}, 0
    for _, Entry in ipairs(Found) do
        if Entry.Prop then
            World = World + 1
        end

        local Subject = Entry.Prop and World <= WORLD_LIMIT and Entry.Subject
            or Entry.Id and Scene:ItemSubject(Entry.Id)
        if Subject then
            table.insert(Subjects, Subject)
        end
    end

    local NearestLast = {}
    for Index = #Subjects, 1, -1 do
        NearestLast[#NearestLast + 1] = Subjects[Index]
    end

    return NearestLast, World > WORLD_LIMIT and WORLD_LIMIT or nil
end

Area = _MTAX:New()

Area:Init()
