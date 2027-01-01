---@alias Element userdata

local REACH_MIN, REACH_UNKNOWN, REACH_PER_RADIUS = 600, 1500, 600
local DETAIL_DISTANCE = 500
local SURVEY_INTERVAL, SURVEY_TRAVEL = 1000, 25
local FRAME_BUDGET = 4
local SIZE_TRIES = 5
local FOG_PROPERTIES = { "Fog", "RainFog", "WaterFog", "Sandstorm" }
local KEPT = {
    object = { From = 400, Room = 950 },
    vehicle = { From = 200, Room = 56 },
    ped = { From = 200, Room = 100 },
}
local ANY_INTERIOR = 13
local EVERY_DIMENSION = { [-1] = true, [65535] = true }

local _MTAX = {}

_MTAX.__index = _MTAX

function _MTAX:New()
    local Instance = setmetatable({}, self)
    return Instance
end

function _MTAX:Init()
    self.Far = Config.View.Usual
    self.Fog = false

    self.On, self.Listening = false, false
    self.ClearAir = false
    self.Usual, self.Applied, self.Wanted = {}, {}, {}
    self.Kept, self.KeptCount = {}, { object = 0, vehicle = 0, ped = 0 }
    self.Radii, self.Tries = {}, {}
    self.ModelQueue, self.KeepQueue, self.SizeQueue = {}, {}, {}
    self.SurveyedAt, self.SurveyedFrom, self.SurveyedDimension = 0, nil, nil
    self.Stale = true

    self.WorkHandler = function() self:Work() end
end

---@param Clear boolean
function _MTAX:SetAir(Clear)
    if Clear then
        setFogDistance(self.Far)
    end

    if Clear == self.ClearAir then
        return
    end

    self.ClearAir = Clear
    if Clear then
        for _, Name in ipairs(FOG_PROPERTIES) do
            setWorldProperty(Name, 0)
        end
    else
        resetFogDistance()
        for _, Name in ipairs(FOG_PROPERTIES) do
            resetWorldProperty(Name)
        end
    end
end

---@param Id number
function _MTAX:ReadRadius(Id)
    local Item = Scene.List[Id]
    if not Item or self.Radii[Item.model] then
        return
    end

    self.Tries[Item.model] = (self.Tries[Item.model] or 0) + 1
    local Bounds = Geometry:ModelBounds(Item.model, Scene.Elements[Id])
    if Bounds then
        self.Radii[Item.model] = Geometry:Length(
            { Bounds[4] - Bounds[1], Bounds[5] - Bounds[2], Bounds[6] - Bounds[3] }
        ) / 2
    end

    self.Stale = true
end

---@param Item table
---@return number
function _MTAX:ReachOf(Item)
    local Radius = Item.type == "object" and self.Radii[Item.model]
    if not Radius then
        return math.min(self.Far, REACH_UNKNOWN)
    end

    return math.min(self.Far, math.max(REACH_MIN, Radius * math.max(Item.sx, Item.sy, Item.sz) * REACH_PER_RADIUS))
end

---@param Id number
function _MTAX:LetGo(Id)
    local Entry = self.Kept[Id]
    if not Entry then
        return
    end

    self.Kept[Id] = nil
    self.KeptCount[Entry.kind] = self.KeptCount[Entry.kind] - 1
    if not isElement(Entry.element) then
        return
    end

    local Here, Its = getElementDimension(localPlayer), getElementDimension(Entry.element)
    local Elsewhere = Its ~= Here and not EVERY_DIMENSION[Its]
    if Elsewhere then
        setElementDimension(Entry.element, Here)
    end

    setElementStreamable(Entry.element, true)
    if Elsewhere then
        setElementDimension(Entry.element, Its)
    end
end

---@param Id number
function _MTAX:Keep(Id)
    local Item, Element = Scene.List[Id], Scene.Elements[Id]
    if self.Kept[Id] or not Item or not isElement(Element) or Scene.Hidden[Id] then
        return
    end

    if not setElementStreamable(Element, false) then
        return
    end

    self.Kept[Id] = { element = Element, kind = Item.type }
    self.KeptCount[Item.type] = self.KeptCount[Item.type] + 1
end

---@param Model number
---@param Reach? number
function _MTAX:SetReach(Model, Reach)
    if self.Usual[Model] == nil then
        self.Usual[Model] = engineGetModelLODDistance(Model) or false
    end

    if not self.Usual[Model] then
        return
    end

    Reach = math.max(Reach or 0, self.Usual[Model])
    if Reach == (self.Applied[Model] or self.Usual[Model]) then
        return
    end

    engineSetModelLODDistance(Model, Reach, true)
    self.Applied[Model] = Reach
end

---@param Model number
function _MTAX:RestoreModel(Model)
    if self.Applied[Model] then
        engineSetModelLODDistance(Model, self.Usual[Model], true)
    end

    self.Applied[Model], self.Usual[Model] = nil, nil
end

---@param Item table
---@param Interior number
---@param Dimension number
---@return any
function _MTAX:IsHere(Item, Interior, Dimension)
    if Item.type == "removal" then
        return true
    end

    return (Item.type == "water" or Item.interior == Interior or Item.interior == ANY_INTERIOR)
        and (Item.dimension == Dimension or EVERY_DIMENSION[Item.dimension])
end

