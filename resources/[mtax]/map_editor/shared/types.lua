---@alias Element userdata

local _MTAX = {}

_MTAX.__index = _MTAX

function _MTAX:New()
    local Instance = setmetatable({}, self)
    return Instance
end

function _MTAX:Init()
    self.Models = { object = true, vehicle = true, ped = true, removal = true }
    self.Scales = { object = true, marker = true }
    self.Turns = { object = true, vehicle = true, ped = true }
    self.TransformKeys = { "x", "y", "z", "rx", "ry", "rz", "sx", "sy", "sz" }
end

---@param Item table
---@return table
function _MTAX:Copy(Item)
    local Copy = {}
    for Key, Value in pairs(Item) do
        Copy[Key] = Value
    end

    Copy.attributes = {}
    for Key, Value in pairs(Item.attributes or {}) do
        Copy.attributes[Key] = Value
    end

    return Copy
end

---@param Text string
---@param Fallback table
---@return any
---@return any
---@return any
---@return number|nil
function _MTAX:Color(Text, Fallback)
    local Digits = type(Text) == "string" and Text:match("^#(%x+)$")
    if not Digits then
        return table.unpack(Fallback)
    end

    if #Digits <= 4 then
        Digits = Digits:gsub(".", "%0%0")
    end

    local Red, Green, Blue, Alpha = Digits:match("^(%x%x)(%x%x)(%x%x)(%x?%x?)$")
    if not Red then
        return table.unpack(Fallback)
    end

    return tonumber(Red, 16), tonumber(Green, 16), tonumber(Blue, 16), tonumber(Alpha, 16) or 255
end

Types = _MTAX:New()

Types:Init()
