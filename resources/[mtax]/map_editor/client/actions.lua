---@alias Element userdata

local WHOLE = 3
local STANDING = 1.2

--- Shortcut or menu action -> method; the ones not here belong to the page
local ACTIONS = {
    save = "Save",
    undo = "Undo",
    redo = "Redo",
    none = "None",
    move = "Move",
    turn = "Turn",
    size = "Size",
    axes = "Axes",
    snap = "Snap",
    lean = "Lean",
    grid = "Grid",
    boxes = "Boxes",
    fog = "Fog",
    npcs = "Npcs",
    sight = "Sight",
    passThrough = "PassThrough",
    onlyMap = "OnlyMap",
    measure = "Measure",
    surface = "Surface",
    grabMove = "GrabMove",
    grabTurn = "GrabTurn",
    grabSize = "GrabSize",
    showAll = "ShowAll",
    test = "Test",
    delete = "Delete",
    copy = "Copy",
    cut = "Cut",
    paste = "Paste",
    copyPlace = "CopyPlace",
    copyTurn = "CopyTurn",
    copyBoth = "CopyBoth",
    copyLine = "CopyLine",
    pasteThere = "PasteThere",
    duplicate = "Duplicate",
    group = "Group",
    ungroup = "Ungroup",
    lock = "Lock",
    hide = "Hide",
    isolate = "Isolate",
    all = "All",
    invert = "Invert",
    sameModel = "SameModel",
    drop = "Drop",
    zeroTurn = "ZeroTurn",
    level = "Level",
    zeroSize = "ZeroSize",
    frame = "Frame",
    front = "Front",
    right = "Right",
    top = "Top",
    back = "Back",
    left = "Left",
}

local _MTAX = {}

_MTAX.__index = _MTAX

function _MTAX:New()
    local Instance = setmetatable({}, self)
    return Instance
end

function _MTAX:Init()
    self.Clipboard = {}
    self.ClipboardCut = false
end

---@return table|nil
---@return number|nil
function _MTAX:ChosenMiddle()
    local Subjects = Scene.Chosen
    if #Subjects == 0 then
        return nil
    end

    local Low, High = { math.huge, math.huge, math.huge }, { -math.huge, -math.huge, -math.huge }
    for _, Subject in ipairs(Subjects) do
        local A, B = Geometry:WorldBox(Subject.item, Subject.element)
        for Axis = 1, 3 do
            Low[Axis], High[Axis] = math.min(Low[Axis], A[Axis]), math.max(High[Axis], B[Axis])
        end
    end

    return { (Low[1] + High[1]) / 2, (Low[2] + High[2]) / 2, (Low[3] + High[3]) / 2 },
        math.max(0.5, Geometry:Length(Geometry:Minus(High, Low)) / 2)
end

