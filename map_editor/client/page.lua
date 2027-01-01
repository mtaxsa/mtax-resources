---@alias Element userdata

local INSPECT_LIMIT = 500

local CALLBACKS = {
    layout = "LayoutCallback",
    scale = "ScaleCallback",
    attention = "AttentionCallback",
    action = "ActionCallback",
    functionKey = "FunctionKeyCallback",
    choose = "ChooseCallback",
    go = "GoCallback",
    place = "PlaceCallback",
    stopPlacing = "StopPlacingCallback",
    swapModel = "SwapModelCallback",
    number = "NumberCallback",
    set = "SetCallback",
    rename = "RenameCallback",
    regroup = "RegroupCallback",
    hide = "HideCallback",
    lock = "LockCallback",
    restore = "RestoreCallback",
    bring = "BringCallback",
    clear = "ClearCallback",
    tool = "ToolCallback",
    arrange = "ArrangeCallback",
    copies = "CopiesCallback",
    review = "ReviewCallback",
    fixDoubles = "FixDoublesCallback",
    file = "FileCallback",
    world = "WorldCallback",
    realm = "RealmCallback",
    shortcut = "ShortcutCallback",
    preferences = "PreferencesCallback",
    language = "LanguageCallback",
    clipboard = "ClipboardCallback",
    leave = "LeaveCallback",
}

local COPIES = { row = "Row", circle = "Circle", scatter = "Scatter" }

local _MTAX = {}

_MTAX.__index = _MTAX

function _MTAX:New()
    local Instance = setmetatable({}, self)
    return Instance
end

function _MTAX:Init()
    self.Sent = {}
    self.SelectionDirty = true

    --- Register Nui
    for Name, Method in pairs(CALLBACKS) do
        registerNuiCallback(Name, function(Data, Callback)
            Callback({ ok = true })

            if Main.Active and not Main.Testing then
                self[Method](self, Data)
            end
        end)
    end
end

---@param Kind? string
---@param Data? table
function _MTAX:Send(Kind, Data)
    sendNuiMessage({ action = Kind, data = Data or {} })
end

---@param Kind? string
---@param Data table
---@param Signature string
function _MTAX:SendOnce(Kind, Data, Signature)
    if self.Sent[Kind] == Signature then
        return
    end

    self.Sent[Kind] = Signature
    self:Send(Kind, Data)
end

---@param Text string
---@param Kind? string
function _MTAX:Notify(Text, Kind)
    self:Send("toast", { text = Text, kind = Kind or "info" })
end

---@param Ok boolean
---@param Reason string
function _MTAX:Report(Ok, Reason)
    if Reason then
        self:Notify(Reason, Ok and "success" or "error")
    end
end

--- Items

---@param Item table
---@return table
function _MTAX:Row(Item)
    return {
        id = Item.id,
        type = Item.type,
        name = Item.name,
        label = Scene:ItemLabel(Item),
        model = Item.model or 0,
        group = Item.group,
        locked = Item.locked == true,
        hidden = Scene.Hidden[Item.id] == true,
    }
end

---@param Rows table
---@param Gone? table
---@param Reset? boolean
function _MTAX:SendRows(Rows, Gone, Reset)
    local List = {}
    for Index, Item in ipairs(Rows) do
        List[Index] = self:Row(Item)
    end

    self:Send("items", { rows = List, gone = Gone or {}, reset = Reset or false })
end

