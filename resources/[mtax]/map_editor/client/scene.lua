---@alias Element userdata

local AIM_RANGE = 600
local HIDDEN_DIMENSION = 64999
local SEARCH_INTERVAL = 500
local MARK_REACH = 14
local REMOVE_RADIUS = 0.5
local MARKED = { marker = true, pickup = true, blip = true, water = true }

local _MTAX = {}

_MTAX.__index = _MTAX

function _MTAX:New()
    local Instance = setmetatable({}, self)
    return Instance
end

function _MTAX:Init()
    self.List = {}
    self.Elements = {}
    self.Live = {}
    self.Hidden = {}
    self.Chosen = {}
    self.PassThrough = false
    self.RemoveRadius = REMOVE_RADIUS

    self.Names = {}
    self.Places = { Index = {}, Count = 0 }
    self.SearchedAt = 0
    self.Token = 0
    self.Waiting = {}
end

---@param Kind? string
---@param Model number
---@return string
function _MTAX:ModelName(Kind, Model)
    local Key = Kind .. Model
    if self.Names[Key] then
        return self.Names[Key]
    end

    local Name
    if Kind == "vehicle" then
        Name = getVehicleNameFromModel(Model)
    elseif Kind == "ped" then
        Name = getModelName(Model) or Language.Text.Person:format(Model)
    else
        Name = getModelName(Model) or engineGetModelNameFromID(Model)
    end

    self.Names[Key] = Name and Name ~= "" and Name or Language.Text.Model:format(Model)
    return self.Names[Key]
end

---@param Item table
---@return string
function _MTAX:ItemLabel(Item)
    local Extra = Item.attributes or {}
    if Item.type == "pickup" then
        return Language.Text.Pickup:format(
            Language.Pickups[Extra.type or "health"] or Language.Text.Weapon:format(Extra.type)
        )
    end

    if Item.type == "marker" then
        return Language.Text.Marker:format(Language.Markers[Extra.type or "checkpoint"] or Extra.type)
    end

    if Item.type == "blip" then
        return Language.Text.Blip:format(tostring(Extra.icon or 0))
    end

    if Item.type == "water" then
        return Language.Text.Water
    end

    return self:ModelName(Item.type, Item.model)
end

---@param Id number
---@return Element|nil
function _MTAX:Element(Id)
    local Element = self.Elements[Id]
    if isElement(Element) then
        return Element
    end

    local Now = getTickCount()
    if Now - self.SearchedAt < SEARCH_INTERVAL then
        return nil
    end

    self.SearchedAt = Now
    for _, Kind in ipairs({ "object", "vehicle", "ped", "pickup", "marker", "blip", "water" }) do
        for _, Other in ipairs(getElementsByType(Kind, resourceRoot) or {}) do
            local Owner = getElementData(Other, "mapeditor")
            if Owner and self.List[Owner] then
                self.Elements[Owner] = Other
            end
        end
    end

    return self.Elements[Id]
end

---@param Id number
---@return table|nil
function _MTAX:ItemOf(Id)
    return self.Live[Id] or self.List[Id]
end

---@param Item table
---@return boolean
function _MTAX:IsMarked(Item)
    return MARKED[Item.type] == true
end

---@param Element? Element
---@param Item table
function _MTAX:Pose(Element, Item)
    if not isElement(Element) then
        return
    end

    setElementPosition(Element, Item.x, Item.y, Item.z)
    if Types.Turns[Item.type] then
        if Item.type == "ped" then
            setElementRotation(Element, 0, 0, Item.rz)
        else
            setElementRotation(Element, Item.rx, Item.ry, Item.rz)
        end
    end

    if Item.type == "object" then
        setObjectScale(Element, Item.sx, Item.sy, Item.sz)
    elseif Item.type == "marker" then
        setMarkerSize(Element, Item.sx)
    end
end

