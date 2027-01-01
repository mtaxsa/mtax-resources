local FALLBACK = "en-US"

local _MTAX = {}

_MTAX.__index = _MTAX

function _MTAX:New()
    local Instance = setmetatable({}, self)
    return Instance
end

function _MTAX:Init()
    if not self:Use(Config.Language) then
        self:Use(FALLBACK)
    end
end

---@param Code any
---@return boolean
function _MTAX:Use(Code)
    local Locale = Locales[Code]
    if not Locale then
        return false
    end

    self.Code = Code
    self.Groups = Locale.Groups
    self.Actions = Locale.Actions
    self.Types = Locale.Types
    self.Pickups = Locale.Pickups
    self.Markers = Locale.Markers
    self.Doing = Locale.Doing
    self.Letters = Locale.Letters
    self.Text = Locale.Text
    return true
end

Language = _MTAX:New()

Language:Init()
