---@alias Element userdata

local HUD_COMPONENTS = {
    "ammo", "weapon", "health", "breath", "armour", "money", "vehicle_name", "area_name", "radar", "clock",
    "radio", "wanted", "crosshair",
}

local _MTAX = {}

_MTAX.__index = _MTAX

function _MTAX:New()
    local Instance = setmetatable({}, self)
    return Instance
end

function _MTAX:Init()
    self.Active = false
    self.Testing = false
    self.MapName = ""
    self.Clock = nil
    self.HiddenHud = {}
    self.CursorAlpha = 255

    --- Kept to be removed later
    self.BackHandler = function() self:ComeBack() end
    self.DamageHandler = function() self:Damage() end
    self.KeyHandler = function(...) Input:Key(...) end
    self.EscapeHandler = function() Input:Escape() end
    self.Handlers = {
        { "onClientPreRender", function(Milliseconds) Input:PreRender(Milliseconds) end },
        { "onClientRender", function() Overlay:Render() end },
        { "onClientCursorMove", function(_, _, X, Y) Input:CursorMove(X, Y) end },
        { "onClientRestore", function() Overlay:Restore() end },
    }

    --- Add Events
    addEventHandler("onClientResourceStop", resourceRoot, function() self:ResourceStop() end)
end

function _MTAX:ComeBack()
    if self.Testing then
        Server.request(false, "resume")
    end
end

---@param On boolean
function _MTAX:SetTesting(On)
    if On == self.Testing then
        return
    end

    self.Testing = On
    Input.BackWithKey = not On and getKeyState("f5")
    if On then
        bindKey("f5", "down", self.BackHandler)
    else
        unbindKey("f5", "down", self.BackHandler)
    end

    Page:Send("testing", { on = On })
end

function _MTAX:Damage()
    cancelEvent()
end

---@return table
function _MTAX:ReadClock()
    local Hour, Minute = getTime()
    return {
        hour = Hour,
        minute = Minute,
        weather = (getWeather()),
        frozen = self.Clock and self.Clock.frozen or false,
    }
end

