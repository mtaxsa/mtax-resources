---@alias Element userdata

local PREFERENCES = "@preferencias.json"

local _MTAX = {}

_MTAX.__index = _MTAX

function _MTAX:New()
    local Instance = setmetatable({}, self)
    return Instance
end

function _MTAX:Init()
    self.Shortcuts = nil
    self.Page = nil
    self.Language = nil
    self:ReadLanguage()
end

---@return table|nil
function _MTAX:Read()
    if not fileExists(PREFERENCES) then
        return
    end

    local File = fileOpen(PREFERENCES)
    if not File then
        return
    end

    local Saved = fromJSON(fileRead(File, fileGetSize(File)) or "")
    fileClose(File)
    return type(Saved) == "table" and Saved or nil
end

--- Read as the resource starts: some notices come before the editor opens
function _MTAX:ReadLanguage()
    local Saved = self:Read()
    if Saved and Language:Use(Saved.language) then
        self.Language = Saved.language
    end
end

function _MTAX:Load()
    Shortcuts:Usual()
    local Saved = self:Read()
    if not Saved then
        return
    end

    for Id, Chords in pairs(type(Saved.shortcuts) == "table" and Saved.shortcuts or {}) do
        if Shortcuts.Chords[Id] and type(Chords) == "table" then
            Shortcuts.Chords[Id] = { (Chords[1] or ""):lower(), Chords[2] and Chords[2]:lower() }
        end
    end

    self.Shortcuts = Saved.shortcuts
    self.Page = type(Saved.page) == "table" and Saved.page or nil
    for Key, Value in pairs(type(Saved.tool) == "table" and Saved.tool or {}) do
        if type(Gizmo.Tool[Key]) == type(Value) then
            Gizmo.Tool[Key] = Value
        end
    end

    Camera.Speed = tonumber(Saved.speed) or Camera.Speed
    Camera.Sensitivity = tonumber(Saved.sensitivity) or Camera.Sensitivity
    FarView:Set({ far = tonumber(Saved.far), fog = Saved.fog })
    Shortcuts:Rebuild()
end

function _MTAX:Save()
    local File = fileCreate(PREFERENCES)
    if not File then
        return
    end

    fileWrite(File, toJSON({
        language = self.Language,
        shortcuts = self.Shortcuts,
        page = self.Page,
        tool = Gizmo.Tool,
        speed = Camera.Speed,
        sensitivity = Camera.Sensitivity,
        far = FarView.Far,
        fog = FarView.Fog,
    }))

    fileClose(File)
end

Preferences = _MTAX:New()

Preferences:Init()