---@param Id number
---@return table|nil
function _MTAX:ItemSubject(Id)
    local Item = self:ItemOf(Id)
    return Item and { key = "i" .. Id, kind = "item", id = Id, item = Item, element = self:Element(Id) }
end

---@param Model number
---@param LodModel? number
---@param X number
---@param Y number
---@param Z number
---@param RX number
---@param RY number
---@param RZ number
---@return table
function _MTAX:WorldSubject(Model, LodModel, X, Y, Z, RX, RY, RZ)
    return {
        key = ("w%d:%.2f:%.2f:%.2f"):format(Model, X, Y, Z),
        kind = "world",
        item = {
            type = "object",
            model = math.floor(Model),
            lodModel = math.floor(LodModel or 0),
            x = X,
            y = Y,
            z = Z,
            rx = RX % 360,
            ry = RY % 360,
            rz = RZ % 360,
            sx = 1,
            sy = 1,
            sz = 1,
            name = "",
            group = "",
            interior = getElementInterior(localPlayer),
            dimension = getElementDimension(localPlayer),
            attributes = {},
        },
    }
end

---@param Element? Element
---@return string|nil
function _MTAX:OwnerName(Element)
    local Node = Element
    while Node and isElement(Node) do
        if getElementType(Node) == "resource" then
            return getElementID(Node)
        end

        Node = getElementParent(Node)
    end

    return nil
end

---@param Element? Element
---@return table|nil
function _MTAX:ElementSubject(Element)
    local Kind = getElementType(Element)
    if Element == localPlayer or not (Kind == "object" or Kind == "vehicle" or Kind == "ped") then
        return nil
    end

    local Id = getElementData(Element, "mapeditor")
    if Id then
        return self:ItemSubject(Id)
    end

    local X, Y, Z = getElementPosition(Element)
    local RX, RY, RZ = getElementRotation(Element)
    return {
        key = "f",
        kind = "foreign",
        owner = self:OwnerName(Element),
        element = Element,
        item = {
            type = Kind,
            model = getElementModel(Element),
            x = X,
            y = Y,
            z = Z,
            rx = RX,
            ry = RY,
            rz = RZ,
            sx = 1,
            sy = 1,
            sz = 1,
            attributes = {},
        },
    }
end

---@param From table
---@param Way table
---@param Ignored? Element
---@param Range? number
---@return table|nil
function _MTAX:Cast(From, Way, Ignored, Range)
    local To = Geometry:Along(From, Way, Range or AIM_RANGE)
    local Hit, X, Y, Z, Element, NX, NY, NZ, _, _, _, Model, MX, My, MZ, MRX, MRY, MRZ, LodModel = processLineOfSight(
        From[1], From[2], From[3], To[1], To[2], To[3], true, true, true, true, true, false, false, false,
        Ignored or localPlayer, true
    )

    if not Hit then
        return nil
    end

    return {
        place = { X, Y, Z },
        normal = { NX, NY, NZ },
        element = Element or nil,
        model = not Element and Model or nil,
        root = Model and { MX, My, MZ, MRX, MRY, MRZ, LodModel } or nil,
    }
end

---@param Item table
---@param Element? Element
---@param From table
---@param Way table
---@param Reach number
---@param Unit number
---@return number|nil
function _MTAX:LooseDistance(Item, Element, From, Way, Reach, Unit)
    if Item.type == "object" and Bare:Has(Item.model) then
        local Distance = Bare:Distance(Item, Element, From, Way, Reach, Unit)
        if Distance then
            return Distance
        end

        if not self.PassThrough then
            return nil
        end
    end

    return Geometry:RayHitsItem(From, Way, Item, Element)
end