function _MTAX:Start()
    Input.Held, Input.Hover, Input.Press, Area.Now, Input.Look, Page.Sent = {}, nil, nil, nil, nil, {}
    Page.SelectionDirty = true
    Adding:Reset()
    for _, Component in ipairs(HUD_COMPONENTS) do
        if isPlayerHudComponentVisible(Component) then
            self.HiddenHud[#self.HiddenHud + 1] = Component
            setPlayerHudComponentVisible(Component, false)
        end
    end

    showCursor(true, true)
    for _, Entry in ipairs(self.Handlers) do
        addEventHandler(Entry[1], root, Entry[2])
    end

    addEventHandler("onClientPlayerDamage", localPlayer, self.DamageHandler)
    Overlay:Restore()
    Input:SetSight(Input.Sight)
    FarView:Start()
end

function _MTAX:Stop()
    Nudge:Finish()
    FarView:Stop()
    Bare:Stop()
    Gizmo:Cancel()
    Placing:Cancel()
    Scene:Abandon()
    for _, Entry in ipairs(self.Handlers) do
        removeEventHandler(Entry[1], root, Entry[2])
    end

    removeEventHandler("onClientPlayerDamage", localPlayer, self.DamageHandler)
    Input.Look, Area.Now, Input.Press = nil, nil, nil
    setNuiFocus(false, false)
    showCursor(false)
    setCursorAlpha(self.CursorAlpha)
    for _, Component in ipairs(self.HiddenHud) do
        setPlayerHudComponentVisible(Component, true)
    end

    self.HiddenHud = {}
    setCameraTarget(localPlayer)
end

---@param Kind? string
---@return table
function _MTAX:CatalogOf(Kind)
    local List = {}
    if Kind == "vehicle" then
        for Model = 400, 611 do
            local Name = getVehicleNameFromModel(Model)
            if Name and Name ~= "" then
                List[#List + 1] = { id = Model, name = Name }
            end
        end
    elseif Kind == "ped" then
        for _, Model in ipairs(getValidPedModels(false) or {}) do
            List[#List + 1] = { id = math.floor(Model), name = Language.Text.Person:format(math.floor(Model)) }
        end
    end

    local Registered = {}
    for _, Name in ipairs(getRegisteredModels(Kind) or {}) do
        local Info = getModelInfo(Name)
        if Info then
            Registered[#Registered + 1] = { id = Info.id, name = Name }
        end
    end

    return { stock = List, registered = Registered }
end

function _MTAX:Enter()
    if self.Active then
        return
    end

    self.Active, Input.Sight = true, false
    Preferences:Load()
    self.CursorAlpha = getCursorAlpha()
    self.Clock = self:ReadClock()
    self.Clock.duration = getMinuteDuration()
    Camera:Start()
    addEventHandler("onClientKey", root, self.KeyHandler, true, "high")
    addEventHandler("onClientPauseMenuOpen", root, self.EscapeHandler)
    Page:Send("enter", {
        language = Language.Code,
        actions = Shortcuts:List(),
        preferences = Preferences.Page or {},
        clock = self:ReadClock(),
        vehicles = self:CatalogOf("vehicle"),
        people = self:CatalogOf("ped"),
        objects = self:CatalogOf("object"),
        interior = getElementInterior(localPlayer),
        dimension = getElementDimension(localPlayer),
    })

    self:Start()
end

function _MTAX:Leave()
    if not self.Active then
        return
    end

    if not self.Testing then
        self:Stop()
    end

    self:SetTesting(false)
    self.Active = false
    removeEventHandler("onClientKey", root, self.KeyHandler)
    removeEventHandler("onClientPauseMenuOpen", root, self.EscapeHandler)
    Preferences:Save()
    setMinuteDuration(self.Clock.duration)
    setTime(self.Clock.hour, self.Clock.minute)
    setWeather(self.Clock.weather)
    for Id in pairs(Scene.Hidden) do
        Scene:SetHidden({ Id }, false)
    end

    Scene:Reset()
    Page:Send("leave")
end

---@param State table
function _MTAX:State(State)
    self.MapName = State.name
    Page:Send("state", State)
end

function _MTAX:Reset()
    Gizmo:Cancel()
    Scene:SetHidden(Actions:HiddenIds(), false)
    Scene:Reset()
    Page:Changed()
    Page:Send("items", { rows = {}, gone = {}, reset = true })
end

---@param Rows table
---@param Gone table
function _MTAX:Items(Rows, Gone)
    if not self.Active then
        return
    end

    Scene:Receive(Rows, Gone)
    Page:Changed()
    Page:SendRows(Rows, Gone)
end

---@param Token number
---@param Created number
---@param Refused number
---@param Stale table
function _MTAX:Done(Token, Created, Refused, Stale)
    for _, Id in ipairs(Stale) do
        Scene:Settle(Id)
    end

    Scene:Answered(Token, Created, Refused)
    Page:Changed()
    if Refused > 0 then
        Page:Notify(Refused == 1 and Language.Text.OneRefused or Language.Text.ManyRefused:format(Refused), "error")
    end
end

function _MTAX:Opened()
    local Item = select(2, next(Scene.List))
    if Item then
        Camera:Frame({ Item.x, Item.y, Item.z }, 25)
    end
end

function _MTAX:Test()
    if not self.Active or self.Testing then
        return
    end

    self:Stop()
    self:SetTesting(true)
end

function _MTAX:Resume()
    if not self.Active then
        return self:Enter()
    end

    self:SetTesting(false)
    self:Start()
end

function _MTAX:ResourceStop()
    self:Leave()
    FarView:Stop(true)
end

Main = _MTAX:New()

Main:Init()

--- Tunnel

Client.enter = function()
    Main:Enter()
end

Client.leave = function()
    Main:Leave()
end

Client.notify = function(Key, Kind, ...)
    Page:Notify(Language.Text[Key]:format(...), Kind)
end

Client.state = function(State)
    Main:State(State)
end

Client.maps = function(List)
    Page:Send("maps", List)
end

Client.autosaved = function()
    Page:Send("autosaved")
end

Client.ask = function(Kind, Name)
    Page:Send("ask", { kind = Kind, name = Name })
end

Client.reset = function()
    Main:Reset()
end

Client.items = function(Rows, Gone)
    Main:Items(Rows, Gone)
end

Client.done = function(Token, Created, Refused, Stale)
    Main:Done(Token, Created, Refused, Stale)
end

Client.opened = function()
    Main:Opened()
end

Client.test = function()
    Main:Test()
end

Client.resume = function()
    Main:Resume()
end
