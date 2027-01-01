---@alias Element userdata

local _MTAX = {}

_MTAX.__index = _MTAX

function _MTAX:New()
    local Instance = setmetatable({}, self)
    return Instance
end

function _MTAX:Init()
    self.ByChord = {}
    self.Chords = {}
    self.Capturing = nil
end

function _MTAX:Rebuild()
    self.ByChord = {}
    for _, Action in ipairs(Config.Actions) do
        for _, Chord in ipairs(self.Chords[Action.Id]) do
            if Chord ~= "" and not self.ByChord[Chord] then
                self.ByChord[Chord] = Action.Id
            end
        end
    end
end

function _MTAX:Usual()
    for _, Action in ipairs(Config.Actions) do
        self.Chords[Action.Id] = { Action.Keys[1] or "", Action.Keys[2] }
    end

    Preferences.Shortcuts = nil
    self:Rebuild()
end

---@param Key string
---@return string
function _MTAX:ChordOf(Key)
    local Ctrl = getKeyState("lctrl") or getKeyState("rctrl")
    local Shift = getKeyState("lshift") or getKeyState("rshift")
    local Alt = getKeyState("lalt")
    return (Ctrl and "ctrl+" or "") .. (Shift and "shift+" or "") .. (Alt and "alt+" or "") .. Key
end

---@param Id number
---@param Chord string
function _MTAX:Change(Id, Chord)
    if not self.Chords[Id] then
        return
    end

    for Other, Chords in pairs(self.Chords) do
        for Index = #Chords, 1, -1 do
            if Chords[Index] == Chord and Chord ~= "" then
                if Index == 1 then
                    Chords[1] = ""
                else
                    table.remove(Chords, Index)
                end

                Preferences.Shortcuts = Preferences.Shortcuts or {}
                Preferences.Shortcuts[Other] = Chords
            end
        end
    end

    self.Chords[Id] = { Chord }
    Preferences.Shortcuts = Preferences.Shortcuts or {}
    Preferences.Shortcuts[Id] = { Chord }
    self:Rebuild()
    Preferences:Save()
end

---@return table
function _MTAX:List()
    local List = {}
    for Index, Action in ipairs(Config.Actions) do
        List[Index] = {
            id = Action.Id,
            name = Language.Actions[Action.Id],
            group = Language.Groups[Action.Group],
            keys = self.Chords[Action.Id],
        }
    end

    return List
end

Shortcuts = _MTAX:New()

Shortcuts:Init()
