---@alias Element userdata

local PICKUP_KINDS = { health = 0, armor = 1, custom = 3 }

local LINES = {
    object = "ObjectLine",
    vehicle = "VehicleLine",
    ped = "PedLine",
    pickup = "PickupLine",
    marker = "MarkerLine",
    blip = "BlipLine",
    water = "WaterLine",
    removal = "RemovalLine",
}

local _MTAX = {}

_MTAX.__index = _MTAX

function _MTAX:New()
    local Instance = setmetatable({}, self)
    return Instance
end

function _MTAX:Init()

end

---@param Value number
---@return string
function _MTAX:Short(Value)
    local Text = ("%.3f"):format(Value):gsub("%.?0+$", "")
    return Text == "-0" and "0" or Text
end

---@param ... any
---@return string
function _MTAX:Joined(...)
    local Parts = {}
    for Index, Value in ipairs({ ... }) do
        Parts[Index] = type(Value) == "string" and ("%q"):format(Value) or self:Short(Value)
    end

    return table.concat(Parts, ", ")
end

---@param Name string
---@param ... any
---@return string
function _MTAX:Called(Name, ...)
    return Name .. "(" .. self:Joined(...) .. ")"
end

---@param Item table
---@return string
function _MTAX:Place(Item)
    return self:Joined(Item.x, Item.y, Item.z)
end

---@param Item table
---@return string
function _MTAX:Turn(Item)
    return self:Joined(Item.rx, Item.ry, Item.rz)
end

---@param Item table
---@return string
function _MTAX:Both(Item)
    return self:Joined(Item.x, Item.y, Item.z, Item.rx, Item.ry, Item.rz)
end

---@param Item table
---@return string
function _MTAX:ObjectLine(Item)
    return self:Called("createObject", Item.model, Item.x, Item.y, Item.z, Item.rx, Item.ry, Item.rz)
end

---@param Item table
---@return string
function _MTAX:VehicleLine(Item)
    return self:Called("createVehicle", Item.model, Item.x, Item.y, Item.z, Item.rx, Item.ry, Item.rz)
end

---@param Item table
---@return string
function _MTAX:PedLine(Item)
    return self:Called("createPed", Item.model, Item.x, Item.y, Item.z, Item.rz)
end

---@param Item table
---@return string
function _MTAX:PickupLine(Item)
    local Wanted, Amount = Item.attributes.type or "health", tonumber(Item.attributes.amount) or 100
    local Kind = PICKUP_KINDS[Wanted] or 2
    local Given = Kind == 3 and Item.model or Kind == 2 and tonumber(Wanted) or Amount
    return self:Called(
        "createPickup", Item.x, Item.y, Item.z, Kind, Given, tonumber(Item.attributes.respawn) or 10000, Amount
    )
end

---@param Item table
---@return string
function _MTAX:MarkerLine(Item)
    local Red, Green, Blue, Alpha = Types:Color(Item.attributes.color, { 0, 0, 255, 255 })
    return self:Called(
        "createMarker", Item.x, Item.y, Item.z, Item.attributes.type or "checkpoint", Item.sx, Red, Green, Blue,
        Alpha
    )
end

---@param Item table
---@return string
function _MTAX:BlipLine(Item)
    local Red, Green, Blue, Alpha = Types:Color(Item.attributes.color, { 255, 0, 0, 255 })
    return self:Called(
        "createBlip", Item.x, Item.y, Item.z, tonumber(Item.attributes.icon) or 0,
        tonumber(Item.attributes.size) or 2, Red, Green, Blue, Alpha
    )
end

---@param Item table
---@return string
function _MTAX:WaterLine(Item)
    local Corners = {}
    for _, Point in ipairs(Item.points) do
        for Axis, Base in ipairs({ Item.x, Item.y, Item.z }) do
            Corners[#Corners + 1] = Base + Point[Axis]
        end
    end

    return self:Called("createWater", table.unpack(Corners))
end

---@param Item table
---@return string
function _MTAX:RemovalLine(Item)
    return self:Called("removeWorldModel", Item.model, Item.radius, Item.x, Item.y, Item.z)
end

---@param Item table
---@return string
function _MTAX:Line(Item)
    return self[LINES[Item.type]](self, Item)
end

Coordinates = _MTAX:New()

Coordinates:Init()