---@return table
function _MTAX:HiddenIds()
    local Ids = {}
    for Id in pairs(Scene.Hidden) do
        Ids[#Ids + 1] = Id
    end

    return Ids
end

---@param Ids table
---@param On boolean
function _MTAX:SetHidden(Ids, On)
    Scene:SetHidden(Ids, On)
    local Rows = {}
    for _, Id in ipairs(Ids) do
        Rows[#Rows + 1] = Scene.List[Id]
    end

    if On then
        for _, Id in ipairs(Ids) do
            local Index = Scene:IsChosen("i" .. Id)
            if Index then
                table.remove(Scene.Chosen, Index)
            end
        end

        Page:Changed()
    end

    Page:SendRows(Rows)
end

---@return table
function _MTAX:ChosenIds()
    local Ids = {}
    for _, Subject in ipairs(Scene:ChosenItems()) do
        Ids[#Ids + 1] = Subject.id
    end

    return Ids
end

---@param Fields table
function _MTAX:UpdateChosen(Fields)
    local Operations = {}
    for _, Id in ipairs(self:ChosenIds()) do
        Operations[#Operations + 1] = { op = "update", id = Id, fields = Fields }
    end

    Scene:Send(Operations)
end

--- Actions

function _MTAX:Save()
    if Main.MapName ~= "" then
        return Server.request(false, "save", Main.MapName)
    end

    if Input.Sight then
        Input:SetSight(false)
    end

    Page:Send("action", { id = "saveAs" })
end

function _MTAX:Undo()
    Server.request(false, "undo")
end

function _MTAX:Redo()
    Server.request(false, "redo")
end

function _MTAX:None()
    Scene:Choose({}, "set")
    Page:Changed()
end

function _MTAX:Move()
    Gizmo.Tool.mode = "move"
end

function _MTAX:Turn()
    Gizmo.Tool.mode = "turn"
end

function _MTAX:Size()
    Gizmo.Tool.mode = "size"
end

function _MTAX:Axes()
    Gizmo.Tool.own = not Gizmo.Tool.own
end

function _MTAX:Snap()
    Gizmo.Tool.snap = not Gizmo.Tool.snap
end

function _MTAX:Lean()
    Gizmo.Tool.lean = not Gizmo.Tool.lean
    Page:Notify(Gizmo.Tool.lean and Language.Text.LeanOn or Language.Text.LeanOff)
end

function _MTAX:Grid()
    Overlay.Show.grid = not Overlay.Show.grid
end

function _MTAX:Boxes()
    Overlay.Show.boxes = not Overlay.Show.boxes
end

function _MTAX:Fog()
    FarView:Set({ fog = not FarView.Fog })
    Page:Notify(FarView.Fog and Language.Text.FogOn or Language.Text.FogOff)
end

function _MTAX:Npcs()
    Server.request(false, "npcs")
end

function _MTAX:Sight()
    Input:SetSight(not Input.Sight)
end

function _MTAX:PassThrough()
    Scene.PassThrough = not Scene.PassThrough
    Page:Notify(Scene.PassThrough and Language.Text.PassThroughOn or Language.Text.PassThroughOff)
end

function _MTAX:OnlyMap()
    Gizmo.Tool.onlyMap = not Gizmo.Tool.onlyMap
    if Gizmo.Tool.onlyMap then
        for Index = #Scene.Chosen, 1, -1 do
            if Scene.Chosen[Index].kind == "world" then
                table.remove(Scene.Chosen, Index)
            end
        end

        Page:Changed()
    end

    Page:Notify(Gizmo.Tool.onlyMap and Language.Text.OnlyMapOn or Language.Text.OnlyMapOff)
end

function _MTAX:Measure()
    Input.Ruler.On, Input.Ruler.Points = not Input.Ruler.On, {}
end

function _MTAX:Surface()
    if Placing.Now then
        Placing.Now.Surface = not Placing.Now.Surface
    else
        Gizmo.Tool.slide = not Gizmo.Tool.slide
    end

    local Follows = Placing.Now and Placing.Now.Surface or not Placing.Now and Gizmo.Tool.slide
    Page:Notify(Follows and Language.Text.SurfaceOn or Language.Text.SurfaceOff)
end

function _MTAX:GrabMove()
    Input:StartGrab("move", WHOLE)
end

function _MTAX:GrabTurn()
    Input:StartGrab("turn", 2)
end

function _MTAX:GrabSize()
    Input:StartGrab("size", WHOLE)
end

function _MTAX:ShowAll()
    self:SetHidden(self:HiddenIds(), false)
end

function _MTAX:Test()
    local Floor = Input:FloorOf(Input:Pointer())
    if not Floor then
        return Page:Notify(Language.Text.NoFloorToTest, "error")
    end

    Server.request(false, "test", Floor[1], Floor[2], Floor[3] + STANDING)
end

function _MTAX:Delete()
    if #Scene.Chosen == 0 then
        return
    end

    local Operations, Removed, Locked = {}, 0, 0
    for _, Subject in ipairs(Scene.Chosen) do
        if Subject.kind == "world" then
            Operations[#Operations + 1] = { op = "create", item = Scene:RemovalOf(Subject.item) }
            Removed = Removed + 1
        elseif Subject.item.locked then
            Locked = Locked + 1
        else
            Operations[#Operations + 1] = { op = "delete", id = Subject.id }
        end
    end

    if #Operations == 0 then
        return Locked > 0 and Page:Notify(Language.Text.Locked, "error")
    end

    if #Operations == 1 then
        local Item = Scene:Leading().item
        local Name = Item.name ~= "" and Item.name or Scene:ItemLabel(Item)
        Page:Notify((Removed > 0 and Language.Text.OneRemoved or Language.Text.OneDeleted):format(Name))
    else
        local Text = Removed == #Operations and Language.Text.ManyRemoved or Language.Text.ManyDeleted
        Page:Notify(Text:format(#Operations))
    end

    Scene:Choose({}, "set")
    Input.Hover = nil
    Page:Changed()
    Scene:Send(Operations)
end

function _MTAX:Copy()
    local List = Arrange:Templates()
    if #List == 0 then
        return
    end

    self.Clipboard, self.ClipboardCut = List, false
    Page:Notify(#List == 1 and Language.Text.Copied or Language.Text.ManyCopied:format(#List))
end

function _MTAX:Cut()
    self:Copy()
    self.ClipboardCut = true
    self:Delete()
end

function _MTAX:Paste()
    if #self.Clipboard == 0 then
        return Page:Notify(Language.Text.NothingCopied)
    end

    if Input.Sight then
        return Placing:Begin(
            self.Clipboard,
            { Label = #self.Clipboard > 1 and Language.Text.ManyItems:format(#self.Clipboard) or nil }
        )
    end

    Adding:Paste(self.Clipboard, self.ClipboardCut)
    self.ClipboardCut = false
end

---@param What string
---@param One string
---@param Many string
function _MTAX:CopyText(What, One, Many)
    if #Scene.Chosen == 0 then
        return Page:Notify(Language.Text.ChooseFirst)
    end

    local Rows = {}
    for Index, Subject in ipairs(Scene.Chosen) do
        Rows[Index] = Coordinates[What](Coordinates, Subject.item)
    end

    setClipboard(table.concat(Rows, "\n"))
    Page:Notify(#Rows == 1 and One:format(Rows[1]) or Many:format(#Rows), "success")
end

function _MTAX:CopyPlace()
    self:CopyText("Place", Language.Text.PlaceCopied, Language.Text.PlacesCopied)
end

function _MTAX:CopyTurn()
    self:CopyText("Turn", Language.Text.TurnCopied, Language.Text.TurnsCopied)
end

function _MTAX:CopyBoth()
    self:CopyText("Both", Language.Text.BothCopied, Language.Text.BothsCopied)
end

function _MTAX:CopyLine()
    self:CopyText("Line", Language.Text.LineCopied, Language.Text.LinesCopied)
end

---@param List table
function _MTAX:CreateHere(List)
    local Operations = {}
    for Index, Item in ipairs(List) do
        Item.locked = false
        Operations[Index] = { op = "create", item = Item }
    end

    Scene:Send(Operations, { Choose = true })
end

function _MTAX:PasteThere()
    if #self.Clipboard == 0 then
        return Page:Notify(Language.Text.NothingCopied)
    end

    self:CreateHere(self.Clipboard)
end

function _MTAX:Duplicate()
    local List = Arrange:Templates()
    if #List == 0 then
        return Page:Notify(Language.Text.ChooseDuplicate)
    end

    if Input.Sight then
        return Placing:Begin(List, { Label = #List > 1 and Language.Text.ManyItems:format(#List) or nil })
    end

    Adding:Duplicate()
end

function _MTAX:Group()
    if #Scene:ChosenItems() < 2 then
        return Page:Notify(Language.Text.ChooseTwoItems)
    end

    local Taken, Number = {}, 1
    for _, Item in pairs(Scene.List) do
        Taken[Item.group] = true
    end

    while Taken[Language.Text.Group:format(Number)] do
        Number = Number + 1
    end

    self:UpdateChosen({ group = Language.Text.Group:format(Number) })
end

function _MTAX:Ungroup()
    self:UpdateChosen({ group = "" })
end

function _MTAX:Lock()
    local Lead = Scene:Leading()
    if Lead and Lead.kind == "item" then
        self:UpdateChosen({ locked = not Lead.item.locked })
    end
end

function _MTAX:Hide()
    local Ids = self:ChosenIds()
    if #Ids > 0 then
        self:SetHidden(Ids, true)
    end
end

function _MTAX:Isolate()
    if next(Scene.Hidden) then
        return self:ShowAll()
    end

    local Keep, Ids = {}, {}
    for _, Id in ipairs(self:ChosenIds()) do
        Keep[Id] = true
    end

    if not next(Keep) then
        return
    end

    for Id, Item in pairs(Scene.List) do
        if not Keep[Id] and Item.type ~= "removal" then
            Ids[#Ids + 1] = Id
        end
    end

    self:SetHidden(Ids, true)
end

---@param Accepts function
function _MTAX:ChooseWhere(Accepts)
    local Subjects = {}
    for Id, Item in pairs(Scene.List) do
        if Item.type ~= "removal" and not Scene.Hidden[Id] and Accepts(Id, Item) then
            Subjects[#Subjects + 1] = Scene:ItemSubject(Id)
        end
    end

    Scene:Choose(Subjects, "set")
    Page:Changed()
end

function _MTAX:All()
    self:ChooseWhere(function()
        return true
    end)
end

function _MTAX:Invert()
    local Before = {}
    for _, Id in ipairs(self:ChosenIds()) do
        Before[Id] = true
    end

    self:ChooseWhere(function(Id)
        return not Before[Id]
    end)
end

function _MTAX:SameModel()
    local Lead = Scene:Leading()
    if not Lead then
        return
    end

    local Model, Kind = Lead.item.model, Lead.item.type
    self:ChooseWhere(function(_, Item)
        return Item.type == Kind and Item.model == Model
    end)
end

function _MTAX:Drop()
    Page:Report(Arrange:Drop())
    Page:Changed()
end

function _MTAX:ZeroTurn()
    Page:Report(Arrange:Reset("turn"))
    Page:Changed()
end

function _MTAX:Level()
    Page:Report(Arrange:Reset("level"))
    Page:Changed()
end

function _MTAX:ZeroSize()
    Page:Report(Arrange:Reset("size"))
    Page:Changed()
end

function _MTAX:Frame()
    local Middle, Radius = self:ChosenMiddle()
    if Middle then
        Camera:Frame(Middle, Radius)
    end
end

---@param Name string
function _MTAX:ViewFrom(Name)
    local Middle, Radius = self:ChosenMiddle()
    Camera:Side(Name, Middle, Radius)
end

function _MTAX:Front()
    self:ViewFrom("front")
end

function _MTAX:Right()
    self:ViewFrom("right")
end

function _MTAX:Top()
    self:ViewFrom("top")
end

function _MTAX:Back()
    self:ViewFrom("back")
end

function _MTAX:Left()
    self:ViewFrom("left")
end

---@param Id number
function _MTAX:Run(Id)
    if ACTIONS[Id] then
        return self[ACTIONS[Id]](self)
    end

    if Input.Sight then
        Input:SetSight(false)
    end

    Page:Send("action", { id = Id })
end

Actions = _MTAX:New()

Actions:Init()
