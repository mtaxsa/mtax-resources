---@alias Element userdata

local RANGE, TRAVEL, REACH = 350, 25, 320
local REFRESH, UNSETTLED_TIME = 500, 2000
local ANY_INTERIOR = 13
local LINE_REACH, LINE_SLACK = 7, 0.12
local BOX_SLACK = 0.2
local GLUED = 0.25
local PREPARE_BUDGET = 3
local MESH_TESTS, NEW_MESHES = 16, 1
local PROBES_MOST, PROBE_DEEP, PROBE_FLOOR, PROBE_TRAVEL = 24, 400, -80, 100
local SEGMENTS_MOST = 1500
local LETTERS = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"

local _MTAX = {}

_MTAX.__index = _MTAX

function _MTAX:New()
    local Instance = setmetatable({}, self)
    return Instance
end

function _MTAX:Init()
    self.Known, self.Timed, self.LinesAlone, self.List = {}, {}, {}, {}
    self.Digits = {}
    self.Traces = {}
    self.Entries, self.ByKey, self.Gone = {}, {}, {}
    self.SurveyedAt, self.SurveyedFrom, self.SurveyedInterior = 0, nil, nil
    self.UnsettledUntil, self.Stale = 0, true
    self.Probes, self.ProbeCount = {}, 0
    self.OpenedMeshes, self.Opening = {}, 0
    self.Drawn = setmetatable({}, { __mode = "k" })

    for Index = 1, #LETTERS do
        self.Digits[LETTERS:byte(Index)] = Index - 1
    end

    self:ReadModels(ModelData.Bare, self.Known, self.List)
    self:ReadModels(ModelData.Timed, self.Timed)
    self:ReadModels(ModelData.Alone, self.LinesAlone)
end