---@param From table
---@param Way table
---@param Limit? number
---@param Unit number
---@return table|nil
---@return number
function _MTAX:PickLoose(From, Way, Limit, Unit)
    local Best, Found = Limit, nil
    local Interior, Dimension = getElementInterior(localPlayer), getElementDimension(localPlayer)
    for Id, Item in pairs(self.List) do
        if not self.Hidden[Id] and not MARKED[Item.type] and Item.type ~= "removal"
            and (
                self.PassThrough
                or Item.attributes.collisions == "false"
                or Item.type == "object" and Bare:Has(Item.model)
            )
            and FarView:IsHere(Item, Interior, Dimension)
        then
            local Distance = self:LooseDistance(Item, self.Elements[Id], From, Way, Best, Unit)
            if Distance and Distance < Best then
                Best, Found = Distance, Id
            end
        end
    end

    return Found and self:ItemSubject(Found), Best
end

---@param MouseX number
---@param MouseY number
---@param Unit number
---@return table|nil
function _MTAX:MarkAt(MouseX, MouseY, Unit)
    local Best, Found = MARK_REACH * Unit, nil
    local Interior, Dimension = getElementInterior(localPlayer), getElementDimension(localPlayer)
    for Id in pairs(self.List) do
        local Item = self:ItemOf(Id)
        if MARKED[Item.type] and not self.Hidden[Id] and FarView:IsHere(Item, Interior, Dimension) then
            local X, Y = getScreenFromWorldPosition(Item.x, Item.y, Item.z)
            if X then
                local Distance = math.sqrt((X - MouseX) ^ 2 + (Y - MouseY) ^ 2)
                if Distance < Best then
                    Best, Found = Distance, Id
                end
            end
        end
    end

    return Found and self:ItemSubject(Found)
end

---@param From table
---@param Way table
---@param Unit number
---@return table|nil
---@return table|nil
function _MTAX:Pick(From, Way, Unit)
    local Hit = self:Cast(From, Way)
    local Reach = Hit and Geometry:Length(Geometry:Minus(Hit.place, From)) or AIM_RANGE
    local Loose, Best = self:PickLoose(From, Way, Reach, Unit)
    local Prop = not Gizmo.Tool.onlyMap and Bare:Pick(From, Way, Hit, Best, Unit)
    if Prop or Loose then
        return Prop or Loose, Hit
    end

    if not Hit then
        return nil, nil
    end

    if Hit.element then
        local Subject = self:ElementSubject(Hit.element)
        return Subject and (Subject.kind == "item" or not Gizmo.Tool.onlyMap) and Subject or nil, Hit
    end

    if Gizmo.Tool.onlyMap or not Hit.model or not Hit.root[1] then
        return nil, Hit
    end

    local Root = Hit.root
    return self:WorldSubject(Hit.model, Root[7], Root[1], Root[2], Root[3], Root[4], Root[5], Root[6]), Hit
end

