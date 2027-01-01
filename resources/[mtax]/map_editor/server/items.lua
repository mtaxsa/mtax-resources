---@alias Element userdata

local COORDINATE_LIMIT = 20000
local SCALE_MIN, SCALE_MAX = 0.01, 1000
local RADIUS_MAX = 3000
local ATTRIBUTE_LIMIT, TEXT_LIMIT, NAME_LIMIT = 64, 512, 64
local DEFAULT_RADIUS = 0.5
local SAME_PLACE = 0.1
local SINGLE_RESTORE_LIMIT = 1000
local PICKUP_KINDS = { health = 0, armor = 1, custom = 3 }
local RESERVED = {
    id = true,
    model = true,
    interior = true,
    dimension = true,
    posX = true,
    posY = true,
    posZ = true,
    rotX = true,
    rotY = true,
    rotZ = true,
    scale = true,
    scaleX = true,
    scaleY = true,
    scaleZ = true,
    editorGroup = true,
    editorLocked = true,
}

local BUILDERS = {
    object = "BuildObject",
    vehicle = "BuildVehicle",
    ped = "BuildPed",
    pickup = "BuildPickup",
    marker = "BuildMarker",
    blip = "BuildBlip",
    water = "BuildWater",
    removal = "BuildRemoval",
}

local _MTAX = {}

_MTAX.__index = _MTAX

function _MTAX:New()
    local Instance = setmetatable({}, self)
    return Instance
end

function _MTAX:Init()
    self.List = {}
    self.Elements = {}
    self.LastId = 0
    self.RemovalsByModel = {}
end

---@param Value number
---@param Limit? number
---@return number|nil
function _MTAX:Finite(Value, Limit)
    Value = tonumber(Value)
    if not Value or Value ~= Value or math.abs(Value) > Limit then
        return nil
    end

    return Value
end

---@param Value number
---@param Least number
---@param Most number
---@param Fallback table
---@return table|number
function _MTAX:Whole(Value, Least, Most, Fallback)
    Value = self:Finite(Value, 1e9)
    if not Value then
        return Fallback
    end

    return math.floor(math.max(Least, math.min(Most, Value)))
end

---@param Value number
---@param Limit? number
---@return string
function _MTAX:Text(Value, Limit)
    if type(Value) ~= "string" then
        return ""
    end

    return Value:gsub("%c", ""):sub(1, Limit)
end

---@param Element? Element
---@param Item table
function _MTAX:SetModelScale(Element, Item)
    setObjectScale(Element, Item.sx, Item.sy, Item.sz)
end

---@param Element? Element
---@param Item table
function _MTAX:Dress(Element, Item)
    local Extra = Item.attributes
    setElementInterior(Element, Item.interior)
    setElementDimension(Element, Item.dimension)
    setElementAlpha(Element, self:Whole(Extra.alpha, 0, 255, 255))
    setElementCollisionsEnabled(Element, Extra.collisions ~= "false")
end

---@param Element? Element
---@param Item table
function _MTAX:DressObject(Element, Item)
    local Extra = Item.attributes
    self:Dress(Element, Item)
    self:SetModelScale(Element, Item)
    setElementDoubleSided(Element, Extra.doublesided == "true")
    setElementFrozen(Element, Extra.frozen == "true")
    if Extra.breakable then
        setObjectBreakable(Element, Extra.breakable == "true")
    end
end

---@param Item table
---@return Element
function _MTAX:BuildObject(Item)
    local Element = createObject(Item.model, Item.x, Item.y, Item.z, Item.rx, Item.ry, Item.rz)
    if Element then
        self:DressObject(Element, Item)
    end

    return Element
end