--- Sends again what carries names, after the language changed
function _MTAX:Relabel()
    local Rows = {}
    for _, Item in pairs(Scene.List) do
        Rows[#Rows + 1] = Item
    end

    Scene.Names = {}
    self.Sent = {}
    self:Send("shortcuts", { list = Shortcuts:List() })
    self:Send("people", Main:CatalogOf("ped"))
    self:SendRows(Rows)
    self:Changed()
end

---@param Subjects table
---@return table
function _MTAX:SharedValues(Subjects)
    local Lead, Mixed = Subjects[#Subjects].item, {}
    local Keys = { "interior", "dimension", "locked", "group", "model", "type" }
    for Index, Subject in ipairs(Subjects) do
        if Index > INSPECT_LIMIT then
            break
        end

        for _, Key in ipairs(Keys) do
            if Subject.item[Key] ~= Lead[Key] then
                Mixed[Key] = true
            end
        end

        for Key, Value in pairs(Subject.item.attributes) do
            if Lead.attributes[Key] ~= Value then
                Mixed["@" .. Key] = true
            end
        end

        for Key in pairs(Lead.attributes) do
            if Subject.item.attributes[Key] == nil then
                Mixed["@" .. Key] = true
            end
        end
    end

    return Mixed
end

---@return table
function _MTAX:Inspect()
    local Lead = Scene:Leading()
    if not Lead then
        return { count = 0, ids = {} }
    end

    local Ids = {}
    for _, Subject in ipairs(Scene.Chosen) do
        if Subject.kind == "item" then
            Ids[#Ids + 1] = Subject.id
        end
    end

    local Width, Depth, Height = Geometry:ItemSize(Lead.item, Lead.element)
    local Item = Types:Copy(Lead.item)
    Item.label, Item.typeName = Scene:ItemLabel(Item), Language.Types[Item.type]
    return {
        count = #Scene.Chosen,
        items = #Ids,
        ids = Ids,
        kind = Lead.kind,
        id = Lead.id or 0,
        item = Item,
        size = { Width, Depth, Height },
        mixed = self:SharedValues(Scene.Chosen),
    }
end

function _MTAX:SendSelection()
    self.SelectionDirty = false
    self:Send("selection", self:Inspect())
end

function _MTAX:Changed()
    self.SelectionDirty = true
end

function _MTAX:SendMode()
    local Hold = Placing.Now
    local Mode = {
        tool = Gizmo.Tool.mode,
        own = Gizmo.Tool.own,
        snap = Gizmo.Tool.snap,
        snapTo = Gizmo.Tool.snapTo,
        step = Gizmo.Tool.step,
        turnStep = Gizmo.Tool.turnStep,
        pivot = Gizmo.Tool.pivot,
        slide = Gizmo.Tool.slide,
        lean = Gizmo.Tool.lean,
        sight = Input.Sight,
        passThrough = Scene.PassThrough,
        onlyMap = Gizmo.Tool.onlyMap,
        boxes = Overlay.Show.boxes,
        grid = Overlay.Show.grid,
        ball = Overlay.Show.ball,
        measuring = Input.Ruler.On,
        looking = Input.Look ~= nil,
        speed = math.floor(Camera.Speed * 10 + 0.5) / 10,
        sensitivity = Camera.Sensitivity,
        far = FarView.Far,
        fog = FarView.Fog,
        fresh = Adding:IsFresh(),
        placing = Hold and Hold.Label or "",
        axis = Placing:AxisLabel(),
        holding = Gizmo.Drag ~= nil,
        told = Gizmo.Drag and Gizmo.Drag.Told or "",
    }

    local Parts = {}
    for Key, Value in pairs(Mode) do
        Parts[#Parts + 1] = Key .. "=" .. tostring(Value)
    end

    table.sort(Parts)
    self:SendOnce("mode", Mode, table.concat(Parts, "|"))
end

function _MTAX:SendHover()
    local Subject = not Placing.Now and not Gizmo.Drag and Input.Hover or nil
    if not Subject then
        return self:SendOnce("hover", {}, "")
    end

    local Item = Subject.item
    local Distance = math.floor(getDistanceBetweenPoints3D(Camera.X, Camera.Y, Camera.Z, Item.x, Item.y, Item.z) + 0.5)
    local Label = {
        kind = Subject.kind,
        name = Item.name ~= "" and Item.name or Scene:ItemLabel(Item),
        label = Scene:ItemLabel(Item),
        model = Item.model or 0,
        owner = Subject.owner or "",
        distance = Distance,
    }

    self:SendOnce("hover", Label, Subject.key .. "|" .. Label.name .. "|" .. Label.owner .. "|" .. Distance)
end

function _MTAX:SendLive()
    local Lead = Scene:Leading()
    if not Lead then
        return
    end

    local Item = Lead.item
    self:Send("live", {
        x = Item.x,
        y = Item.y,
        z = Item.z,
        rx = Item.rx,
        ry = Item.ry,
        rz = Item.rz,
        sx = Item.sx,
        sy = Item.sy,
        sz = Item.sz,
    })
end

--- Register Nui

---@param Data table
---@return table
function _MTAX:TemplateOf(Data)
    return {
        type = Data.type,
        model = Data.model and math.floor(Data.model) or nil,
        name = "",
        group = "",
        x = Camera.X,
        y = Camera.Y,
        z = Camera.Z,
        rx = 0,
        ry = 0,
        rz = 0,
        sx = Data.scale or 1,
        sy = Data.scale or 1,
        sz = Data.scale or 1,
        points = Data.points,
        interior = 0,
        dimension = 0,
        attributes = Data.attributes or {},
    }
end

---@param Data table
function _MTAX:LayoutCallback(Data)
    Input.View.left, Input.View.top, Input.View.right, Input.View.bottom = Data.left, Data.top, Data.right, Data.bottom
end

---@param Data table
function _MTAX:ScaleCallback(Data)
    Overlay.Scale = math.max(Config.Scale.Min, math.min(Config.Scale.Max, Data.value))
    Overlay:Resize()
end

---@param Data table
function _MTAX:AttentionCallback(Data)
    Input.View.busy, Input.View.typing, Input.View.listing =
        Data.busy == true, Data.typing == true, Data.listing == true
end

---@param Data table
function _MTAX:ActionCallback(Data)
    if Data.id and Shortcuts.Chords[Data.id] then
        Actions:Run(Data.id)
    end
end

---@param Data table
function _MTAX:FunctionKeyCallback(Data)
    Input:FunctionKey(Data.chord)
end

---@param Data table
function _MTAX:ChooseCallback(Data)
    Scene:ChooseIds(Data.ids, Data.mode or "set")
    self:Changed()
end

---@param Data table
function _MTAX:GoCallback(Data)
    Scene:ChooseIds({ Data.id }, "set")
    self:Changed()
    Actions:Frame()
end

---@param Data table
function _MTAX:PlaceCallback(Data)
    if Gizmo.Drag then
        Gizmo:Cancel()
    end

    local Ok
    if Data.keep then
        Scene:Choose({}, "set")
        self:Changed()
        Ok = Placing:Begin({ self:TemplateOf(Data) }, { Keep = true })
    else
        Placing:Cancel()
        Ok = Adding:Place(self:TemplateOf(Data), Data.passing == true)
    end

    if not Ok then
        self:Notify(Language.Text.NoSuchModel, "error")
    end
end

function _MTAX:StopPlacingCallback()
    Placing:Cancel()
end

---@param Data table
function _MTAX:SwapModelCallback(Data)
    Actions:UpdateChosen({ model = math.floor(Data.model) })
end

---@param Data table
---@return table
function _MTAX:NumbersOf(Data)
    local List = {}
    for _, Subject in ipairs(Scene:ChosenItems()) do
        if not Subject.item.locked and Subject.item.type ~= "removal" then
            local Base = Scene.List[Subject.id]
            local Item = Types:Copy(Base)
            local Value = Data.relative and Base[Data.key] + Data.value or Data.value
            if Data.key:sub(1, 1) == "s" then
                Value = math.max(0.01, math.min(1000, Value))
            end

            Item[Data.key] = Value
            if Data.even then
                local Factor = Value / Base[Data.key]
                Item.sx, Item.sy, Item.sz = Base.sx * Factor, Base.sy * Factor, Base.sz * Factor
            end

            if Item.type == "marker" and Data.key:sub(1, 1) == "s" then
                Item.sx, Item.sy, Item.sz = Item[Data.key], Item[Data.key], Item[Data.key]
            end

            List[#List + 1] = { subject = Subject, item = Item }
        end
    end

    return List
end

---@param Data table
function _MTAX:NumberCallback(Data)
    local Operations = {}
    for _, Entry in ipairs(self:NumbersOf(Data)) do
        Scene:SetLive(Entry.subject, Entry.item)
        if Data.done then
            local Fields = {}
            for _, Key in ipairs(Types.TransformKeys) do
                Fields[Key] = Entry.item[Key]
            end

            Scene.List[Entry.subject.id] = Entry.item
            Operations[#Operations + 1] = { op = "update", id = Entry.subject.id, fields = Fields }
        end
    end

    Scene:Send(Operations)
end

---@param Data table
function _MTAX:SetCallback(Data)
    Actions:UpdateChosen(Data.fields)
end

---@param Data table
function _MTAX:RenameCallback(Data)
    Scene:Send({ { op = "update", id = Data.id, fields = { name = Data.name } } })
end

---@param Data table
function _MTAX:RegroupCallback(Data)
    local Operations = {}
    for Id, Item in pairs(Scene.List) do
        if Item.group == Data.group then
            Operations[#Operations + 1] = { op = "update", id = Id, fields = { group = Data.name } }
        end
    end

    Scene:Send(Operations)
end

---@param Data table
function _MTAX:HideCallback(Data)
    Actions:SetHidden(Data.ids, Data.on == true)
end

---@param Data table
function _MTAX:LockCallback(Data)
    local Operations = {}
    for _, Id in ipairs(Data.ids) do
        Operations[#Operations + 1] = { op = "update", id = Id, fields = { locked = Data.on == true } }
    end

    Scene:Send(Operations)
end

---@param Data table
function _MTAX:RestoreCallback(Data)
    local Operations = {}
    for _, Id in ipairs(Data.ids) do
        Operations[#Operations + 1] = { op = "delete", id = Id }
    end

    Scene:Send(Operations)
end

function _MTAX:BringCallback()
    local Operations = {}
    for _, Subject in ipairs(Scene.Chosen) do
        if Subject.kind == "world" then
            Operations[#Operations + 1] = { op = "create", item = Scene:RemovalOf(Subject.item) }
            Operations[#Operations + 1] = { op = "create", item = Types:Copy(Subject.item) }
        end
    end

    Scene:Choose({}, "set")
    Scene:Send(Operations, { Choose = true })
end

---@param Data table
function _MTAX:ClearCallback(Data)
    local Lead = Scene:Leading()
    local Place = Lead and { Lead.item.x, Lead.item.y, Lead.item.z }
        or Input:Pointed({ From = Camera:Place(), Way = { Camera:Direction() } })

    local OnlyModel = Data.same and Lead and Lead.item.model or nil
    local Total = Arrange:ClearArea(Place, math.max(0.5, math.min(300, Data.radius)), OnlyModel)
    Scene:Choose({}, "set")
    self:Changed()
    self:Notify(
        Total > 0 and Language.Text.AreaCleared:format(Total) or Language.Text.AreaNothing,
        Total > 0 and "success" or "info"
    )
end

---@param Data table
function _MTAX:ToolCallback(Data)
    if Data.key == "speed" then
        Camera.Speed = math.max(1, math.min(400, Data.value))
    elseif Data.key == "sensitivity" then
        Camera.Sensitivity = math.max(0.1, math.min(5, Data.value))
    elseif Overlay.Show[Data.key] ~= nil then
        Overlay.Show[Data.key] = Data.value == true
    elseif type(Gizmo.Tool[Data.key]) == type(Data.value) then
        Gizmo.Tool[Data.key] = Data.value
    end
end

---@param Data table
function _MTAX:ArrangeCallback(Data)
    if Data.what == "align" then
        self:Report(Arrange:Align(Data.axis, Data.side, Data.group))
    elseif Data.what == "spread" then
        self:Report(Arrange:Spread(Data.axis, Data.gap or nil))
    elseif Data.what == "against" then
        self:Report(Arrange:Against(Data.axis, Data.side))
    else
        self:Report(Arrange:Match(Data.with))
    end

    self:Changed()
end

---@param Data table
function _MTAX:CopiesCallback(Data)
    if COPIES[Data.what] then
        self:Report(Arrange[COPIES[Data.what]](Arrange, Data))
    end
end

function _MTAX:ReviewCallback()
    self:Send("review", Arrange:Review())
end

function _MTAX:FixDoublesCallback()
    local Total = Arrange:Doubles()
    self:Notify(Language.Text.DoublesDeleted:format(Total), "success")
end

---@param Data table
function _MTAX:FileCallback(Data)
    Server.request(false, Data.what, Data.name, Data.other)
end

---@param Data table
function _MTAX:WorldCallback(Data)
    if Data.hour then
        setTime(math.floor(Data.hour), math.floor(Data.minute or 0))
    end

    if Data.weather then
        setWeather(math.floor(Data.weather))
    end

    if Data.far or Data.fog ~= nil then
        FarView:Set({ far = Data.far, fog = Data.fog })
    end

    if Data.npcs ~= nil then
        Server.request(false, "npcs", Data.npcs == true)
    end

    if Data.frozen ~= nil then
        setMinuteDuration(Data.frozen and 2147483647 or Main.Clock.duration)
    end
end

---@param Data table
function _MTAX:RealmCallback(Data)
    Server.request(false, "realm", Data.interior, Data.dimension)
end

---@param Data table
function _MTAX:ShortcutCallback(Data)
    if Data.usual then
        Shortcuts:Usual()
        Preferences:Save()
        return self:Send("shortcuts", { list = Shortcuts:List() })
    end

    Shortcuts.Capturing = Data.id or nil
end

---@param Data table
function _MTAX:PreferencesCallback(Data)
    Preferences.Page = Data
    Preferences:Save()
end

---@param Data table
function _MTAX:LanguageCallback(Data)
    if not Language:Use(Data.code) then
        return
    end

    Preferences.Language = Language.Code
    Preferences:Save()
    self:Relabel()
end

---@param Data table
function _MTAX:ClipboardCallback(Data)
    setClipboard(Data.text)
end

---@param Data table
function _MTAX:LeaveCallback(Data)
    if not Data.here then
        return Server.request(false, "leave")
    end

    local Place = Input:Pointed({ From = Camera:Place(), Way = { Camera:Direction() } })
    Server.request(false, "leave", Place[1], Place[2], Place[3] + 1.2)
end

Page = _MTAX:New()

Page:Init()