---@param Key string
---@return number|nil
function _MTAX:IsChosen(Key)
    if self.Places.List ~= self.Chosen or self.Places.Count ~= #self.Chosen then
        self.Places = { List = self.Chosen, Count = #self.Chosen, Index = {} }
        for Index, Subject in ipairs(self.Chosen) do
            self.Places.Index[Subject.key] = Index
        end
    end

    return self.Places.Index[Key]
end

---@return table
function _MTAX:ChosenItems()
    local List = {}
    for _, Subject in ipairs(self.Chosen) do
        if Subject.kind == "item" then
            List[#List + 1] = Subject
        end
    end

    return List
end

---@return table|nil
function _MTAX:Leading()
    return self.Chosen[#self.Chosen]
end

---@param Subject table
---@return table
function _MTAX:WithGroup(Subject)
    local Group = Subject.kind == "item" and Subject.item.group or ""
    if Group == "" then
        return { Subject }
    end

    local List = {}
    for Id, Item in pairs(self.List) do
        if Item.group == Group and Id ~= Subject.id and not self.Hidden[Id] then
            List[#List + 1] = self:ItemSubject(Id)
        end
    end

    List[#List + 1] = Subject
    return List
end

---@param Subjects table
---@param Mode? number
function _MTAX:Choose(Subjects, Mode)
    if Mode == "set" then
        self.Chosen = {}
    end

    for _, Subject in ipairs(Subjects) do
        local Index = self:IsChosen(Subject.key)
        if Mode == "remove" or Mode == "toggle" and Index then
            if Index then
                table.remove(self.Chosen, Index)
            end
        elseif not Index then
            self.Chosen[#self.Chosen + 1] = Subject
            self.Places.Count = self.Places.Count + 1
            self.Places.Index[Subject.key] = self.Places.Count
        end
    end
end

---@param Subject table
---@param Mode? number
---@param Alone boolean
function _MTAX:Click(Subject, Mode, Alone)
    if not Subject or Subject.kind == "foreign" then
        if Mode == "set" then
            self.Chosen = {}
        end

        return
    end

    self:Choose(Alone and { Subject } or self:WithGroup(Subject), Mode)
end

---@param Ids table
---@param Mode? number
function _MTAX:ChooseIds(Ids, Mode)
    local Subjects = {}
    for _, Id in ipairs(Ids) do
        local Subject = self:ItemSubject(math.floor(Id))
        if Subject then
            Subjects[#Subjects + 1] = Subject
        end
    end

    self:Choose(Subjects, Mode)
end

---@param Id number
function _MTAX:Conceal(Id)
    FarView:Release(Id)
    local Element = self:Element(Id)
    if Element then
        setElementDimension(Element, HIDDEN_DIMENSION)
    end
end

---@param Ids table
---@param Hide? boolean
function _MTAX:SetHidden(Ids, Hide)
    FarView:Touch()
    for _, Id in ipairs(Ids) do
        local Item = self.List[Id]
        if Item and Item.type ~= "removal" then
            self.Hidden[Id] = Hide or nil
            if Hide then
                self:Conceal(Id)
            else
                local Element = self:Element(Id)
                if isElement(Element) then
                    setElementDimension(Element, Item.dimension)
                end
            end
        end
    end
end

---@param Subject table
---@param Item table
function _MTAX:SetLive(Subject, Item)
    Subject.item = Item
    if Subject.kind == "item" then
        self.Live[Subject.id] = Item
    end

    self:Pose(Subject.kind == "item" and self:Element(Subject.id) or Subject.ghost, Item)
end

---@param Id number
function _MTAX:Settle(Id)
    self.Live[Id] = nil
    local Item, Element = self.List[Id], self:Element(Id)
    if Item and Element then
        self:Pose(Element, Item)
    end
end

---@param Rows table
---@param Gone table
function _MTAX:Receive(Rows, Gone)
    FarView:Touch()
    Bare:Touch()
    for _, Row in ipairs(Rows) do
        local Element, Before = Row.element, self.List[Row.id]
        Row.element = nil
        if Before and Before.dimension ~= Row.dimension then
            FarView:Release(Row.id)
        end

        self.List[Row.id] = Row
        self.Live[Row.id] = nil
        if Element then
            self.Elements[Row.id] = Element
        end

        if self.Hidden[Row.id] then
            self:Conceal(Row.id)
        end

        local Index = self:IsChosen("i" .. Row.id)
        if Index then
            self.Chosen[Index].item = Row
        end
    end

    for _, Id in ipairs(Gone) do
        FarView:Release(Id)
        self.List[Id], self.Live[Id], self.Elements[Id], self.Hidden[Id] = nil, nil, nil, nil
        local Index = self:IsChosen("i" .. Id)
        if Index then
            table.remove(self.Chosen, Index)
        end
    end
end

function _MTAX:Reset()
    FarView:ReleaseAll()
    Bare:Touch()
    self.List, self.Elements, self.Live, self.Hidden, self.Chosen = {}, {}, {}, {}, {}
end

---@param Operations table
---@param Options? table
function _MTAX:Send(Operations, Options)
    local Batch = {
        Options = Options or {},
        Left = math.ceil(#Operations / Config.BatchLimit),
        Created = {},
        Refused = 0,
    }

    for First = 1, #Operations, Config.BatchLimit do
        local Last = math.min(#Operations, First + Config.BatchLimit - 1)
        self.Token = self.Token + 1
        self.Waiting[self.Token] = Batch
        Server.request(
            false, "apply", self.Token, table.move(Operations, First, Last, 1, {}),
            Last == #Operations and Batch.Options.Merge == true
        )
    end
end

---@param Ghosts? table
function _MTAX:DropGhosts(Ghosts)
    for _, Ghost in ipairs(Ghosts or {}) do
        if isElement(Ghost) then
            destroyElement(Ghost)
        end
    end
end

---@param Number number
---@param Created number
---@param Refused number
function _MTAX:Answered(Number, Created, Refused)
    local Batch = self.Waiting[Number]
    self.Waiting[Number] = nil
    if not Batch then
        return
    end

    table.move(Created, 1, #Created, #Batch.Created + 1, Batch.Created)
    Batch.Refused = Batch.Refused + Refused
    Batch.Left = Batch.Left - 1
    if Batch.Left > 0 then
        return
    end

    local Options = Batch.Options
    self:DropGhosts(Options.Ghosts)
    if Batch.Refused > 0 then
        for _, Item in ipairs(Options.Returns or {}) do
            restoreWorldModel(Item.model, REMOVE_RADIUS, Item.x, Item.y, Item.z)
        end
    end

    local Ids = {}
    for _, Id in ipairs(Batch.Created) do
        if self.List[Id] and self.List[Id].type ~= "removal" then
            Ids[#Ids + 1] = Id
        end
    end

    if Options.Choose and #Ids > 0 then
        self:ChooseIds(Ids, "set")
    end

    if Options.After then
        Options.After(Ids)
    end
end

function _MTAX:Abandon()
    for _, Batch in pairs(self.Waiting) do
        self:DropGhosts(Batch.Options.Ghosts)
    end

    self.Waiting = {}
end

---@param Item table
---@return table
function _MTAX:RemovalOf(Item)
    return {
        type = "removal",
        model = Item.model,
        lodModel = Item.lodModel or 0,
        radius = REMOVE_RADIUS,
        interior = -1,
        x = Item.x,
        y = Item.y,
        z = Item.z,
        rx = Item.rx,
        ry = Item.ry,
        rz = Item.rz,
        attributes = {},
    }
end

---@param Item table
---@return Element|nil
---@return boolean
function _MTAX:CreateGhost(Item)
    local Ghost
    if Item.type == "object" then
        Ghost = createObject(Item.model, Item.x, Item.y, Item.z, Item.rx, Item.ry, Item.rz)
        if Ghost then
            setObjectScale(Ghost, Item.sx, Item.sy, Item.sz)
        end
    elseif Item.type == "vehicle" then
        Ghost = createVehicle(Item.model, Item.x, Item.y, Item.z, Item.rx, Item.ry, Item.rz)
        if Ghost then
            setElementFrozen(Ghost, true)
        end
    elseif Item.type == "ped" then
        Ghost = createPed(Item.model, Item.x, Item.y, Item.z, Item.rz)
        if Ghost then
            setElementFrozen(Ghost, true)
        end
    elseif Item.type == "marker" then
        local Red, Green, Blue, Alpha = Types:Color(Item.attributes.color, { 0, 0, 255, 255 })
        Ghost = createMarker(
            Item.x, Item.y, Item.z, Item.attributes.type or "checkpoint", Item.sx, Red, Green, Blue, Alpha
        )
    else
        return nil, true
    end

    if not Ghost then
        return nil, false
    end

    if Item.type ~= "marker" then
        setElementCollisionsEnabled(Ghost, false)
    end

    setElementInterior(Ghost, getElementInterior(localPlayer))
    setElementDimension(Ghost, getElementDimension(localPlayer))
    return Ghost, true
end

---@param Ghost Element
---@param Item table
function _MTAX:PoseGhost(Ghost, Item)
    self:Pose(Ghost, Item)
end

Scene = _MTAX:New()

Scene:Init()