---@param Text string
---@param Set table
---@param Order table
function _MTAX:ReadModels(Text, Set, Order)
    for First, Last in Text:gmatch("(%d+)%-?(%d*)") do
        for Model = tonumber(First), tonumber(Last) or tonumber(First) do
            Set[Model] = true
            if Order then
                Order[#Order + 1] = Model
            end
        end
    end
end

---@param Text string
---@return table
function _MTAX:ReadTrace(Text)
    local Trace = {
        Lines = {},
        Low = { math.huge, math.huge, math.huge },
        High = { -math.huge, -math.huge, -math.huge },
        Segments = 0,
    }

    local Place, Axis, Value, Shift = { 0, 0, 0 }, 1, 0, 0
    local Line = {}
    local function Close()
        local Low, High = { math.huge, math.huge, math.huge }, { -math.huge, -math.huge, -math.huge }
        for _, Point in ipairs(Line) do
            for Side = 1, 3 do
                Low[Side], High[Side] = math.min(Low[Side], Point[Side]), math.max(High[Side], Point[Side])
            end
        end

        Line.Middle = { (Low[1] + High[1]) / 2, (Low[2] + High[2]) / 2, (Low[3] + High[3]) / 2 }
        Line.Radius = Geometry:Length(Geometry:Minus(High, Low)) / 2
        for Side = 1, 3 do
            Trace.Low[Side], Trace.High[Side] =
                math.min(Trace.Low[Side], Low[Side]), math.max(Trace.High[Side], High[Side])
        end

        Trace.Segments = Trace.Segments + #Line - 1
        Trace.Lines[#Trace.Lines + 1] = Line
        Line = {}
    end

    for Index = 1, #Text do
        local Digit = self.Digits[Text:byte(Index)]
        if not Digit then
            Close()
        else
            Value = Value + (Digit % 32) * 2 ^ Shift
            Shift = Shift + 5
            if Digit < 32 then
                local Step = Value // 2
                Place[Axis] = Place[Axis] + (Value % 2 == 1 and -Step or Step)
                Value, Shift = 0, 0
                Axis = Axis % 3 + 1
                if Axis == 1 then
                    Line[#Line + 1] = { Place[1] / 10, Place[2] / 10, Place[3] / 10 }
                end
            end
        end
    end

    Close()
    return Trace
end

---@param Model number
---@return table|nil
function _MTAX:TraceOf(Model)
    if self.Traces[Model] == nil then
        self.Traces[Model] = ModelData.Lines[Model] and self:ReadTrace(ModelData.Lines[Model]) or false
    end

    return self.Traces[Model] or nil
end

---@param Model number
---@param Element? Element
---@return table|nil
function _MTAX:BoundsOf(Model, Element)
    local Trace = self:TraceOf(Model)
    local Bounds = not self.LinesAlone[Model] and Geometry:ModelBounds(Model, Element) or nil
    if not Trace then
        return Bounds
    end

    local Low, High = Trace.Low, Trace.High
    if not Bounds then
        return self.LinesAlone[Model] and { Low[1], Low[2], Low[3], High[1], High[2], High[3] } or nil
    end

    return {
        math.min(Bounds[1], Low[1]), math.min(Bounds[2], Low[2]), math.min(Bounds[3], Low[3]),
        math.max(Bounds[4], High[1]), math.max(Bounds[5], High[2]), math.max(Bounds[6], High[3]),
    }
end

---@param Item table
---@param Right table
---@param Front table
---@param Up table
---@param From table
---@param Way table
---@return table
---@return table
function _MTAX:ToLocal(Item, Right, Front, Up, From, Way)
    local Offset = { From[1] - Item.x, From[2] - Item.y, From[3] - Item.z }
    return { Geometry:Dot(Offset, Right), Geometry:Dot(Offset, Front), Geometry:Dot(Offset, Up) },
        { Geometry:Dot(Way, Right), Geometry:Dot(Way, Front), Geometry:Dot(Way, Up) }
end

---@param Trace table
---@param Item table
---@param From table
---@param Way table
---@param Slope number
---@param Reach number
---@return any
---@return number
function _MTAX:LineAngle(Trace, Item, From, Way, Slope, Reach)
    local Right, Front, Up = Geometry:ItemAxes(Item)
    local Origin, Heading = self:ToLocal(Item, Right, Front, Up, From, Way)
    local OX, OY, OZ, WX, WY, WZ = Origin[1], Origin[2], Origin[3], Heading[1], Heading[2], Heading[3]
    local SX, SY, SZ = Item.sx or 1, Item.sy or 1, Item.sz or 1
    local Most = math.max(SX, SY, SZ)
    local Best, Distance = nil, nil
    for _, Line in ipairs(Trace.Lines) do
        local MX, My, MZ = Line.Middle[1] * SX - OX, Line.Middle[2] * SY - OY, Line.Middle[3] * SZ - OZ
        local Radius, Ahead = Line.Radius * Most, MX * WX + My * WY + MZ * WZ
        local Room = Radius + math.max(LINE_SLACK, Slope * (Ahead + Radius))
        if Ahead > -Radius and Ahead - Radius < Reach
            and MX * MX + My * My + MZ * MZ - Ahead * Ahead < Room * Room
        then
            local A = Line[1]
            local AX, AY, AZ = A[1] * SX - OX, A[2] * SY - OY, A[3] * SZ - OZ
            for Index = 2, #Line do
                local B = Line[Index]
                local BX, By, BZ = B[1] * SX - OX, B[2] * SY - OY, B[3] * SZ - OZ
                local UX, UY, UZ = BX - AX, By - AY, BZ - AZ
                local Size, Turn = UX * UX + UY * UY + UZ * UZ, UX * WX + UY * WY + UZ * WZ
                local Toward, Start = UX * AX + UY * AY + UZ * AZ, AX * WX + AY * WY + AZ * WZ
                local Spread = Size - Turn * Turn
                local Share = Spread > 1e-9 and math.max(0, math.min(1, (Turn * Start - Toward) / Spread)) or 0
                local Away = Start + Share * Turn
                if Away > 0 and Away < Reach then
                    local GX, GY, GZ =
                        AX + UX * Share - WX * Away, AY + UY * Share - WY * Away, AZ + UZ * Share - WZ * Away
                    local Gap = math.sqrt(GX * GX + GY * GY + GZ * GZ)
                    local Angle = math.max(0, Gap - LINE_SLACK) / Away
                    if Angle <= Slope and (not Best or Angle < Best) then
                        Best, Distance = Angle, Away
                    end
                end

                AX, AY, AZ = BX, By, BZ
            end
        end
    end

    return Best, Distance
end

---@param Model number
function _MTAX:DropProbe(Model)
    if isElement(self.Probes[Model].Element) then
        destroyElement(self.Probes[Model].Element)
    end

    self.Probes[Model] = nil
    self.ProbeCount = self.ProbeCount - 1
end

---@param Model number
---@return table|nil
function _MTAX:ProbeOf(Model)
    local Eye, Dimension, Now = Camera:Place(), getElementDimension(localPlayer), getTickCount()
    local Probe = self.Probes[Model]
    if Probe
        and (
            not isElement(Probe.Element)
            or Probe.Dimension ~= Dimension
            or Geometry:Length(Geometry:Minus(Eye, Probe.Eye)) > PROBE_TRAVEL
        )
    then
        self:DropProbe(Model)
        Probe = nil
    end

    if not Probe then
        if self.ProbeCount >= PROBES_MOST then
            local Oldest
            for Other, Kept in pairs(self.Probes) do
                if not Oldest or Kept.Used < self.Probes[Oldest].Used then
                    Oldest = Other
                end
            end

            self:DropProbe(Oldest)
        end

        local Place = { Eye[1], Eye[2], math.max(Eye[3] - PROBE_DEEP, PROBE_FLOOR) }
        local Element = createObject(Model, Place[1], Place[2], Place[3])
        if not Element then
            return nil
        end

        setElementCollisionsEnabled(Element, false)
        setElementAlpha(Element, 0)
        setElementInterior(Element, getElementInterior(localPlayer))
        setElementDimension(Element, Dimension)
        Probe = { Element = Element, Place = Place, Eye = Eye, Dimension = Dimension }
        self.Probes[Model] = Probe
        self.ProbeCount = self.ProbeCount + 1
    end

    Probe.Used = Now
    return isElementStreamedIn(Probe.Element) and Probe or nil
end

---@param Model number
---@return boolean
function _MTAX:MayOpen(Model)
    if self.OpenedMeshes[Model] then
        return true
    end

    if self.Opening >= NEW_MESHES then
        return false
    end

    self.Opening = self.Opening + 1
    self.OpenedMeshes[Model] = true
    return true
end

---@param Item table
---@param Element? Element
---@param From table
---@param Way table
---@param Reach number
---@return number|nil
function _MTAX:MeshDistance(Item, Element, From, Way, Reach)
    local Start, Heading = From, Way
    if not Element then
        local Probe = self:ProbeOf(Item.model)
        if not Probe or not self:MayOpen(Item.model) then
            return nil
        end

        local Right, Front, Up = Geometry:ItemAxes(Item)
        Start, Heading = self:ToLocal(Item, Right, Front, Up, From, Way)
        Start = { Start[1] + Probe.Place[1], Start[2] + Probe.Place[2], Start[3] + Probe.Place[3] }
        Element = Probe.Element
    elseif not isElement(Element) or not isElementStreamedIn(Element) then
        return nil
    end

    local Finish = Geometry:Along(Start, Heading, Reach)
    local Hit, _, _, _, _, X, Y, Z = processLineAgainstMesh(
        Element,
        Start[1],
        Start[2],
        Start[3],
        Finish[1],
        Finish[2],
        Finish[3]
    )
    return Hit and X and Geometry:Length(Geometry:Minus({ X, Y, Z }, Start)) or nil
end

---@param Unit number
---@return number
function _MTAX:SlopeOf(Unit)
    return LINE_REACH * Unit / Camera:Focal()
end

---@param Item table
---@return string
function _MTAX:KeyOf(Item)
    return ("w%d:%.2f:%.2f:%.2f"):format(Item.model, Item.x, Item.y, Item.z)
end

---@param Eye table
---@param Interior number
function _MTAX:Survey(Eye, Interior)
    local Kept = {}
    self.Entries = {}
    for _, Prop in ipairs(getWorldPropsWithinRange(Eye[1], Eye[2], Eye[3], RANGE, self.List) or {}) do
        if Prop.interior == Interior or Prop.interior == ANY_INTERIOR then
            local Subject = Scene:WorldSubject(Prop.model, 0, Prop.x, Prop.y, Prop.z, Prop.rx, Prop.ry, Prop.rz)
            local Entry = self.ByKey[Subject.key]
                or { Subject = Subject, Item = Subject.item, Model = Subject.item.model }
            Entry.Away = getDistanceBetweenPoints3D(Eye[1], Eye[2], Eye[3], Prop.x, Prop.y, Prop.z)
            Kept[Subject.key] = Entry
            self.Entries[#self.Entries + 1] = Entry
        end
    end

    self.ByKey = Kept
    table.sort(self.Entries, function(A, B)
        return A.Away < B.Away
    end)
end

function _MTAX:Refresh()
    local Eye, Interior, Now = Camera:Place(), getElementInterior(localPlayer), getTickCount()
    if self.Stale then
        self.Stale, self.Gone = false, {}
        self.UnsettledUntil = Now + UNSETTLED_TIME
        for _, Item in pairs(Scene.List) do
            if Item.type == "removal" and self.Known[Item.model] then
                self.Gone[self:KeyOf(Item)] = true
            end
        end
    end

    local Moved = not self.SurveyedFrom or self.SurveyedInterior ~= Interior
        or Geometry:Length(Geometry:Minus(Eye, self.SurveyedFrom)) > TRAVEL

    if (Moved or self.SurveyedAt < self.UnsettledUntil)
        and (not self.SurveyedFrom or Now - self.SurveyedAt >= REFRESH)
    then
        self.SurveyedAt, self.SurveyedFrom, self.SurveyedInterior = Now, Eye, Interior
        self:Survey(Eye, Interior)
    end

    for _, Entry in ipairs(self.Entries) do
        if not Entry.Radius then
            local Bounds = self:BoundsOf(Entry.Model)
            if Bounds then
                Entry.Middle = Geometry:PointIn(Entry.Item, Bounds, 0.5, 0.5, 0.5)
                Entry.Radius =
                    Geometry:Length({ Bounds[4] - Bounds[1], Bounds[5] - Bounds[2], Bounds[6] - Bounds[3] }) / 2
                    + BOX_SLACK
            end

            if getTickCount() - Now >= PREPARE_BUDGET then
                return
            end
        end
    end
end

---@param Place table
---@param Hit table
---@return boolean
function _MTAX:IsGlued(Place, Hit)
    return Hit and Hit.normal[1] and math.abs(Geometry:Dot(Geometry:Minus(Place, Hit.place), Hit.normal)) < GLUED
end

---@param Model number
---@return boolean
function _MTAX:Has(Model)
    return self.Known[Model] == true
end

---@param Model number
---@return boolean
function _MTAX:IsShown(Model)
    if not self.Timed[Model] then
        return true
    end

    local From, To = engineGetModelVisibleTime(Model)
    if not From or not To or From == To then
        return true
    end

    local Hour = getTime()
    if From < To then
        return Hour >= From and Hour < To
    end

    return Hour >= From or Hour < To
end

---@param Item table
---@param Element? Element
---@param From table
---@param Way table
---@param Reach number
---@param Unit number
---@return number|nil
function _MTAX:Distance(Item, Element, From, Way, Reach, Unit)
    local Trace = self:TraceOf(Item.model)
    if Trace then
        local Angle, Distance = self:LineAngle(Trace, Item, From, Way, self:SlopeOf(Unit), Reach)
        if Angle then
            return Distance
        end
    end

    if self.LinesAlone[Item.model] or not Geometry:RayHitsItem(From, Way, Item, Element) then
        return nil
    end

    return self:MeshDistance(Item, Element, From, Way, Reach)
end

---@param From table
---@param Way table
---@param Hit table
---@param Reach number
---@param Unit number
---@return table|nil
---@return number|nil
function _MTAX:Pick(From, Way, Hit, Reach, Unit)
    self:Refresh()
    self.Opening = 0
    Reach = math.min(Reach, REACH)
    local Slope, Near = self:SlopeOf(Unit), {}
    for _, Entry in ipairs(self.Entries) do
        local Middle, Radius = Entry.Middle, Entry.Radius
        if Radius then
            local X, Y, Z = Middle[1] - From[1], Middle[2] - From[2], Middle[3] - From[3]
            local Ahead = X * Way[1] + Y * Way[2] + Z * Way[3]
            local Room = Radius + Slope * math.max(0, Ahead + Radius)
            if Ahead > -Radius and Ahead - Radius < Reach and X * X + Y * Y + Z * Z - Ahead * Ahead < Room * Room
                and not self.Gone[Entry.Subject.key]
                and (not self.Timed[Entry.Model] or Scene.PassThrough and self:IsShown(Entry.Model))
            then
                Near[#Near + 1] = Entry
            end
        end
    end

    local function IsFree(Distance)
        return Scene.PassThrough or not self:IsGlued(Geometry:Along(From, Way, Distance), Hit)
    end

    local Line, Angle, LineAway
    local Solids = {}
    for _, Entry in ipairs(Near) do
        local Trace = self:TraceOf(Entry.Model)
        if Trace then
            local Gap, Away = self:LineAngle(Trace, Entry.Item, From, Way, Slope, Reach)
            if Gap and (not Angle or Gap < Angle) and IsFree(Away) then
                Line, Angle, LineAway = Entry, Gap, Away
            end
        end

        if not self.LinesAlone[Entry.Model] then
            local Away = Geometry:RayHitsItem(From, Way, Entry.Item)
            if Away and Away < Reach then
                Solids[#Solids + 1] = { Entry = Entry, Away = Away }
            end
        end
    end

    table.sort(Solids, function(A, B)
        return A.Away < B.Away
    end)

    local Best, Found = LineAway or Reach, Line
    for Index = 1, math.min(#Solids, MESH_TESTS) do
        local Solid = Solids[Index]
        if Solid.Away >= Best then
            break
        end

        local Distance = self:MeshDistance(Solid.Entry.Item, nil, From, Way, Best)
        if Distance and Distance < Best and IsFree(Distance) then
            Best, Found = Distance, Solid.Entry
        end
    end

    return Found and Found.Subject, Found and Best
end

---@param Item table
---@param Color table
---@param Width number
---@return boolean
function _MTAX:Draw(Item, Color, Width)
    if Item.type ~= "object" and Item.type ~= "removal" then
        return false
    end

    local Trace = self:TraceOf(Item.model)
    if not Trace or Trace.Segments > SEGMENTS_MOST then
        return false
    end

    local SX, SY, SZ = Item.sx or 1, Item.sy or 1, Item.sz or 1
    local Pose = self.Drawn[Item]
    if not Pose or Pose[1] ~= Item.x or Pose[2] ~= Item.y or Pose[3] ~= Item.z or Pose[4] ~= Item.rx
        or Pose[5] ~= Item.ry or Pose[6] ~= Item.rz or Pose[7] ~= SX or Pose[8] ~= SY or Pose[9] ~= SZ
    then
        Pose = { Item.x, Item.y, Item.z, Item.rx, Item.ry, Item.rz, SX, SY, SZ, Segments = {} }
        self.Drawn[Item] = Pose
        local Right, Front, Up = Geometry:ItemAxes(Item)
        for _, Line in ipairs(Trace.Lines) do
            local X, Y, Z
            for _, Point in ipairs(Line) do
                local A, B, C = Point[1] * SX, Point[2] * SY, Point[3] * SZ
                local ToX = Item.x + Right[1] * A + Front[1] * B + Up[1] * C
                local ToY = Item.y + Right[2] * A + Front[2] * B + Up[2] * C
                local ToZ = Item.z + Right[3] * A + Front[3] * B + Up[3] * C
                if X then
                    Pose.Segments[#Pose.Segments + 1] = { X, Y, Z, ToX, ToY, ToZ }
                end

                X, Y, Z = ToX, ToY, ToZ
            end
        end
    end

    for _, Segment in ipairs(Pose.Segments) do
        dxDrawLine3D(Segment[1], Segment[2], Segment[3], Segment[4], Segment[5], Segment[6], Color, Width)
    end

    return true
end

function _MTAX:Touch()
    self.Stale = true
end

function _MTAX:Stop()
    for Model in pairs(self.Probes) do
        self:DropProbe(Model)
    end

    self.Entries, self.ByKey, self.Gone = {}, {}, {}
    self.SurveyedFrom, self.Stale = nil, true
end

Bare = _MTAX:New()

Bare:Init()