---@param Item table
---@return boolean|Element
function _MTAX:BuildVehicle(Item)
    local Extra = Item.attributes
    local Element = createVehicle(
        Item.model, Item.x, Item.y, Item.z, Item.rx, Item.ry, Item.rz, Extra.plate or "", false,
        self:Whole(Extra.variant1, 0, 255, 255), self:Whole(Extra.variant2, 0, 255, 255)
    )

    if not Element then
        return false
    end

    self:Dress(Element, Item)
    setElementFrozen(Element, true)
    setVehicleDamageProof(Element, true)
    local Colors = {}
    for Channel in tostring(Extra.color or ""):gmatch("%d+") do
        Colors[#Colors + 1] = math.min(255, tonumber(Channel))
    end

    if #Colors >= 3 then
        setVehicleColor(Element, table.unpack(Colors, 1, math.min(12, #Colors)))
    end

    if Extra.paintjob then
        setVehiclePaintjob(Element, self:Whole(Extra.paintjob, 0, 3, 3))
    end

    for Upgrade in tostring(Extra.upgrades or ""):gmatch("%d+") do
        addVehicleUpgrade(Element, tonumber(Upgrade))
    end

    return Element
end

---@param Item table
---@return boolean|Element
function _MTAX:BuildPed(Item)
    local Element = createPed(Item.model, Item.x, Item.y, Item.z, Item.rz)
    if not Element then
        return false
    end

    self:Dress(Element, Item)
    setElementFrozen(Element, true)
    return Element
end

---@param Item table
---@return boolean|Element
function _MTAX:BuildPickup(Item)
    local Extra = Item.attributes
    local Wanted = tostring(Extra.type or "health"):lower()
    local Kind = PICKUP_KINDS[Wanted] or tonumber(Wanted) and 2
    if not Kind then
        return false
    end

    local Amount = self:Finite(Extra.amount, 9999) or 100
    local Given = Kind == 3 and Item.model or Kind == 2 and tonumber(Wanted) or math.max(0, math.min(100, Amount))
    local Element = createPickup(
        Item.x,
        Item.y,
        Item.z,
        Kind,
        Given,
        self:Whole(Extra.respawn, 3000, 86400000, 10000),
        Amount
    )
    if Element then
        setElementInterior(Element, Item.interior)
        setElementDimension(Element, Item.dimension)
    end

    return Element
end

---@param Item table
---@return Element
function _MTAX:BuildMarker(Item)
    local Extra = Item.attributes
    local Red, Green, Blue, Alpha = Types:Color(Extra.color, { 0, 0, 255, 255 })
    local Element = createMarker(Item.x, Item.y, Item.z, Extra.type or "checkpoint", Item.sx, Red, Green, Blue, Alpha)
    if Element then
        setElementInterior(Element, Item.interior)
        setElementDimension(Element, Item.dimension)
    end

    return Element
end

---@param Item table
---@return Element
function _MTAX:BuildBlip(Item)
    local Extra = Item.attributes
    local Red, Green, Blue, Alpha = Types:Color(Extra.color, { 255, 0, 0, 255 })
    local Element = createBlip(
        Item.x, Item.y, Item.z, self:Whole(Extra.icon, 0, 63, 0), self:Whole(Extra.size, 0, 25, 2), Red, Green,
        Blue, Alpha, self:Whole(Extra.ordering, -32768, 32767, 0),
        self:Whole(Extra.visibleDistance, 0, 65535, 16383)
    )

    if Element then
        setElementInterior(Element, Item.interior)
        setElementDimension(Element, Item.dimension)
    end

    return Element
end

---@param Item table
---@return Element
function _MTAX:BuildWater(Item)
    local Corners = {}
    for _, Point in ipairs(Item.points) do
        Corners[#Corners + 1] = Item.x + Point[1]
        Corners[#Corners + 1] = Item.y + Point[2]
        Corners[#Corners + 1] = Item.z + Point[3]
    end

    Corners[#Corners + 1] = Item.attributes.shallow == "true"
    local Element = createWater(table.unpack(Corners))
    if Element then
        setElementDimension(Element, Item.dimension)
    end

    return Element
end

---@param Item table
---@return boolean
function _MTAX:BuildRemoval(Item)
    for _, Id in ipairs(self.RemovalsByModel[Item.model] or {}) do
        local Other = self.List[Id]
        if Other and Id ~= Item.id
            and getDistanceBetweenPoints3D(Other.x, Other.y, Other.z, Item.x, Item.y, Item.z) < SAME_PLACE
        then
            return false
        end
    end

    removeWorldModel(Item.model, Item.radius, Item.x, Item.y, Item.z, Item.interior)
    if Item.lodModel > 0 then
        removeWorldModel(Item.lodModel, Item.radius, Item.x, Item.y, Item.z, Item.interior)
    end

    self.RemovalsByModel[Item.model] = self.RemovalsByModel[Item.model] or {}
    table.insert(self.RemovalsByModel[Item.model], Item.id)
    return true
end

---@param Item table
function _MTAX:BuildItem(Item)
    return self[BUILDERS[Item.type]](self, Item)
end

---@param Item table
function _MTAX:ForgetRemoval(Item)
    local Ids = self.RemovalsByModel[Item.model] or {}
    for Index, Id in ipairs(Ids) do
        if Id == Item.id then
            table.remove(Ids, Index)
            break
        end
    end
end

---@param Item table
function _MTAX:Discard(Item)
    if Item.type == "removal" then
        restoreWorldModel(Item.model, Item.radius, Item.x, Item.y, Item.z, Item.interior)
        if Item.lodModel > 0 then
            restoreWorldModel(Item.lodModel, Item.radius, Item.x, Item.y, Item.z, Item.interior)
        end

        self:ForgetRemoval(Item)
    elseif isElement(self.Elements[Item.id]) then
        destroyElement(self.Elements[Item.id])
    end

    self.Elements[Item.id] = nil
end

---@param Item table
---@return boolean
function _MTAX:Raise(Item)
    local Element = self:BuildItem(Item)
    if not Element then
        return false
    end

    if Item.type ~= "removal" then
        self.Elements[Item.id] = Element
        setElementData(Element, "mapeditor", Item.id)
    end

    return true
end

---@param A table
---@param B table
---@return boolean
function _MTAX:SameExtras(A, B)
    if A.model ~= B.model or A.interior ~= B.interior or A.dimension ~= B.dimension then
        return false
    end

    for Key, Value in pairs(A.attributes) do
        if B.attributes[Key] ~= Value then
            return false
        end
    end

    for Key in pairs(B.attributes) do
        if A.attributes[Key] == nil then
            return false
        end
    end

    return true
end

---@param Before table
---@param After? table
---@return boolean
function _MTAX:Adjust(Before, After)
    local Element = self.Elements[After.id]
    if not isElement(Element) or Before.type ~= After.type then
        return false
    end

    local Extras = self:SameExtras(Before, After)

    if After.type == "object" then
        if Before.model ~= After.model or Before.attributes.breakable ~= After.attributes.breakable then
            return false
        end

        setElementPosition(Element, After.x, After.y, After.z)
        setElementRotation(Element, After.rx, After.ry, After.rz)
        if not Extras then
            self:DressObject(Element, After)
        elseif Before.sx ~= After.sx or Before.sy ~= After.sy or Before.sz ~= After.sz then
            self:SetModelScale(Element, After)
        end

        return true
    end

    if not Extras or After.type == "water" then
        return false
    end

    if After.type == "vehicle" then
        setElementPosition(Element, After.x, After.y, After.z)
        setElementRotation(Element, After.rx, After.ry, After.rz)
        return true
    end

    if Before.rz ~= After.rz or Before.sx ~= After.sx then
        return false
    end

    return setElementPosition(Element, After.x, After.y, After.z)
end

---@param Id number
---@param Value number
---@return boolean
function _MTAX:Put(Id, Value)
    local Before = self.List[Id]
    if Before and Value and Before.type ~= "removal" and self:Adjust(Before, Value) then
        self.List[Id] = Value
        return true
    end

    if Before then
        self:Discard(Before)
    end

    self.List[Id] = nil
    if Value and not self:Raise(Value) then
        if Before and self:Raise(Before) then
            self.List[Id] = Before
        end

        return false
    end

    self.List[Id] = Value
    return true
end

---@return number
function _MTAX:NewId()
    self.LastId = self.LastId + 1
    return self.LastId
end

---@param Given table
---@return table
function _MTAX:CleanAttributes(Given)
    local Attributes, Total = {}, 0
    for Key, Value in pairs(type(Given) == "table" and Given or {}) do
        local Kind = type(Value)
        if type(Key) == "string" and Key:match("^[%a_][%w_%-:%.]*$") and #Key <= NAME_LIMIT and not RESERVED[Key]
            and (Kind == "string" or Kind == "number" or Value == true) and Total < ATTRIBUTE_LIMIT
        then
            Attributes[Key] = self:Text(tostring(Value), TEXT_LIMIT)
            Total = Total + 1
        end
    end

    return Attributes
end

---@param Given table
---@return table|nil
function _MTAX:CleanPoints(Given)
    local Points = {}
    for Index = 1, 4 do
        local Point = type(Given) == "table" and Given[Index]
        if type(Point) ~= "table" then
            break
        end

        local X, Y, Z =
            self:Finite(Point[1], COORDINATE_LIMIT),
            self:Finite(Point[2], COORDINATE_LIMIT),
            self:Finite(Point[3], COORDINATE_LIMIT)
        if not X or not Y or not Z then
            return nil
        end

        Points[Index] = { X, Y, Z }
    end

    return #Points >= 3 and Points or nil
end

---@param Raw table
---@param Id number
---@return table|nil
function _MTAX:Clean(Raw, Id)
    if type(Raw) ~= "table" or not BUILDERS[Raw.type] then
        return nil
    end

    local Item = {
        id = Id,
        type = Raw.type,
        name = self:Text(Raw.name, NAME_LIMIT),
        group = self:Text(Raw.group, NAME_LIMIT),
        locked = Raw.locked == true,
        interior = self:Whole(Raw.interior, Raw.type == "removal" and -1 or 0, 255, Raw.type == "removal" and -1 or 0),
        dimension = self:Whole(Raw.dimension, -1, 65535, 0),
        attributes = self:CleanAttributes(Raw.attributes),
    }

    for _, Key in ipairs({ "x", "y", "z" }) do
        Item[Key] = self:Finite(Raw[Key], COORDINATE_LIMIT)
        if not Item[Key] then
            return nil
        end
    end

    for _, Key in ipairs({ "rx", "ry", "rz" }) do
        Item[Key] = (self:Finite(Raw[Key], 1e6) or 0) % 360
    end

    for _, Key in ipairs({ "sx", "sy", "sz" }) do
        Item[Key] = math.max(SCALE_MIN, math.min(SCALE_MAX, self:Finite(Raw[Key], 1e6) or 1))
    end

    local Model = self:Finite(Raw.model, 65535)
    if Model and Model >= 0 then
        Item.model = math.floor(Model)
    end

    if Types.Models[Item.type] and not Item.model then
        return nil
    end

    if Item.type == "removal" then
        Item.lodModel = self:Whole(Raw.lodModel, 0, 65535, 0)
        Item.radius = math.max(0.01, math.min(RADIUS_MAX, self:Finite(Raw.radius, 1e6) or DEFAULT_RADIUS))
    elseif Item.type == "water" then
        Item.points = self:CleanPoints(Raw.points)
        if not Item.points then
            return nil
        end
    end

    return Item
end

---@param Kind? string
---@return table
function _MTAX:Sorted(Kind)
    local Rows = {}
    for _, Item in pairs(self.List) do
        if not Kind or Item.type == Kind then
            Rows[#Rows + 1] = Item
        end
    end

    table.sort(Rows, function(A, B)
        return A.id < B.id
    end)
    return Rows
end

---@return table
function _MTAX:Count()
    local Counts = {}
    for _, Item in pairs(self.List) do
        Counts[Item.type] = (Counts[Item.type] or 0) + 1
    end

    return Counts
end

function _MTAX:Clear()
    local Removals = self:Sorted("removal")
    if #Removals > SINGLE_RESTORE_LIMIT then
        restoreAllWorldModels()
        for _, Item in ipairs(Removals) do
            self.List[Item.id] = nil
        end

        outputDebugString(Language.Text.BigMap)
    end

    for _, Item in ipairs(self:Sorted()) do
        self:Discard(Item)
    end

    self.List, self.Elements, self.RemovalsByModel = {}, {}, {}
end

Items = _MTAX:New()

Items:Init()