function _MTAX:Survey()
    local Eye = Camera:Place()
    local Interior, Dimension = getElementInterior(localPlayer), getElementDimension(localPlayer)
    local Away = { object = {}, vehicle = {}, ped = {} }
    local Asked = {}
    self.Wanted, self.SizeQueue = {}, {}
    for Id, Item in pairs(Scene.List) do
        local Limits = KEPT[Item.type]
        if Limits then
            local Reach = self:ReachOf(Item)
            if Item.type == "object" then
                self.Wanted[Item.model] = math.max(self.Wanted[Item.model] or 0, Reach)
                if not self.Radii[Item.model] and not Asked[Item.model]
                    and (self.Tries[Item.model] or 0) < SIZE_TRIES and isElement(Scene.Elements[Id])
                then
                    Asked[Item.model] = true
                    self.SizeQueue[#self.SizeQueue + 1] = Id
                end
            end

            local Distance = Geometry:Length(Geometry:Minus({ Item.x, Item.y, Item.z }, Eye))
            if Distance > Limits.From and Distance < Reach and not Scene.Hidden[Id]
                and self:IsHere(Item, Interior, Dimension)
            then
                Away[Item.type][#Away[Item.type] + 1] = { id = Id, distance = Distance }
            end
        end
    end

    local Chosen = {}
    self.KeepQueue = {}
    for Kind, List in pairs(Away) do
        table.sort(List, function(A, B)
            return A.distance < B.distance
        end)

        local Room = KEPT[Kind].Room - (#getElementsByType(Kind, root, true) - self.KeptCount[Kind])
        for Index = 1, math.min(#List, Room) do
            local Id = List[Index].id
            Chosen[Id] = true
            if self.Kept[Id] and self.Kept[Id].element ~= Scene.Elements[Id] then
                self:LetGo(Id)
            end

            if not self.Kept[Id] then
                self.KeepQueue[#self.KeepQueue + 1] = Id
            end
        end
    end

    for Id in pairs(self.Kept) do
        if not Chosen[Id] then
            self:LetGo(Id)
        end
    end

    self.ModelQueue = {}
    for Model in pairs(self.Applied) do
        if not self.Wanted[Model] then
            self.ModelQueue[#self.ModelQueue + 1] = Model
        end
    end

    for Model in pairs(self.Wanted) do
        self.ModelQueue[#self.ModelQueue + 1] = Model
    end
end

---@return boolean
function _MTAX:WorkOne()
    local Sized = table.remove(self.SizeQueue)
    if Sized then
        self:ReadRadius(Sized)
        return true
    end

    local Id = table.remove(self.KeepQueue)
    if Id then
        self:Keep(Id)
        return true
    end

    local Model = table.remove(self.ModelQueue)
    if not Model then
        return false
    end

    if self.On and self.Wanted[Model] then
        self:SetReach(Model, self.Wanted[Model])
    else
        self:RestoreModel(Model)
    end

    return true
end

function _MTAX:Work()
    local Now = getTickCount()
    if self.On then
        local Eye, Dimension = Camera:Place(), getElementDimension(localPlayer)
        if self.SurveyedDimension ~= Dimension then
            self.SurveyedDimension = Dimension
            self:ReleaseAll()
        end

        local Moved = not self.SurveyedFrom or Geometry:Length(Geometry:Minus(Eye, self.SurveyedFrom)) > SURVEY_TRAVEL
        if Now - self.SurveyedAt >= SURVEY_INTERVAL and (self.Stale or Moved) then
            self.SurveyedAt, self.SurveyedFrom, self.Stale = Now, Eye, false
            self:Survey()
        end
    end

    while self:WorkOne() do
        if getTickCount() - Now >= FRAME_BUDGET then
            return
        end
    end

    if not self.On then
        self.Listening = false
        removeEventHandler("onClientPreRender", root, self.WorkHandler)
    end
end

function _MTAX:Touch()
    self.Stale = true
end

---@param Id number
function _MTAX:Release(Id)
    self:LetGo(Id)
    self.Stale = true
end

function _MTAX:ReleaseAll()
    for Id in pairs(self.Kept) do
        self:LetGo(Id)
    end

    self.KeepQueue, self.Stale = {}, true
end

---@param Options? table
function _MTAX:Set(Options)
    if Options.far then
        self.Far = math.max(
            Config.View.Min,
            math.min(Config.View.Max, Options.far > 0 and Options.far or Config.View.Usual)
        )
    end

    if Options.fog ~= nil then
        self.Fog = Options.fog == true
    end

    if not self.On then
        return
    end

    setFarClipDistance(self.Far)
    self:SetAir(not self.Fog)
    self.Stale = true
end

function _MTAX:Start()
    if self.On then
        return
    end

    self.On, self.SurveyedAt, self.SurveyedFrom, self.Stale = true, 0, nil, true
    self:Set({})
    setGraphicsEffectSuppressed("distantView", true)
    setVehiclesLODDistance(DETAIL_DISTANCE, DETAIL_DISTANCE)
    setPedsLODDistance(DETAIL_DISTANCE)
    if self.Listening then
        return
    end

    self.Listening = true
    addEventHandler("onClientPreRender", root, self.WorkHandler)
end

---@param AtOnce boolean
function _MTAX:Stop(AtOnce)
    if self.On then
        self.On = false
        self:SetAir(false)
        resetFarClipDistance()
        setGraphicsEffectSuppressed("distantView", false)
        resetVehiclesLODDistance()
        resetPedsLODDistance()
        self:ReleaseAll()
        self.ModelQueue, self.SizeQueue = {}, {}
        for Model in pairs(self.Usual) do
            self.ModelQueue[#self.ModelQueue + 1] = Model
        end
    end

    if AtOnce then
        while self:WorkOne() do
        end
    end
end

FarView = _MTAX:New()

FarView:Init()
