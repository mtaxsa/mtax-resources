---@alias Element userdata

local RETURN_DELAY = 500
local ROWS_PER_EVENT = 200
local ANTICHEAT_DELAY = 2000
local PLACE_LIMIT = 20000

local REQUESTS = {
    apply = "ApplyRequest",
    undo = "UndoRequest",
    redo = "RedoRequest",
    maps = "MapsRequest",
    save = "SaveRequest",
    saveCopy = "SaveCopyRequest",
    open = "OpenRequest",
    new = "NewRequest",
    rename = "RenameRequest",
    duplicate = "DuplicateRequest",
    remove = "RemoveRequest",
    realm = "RealmRequest",
    npcs = "NpcsRequest",
    test = "TestRequest",
    leave = "Leave",
}

local _MTAX = {}

_MTAX.__index = _MTAX

function _MTAX:New()
    local Instance = setmetatable({}, self)
    return Instance
end

function _MTAX:Init()
    self.Editors = {}
    self.Testers = {}
    self.Returning = {}
    self.Exempt = {}
    self.Allowed = {}
    self.UndoStack = {}
    self.RedoStack = {}
    self.MapName = ""
    self.Unsaved = false
    self.AutosavePending = false
    self.CrowdWanted = false
    self.CrowdOff = nil

    --- Add Events
    addEventHandler("onPlayerQuit", root, function() self:PlayerQuit(source) end)
    addEventHandler("onPlayerWasted", root, function() self:PlayerWasted(source) end)
    addEventHandler("onPlayerSpawn", root, function() self:PlayerSpawn(source) end)
    addEventHandler("onResourceStop", resourceRoot, function() self:ResourceStop() end)

    --- Commands
    addCommandHandler(Config.Command, function(Player) self:OpenCommand(Player) end)
    addCommandHandler(Config.AllowCommand, function(Source, _, ...) self:AllowCommand(Source, ...) end)

    setTimer(function() self:Autosave() end, Config.AutosaveInterval, 0)
end

---@param List table
---@return number
function _MTAX:Count(List)
    local Total = 0
    for _ in pairs(List) do
        Total = Total + 1
    end

    return Total
end

---@param ... any
---@return boolean
function _MTAX:IsPlace(...)
    for I = 1, select("#", ...) do
        local Value = select(I, ...)
        if type(Value) ~= "number" or Value ~= Value or math.abs(Value) > PLACE_LIMIT then
            return false
        end
    end

    return select("#", ...) > 0
end

---@param Name string
---@param ... any
function _MTAX:Broadcast(Name, ...)
    local Players = {}
    for Player in pairs(self.Editors) do
        Players[#Players + 1] = Player
    end

    if #Players > 0 then
        Client[Name](false, Players, ...)
    end
end

--- Sends the key of the text: each player reads it in their own language
---@param Player Element
---@param Key string
---@param Kind? string
---@param ... any
function _MTAX:Notify(Player, Key, Kind, ...)
    Client.notify(false, Player, Key, Kind or "info", ...)
end

function _MTAX:PublishState()
    self:Broadcast("state", {
        name = self.MapName,
        unsaved = self.Unsaved,
        counts = Items:Count(),
        others = #Files.Others,
        canUndo = #self.UndoStack > 0,
        canRedo = #self.RedoStack > 0,
        editors = self:Count(self.Editors),
        npcs = self.CrowdWanted,
    })
end

function _MTAX:UpdateCrowd()
    local Off = not self.CrowdWanted and next(self.Editors) ~= nil
    if Off == (self.CrowdOff ~= nil) then
        return
    end

    if Off then
        self.CrowdOff = {}
        for _, Name in ipairs(Config.Crowds) do
            if isPopulationEnabled(Name) then
                self.CrowdOff[#self.CrowdOff + 1] = Name
                setPopulationEnabled(Name, false)
            end
        end

        return
    end

    for _, Name in ipairs(self.CrowdOff) do
        setPopulationEnabled(Name, true)
    end

    self.CrowdOff = nil
end

---@param Item table
---@return table
function _MTAX:RowOf(Item)
    local Row = Types:Copy(Item)
    Row.element = Items.Elements[Item.id] or false
    return Row
end

---@param Player Element
---@param List table
function _MTAX:SendItems(Player, List)
    Client.reset(false, Player)
    local Rows = {}
    for _, Item in ipairs(List) do
        Rows[#Rows + 1] = self:RowOf(Item)
        if #Rows == ROWS_PER_EVENT then
            Client.items(false, Player, Rows, {})
            Rows = {}
        end
    end

    if #Rows > 0 then
        Client.items(false, Player, Rows, {})
    end
end

---@param Ids table
---@param Player? Element
function _MTAX:PublishChanges(Ids, Player)
    local Rows, Gone = {}, {}
    local function Flush()
        if #Rows + #Gone > 0 then
            if Player then
                Client.items(false, Player, Rows, Gone)
            else
                self:Broadcast("items", Rows, Gone)
            end
        end

        Rows, Gone = {}, {}
    end

    for _, Id in ipairs(Ids) do
        local Item = Items.List[Id]
        if Item then
            Rows[#Rows + 1] = self:RowOf(Item)
        else
            Gone[#Gone + 1] = Id
        end

        if #Rows + #Gone >= ROWS_PER_EVENT then
            Flush()
        end
    end

    Flush()
end

function _MTAX:PublishAll()
    local List = Items:Sorted()
    for Player in pairs(self.Editors) do
        self:SendItems(Player, List)
    end
end

---@param Player Element
function _MTAX:PublishMaps(Player)
    local List = {
        names = Files:Names(),
        current = self.MapName,
        autosave = Files.Autosave,
        recoverable = Files:Recoverable(),
    }

    if Player then
        Client.maps(false, Player, List)
    else
        self:Broadcast("maps", List)
    end
end

function _MTAX:Touched()
    self.Unsaved = true
    self.AutosavePending = true
end

function _MTAX:ForgetHistory()
    self.UndoStack, self.RedoStack = {}, {}
    self.Unsaved, self.AutosavePending = false, false
end

---@param Name string
---@return boolean
function _MTAX:IsRunning(Name)
    local Resource = getResourceFromName(Name)
    return Resource and getResourceState(Resource) == "running"
end

---@param Player Element
---@return boolean
function _MTAX:CanEdit(Player)
    if self.Allowed[Player] then
        return true
    end

    if not self:IsRunning("acls") or not self:IsRunning("accounts") then
        return false
    end

    local Account = exports["accounts"]:getPlayerAccount(Player)
    local Name = Account and exports["accounts"]:getAccountName(Account)
    if type(Name) ~= "string" or Name == "" then
        return false
    end

    for _, Group in ipairs(Config.AdminGroups) do
        local Handle = exports["acls"]:aclGetGroup(Group)
        if Handle and exports["acls"]:isObjectInACLGroup("user." .. Name, Handle) then
            return true
        end
    end

    return false
end

---@param Steps number
---@param Side string
---@param Backwards boolean
---@return table
function _MTAX:Walk(Steps, Side, Backwards)
    local Ids = {}
    local First, Last, By = 1, #Steps, 1
    if Backwards then
        First, Last, By = #Steps, 1, -1
    end

    for Index = First, Last, By do
        local Step = Steps[Index]
        Items:Put(Step.id, Step[Side])
        Ids[#Ids + 1] = Step.id
    end

    self:Touched()
    self:PublishChanges(Ids)
    self:PublishState()
    return Ids
end

---@param Player Element
---@param Token number
---@param Changes table
---@param Merge boolean
---@param Refused number
---@param Stale table
function _MTAX:Perform(Player, Token, Changes, Merge, Refused, Stale)
    local Steps, Created, Ids, Rebuilt = {}, {}, {}, {}
    for _, Change in ipairs(Changes) do
        local Before = Items.List[Change.id]
        if Items:Put(Change.id, Change.value) then
            Steps[#Steps + 1] = { id = Change.id, before = Before, after = Change.value }
            Ids[#Ids + 1] = Change.id
            if not Before then
                Created[#Created + 1] = Change.id
            end
        else
            Refused = Refused + 1
            if Before then
                Rebuilt[#Rebuilt + 1] = Change.id
            end
        end
    end

    if #Steps > 0 then
        local Last = self.UndoStack[#self.UndoStack]
        local Settled = false
        if Merge and Last and #Steps == 1 and Steps[1].before then
            for _, Step in ipairs(Last) do
                if Step.id == Steps[1].id and Step.after == Steps[1].before then
                    Step.after, Settled = Steps[1].after, true
                end
            end
        end

        local Swapped = Merge and Last and #Last == 1 and not Last[1].before and #Steps == 2
            and Steps[1].id == Last[1].id
            and not Steps[1].after and not Steps[2].before

        if Swapped then
            self.UndoStack[#self.UndoStack] = { Steps[2] }
        elseif not Settled then
            self.UndoStack[#self.UndoStack + 1] = Steps
        end

        if #self.UndoStack > Config.HistoryLimit then
            table.remove(self.UndoStack, 1)
        end

        self.RedoStack = {}
        self:Touched()
        self:PublishChanges(Ids)
        self:PublishState()
    end

    self:PublishChanges(Rebuilt)
    self:PublishChanges(Stale, Player)
    table.move(Rebuilt, 1, #Rebuilt, #Stale + 1, Stale)
    Client.done(false, Player, Token, Created, Refused, Stale)
end

--- Requests

---@param Player Element
---@param Token number
---@param Operations table
---@param Merge boolean
function _MTAX:ApplyRequest(Player, Token, Operations, Merge)
    if type(Operations) ~= "table" or #Operations > Config.BatchLimit then
        return Client.done(false, Player, Token, {}, 1, {})
    end

    local Changes, Invalid, Stale = {}, 0, {}
    for _, Operation in ipairs(Operations) do
        local Change
        if type(Operation) == "table" and Operation.op == "create" then
            local Value = Items:Clean(Operation.item, Items:NewId())
            if Value then
                Change = { id = Value.id, value = Value }
            end
        elseif type(Operation) == "table" and Items.List[Operation.id] then
            if Operation.op == "delete" then
                Change = { id = Operation.id }
            elseif Operation.op == "update" and type(Operation.fields) == "table" then
                local Merged = Types:Copy(Items.List[Operation.id])
                for Key, Value in pairs(Operation.fields) do
                    if Key ~= "attributes" and Key ~= "type" and Key ~= "id" then
                        Merged[Key] = Value
                    end
                end

                if type(Operation.fields.attributes) == "table" then
                    for Key, Value in pairs(Operation.fields.attributes) do
                        Merged.attributes[Key] = Value or nil
                    end
                end

                local Value = Items:Clean(Merged, Operation.id)
                if Value then
                    Change = { id = Operation.id, value = Value }
                end
            end
        end

        if Change then
            Changes[#Changes + 1] = Change
        else
            Invalid = Invalid + 1
            if type(Operation) == "table" and Operation.op == "update" and Items.List[Operation.id] then
                Stale[#Stale + 1] = Operation.id
            end
        end
    end

    self:Perform(Player, Token, Changes, Merge == true, Invalid, Stale)
end

---@param Player Element
function _MTAX:UndoRequest(Player)
    local Steps = table.remove(self.UndoStack)
    if not Steps then
        return self:Notify(Player, "NothingToUndo")
    end

    self.RedoStack[#self.RedoStack + 1] = Steps
    self:Walk(Steps, "before", true)
end

---@param Player Element
function _MTAX:RedoRequest(Player)
    local Steps = table.remove(self.RedoStack)
    if not Steps then
        return self:Notify(Player, "NothingToRedo")
    end

    self.UndoStack[#self.UndoStack + 1] = Steps
    self:Walk(Steps, "after")
end

---@param Player Element
function _MTAX:MapsRequest(Player)
    self:PublishMaps(Player)
end

---@param Player Element
---@param Name string
---@param Overwrite boolean
function _MTAX:SaveRequest(Player, Name, Overwrite)
    local Clean = Name == self.MapName and Files:Known(Name) and Name or Files:CleanName(Name)
    if not Clean then
        return self:Notify(Player, "NameMap", "error")
    end

    if Clean ~= self.MapName and Files:Exists(Clean) and not Overwrite then
        return Client.ask(false, Player, "overwrite", Clean)
    end

    if not Files:Write(Clean) then
        return self:Notify(Player, "CannotSave", "error", Clean)
    end

    self.MapName = Clean
    self.Unsaved, self.AutosavePending = false, false
    self:PublishState()
    self:PublishMaps()
    self:Notify(Player, "Saved", "success", Clean)
end

---@param Player Element
---@param Name string
---@param Overwrite boolean
function _MTAX:SaveCopyRequest(Player, Name, Overwrite)
    local Clean = Files:CleanName(Name)
    if not Clean then
        return self:Notify(Player, "NameCopy", "error")
    end

    if Files:Exists(Clean) and not Overwrite then
        return Client.ask(false, Player, "overwriteCopy", Clean)
    end

    if not Files:Write(Clean) then
        return self:Notify(Player, "CannotSave", "error", Clean)
    end

    self:PublishMaps()
    self:Notify(Player, "CopySaved", "success", Clean)
end

function _MTAX:KeepUnsaved()
    if self.Unsaved then
        Files:Write(Files.Autosave)
    end
end

---@param Player Element
---@param Name string
function _MTAX:OpenRequest(Player, Name)
    if type(Name) ~= "string" or not Files:Known(Name) then
        return self:Notify(Player, "MapGone", "error")
    end

    if Name ~= Files.Autosave then
        self:KeepUnsaved()
    end

    local Ok, Reason, Detail = Files:Open(Name)
    if not Ok then
        return self:Notify(Player, Reason, "error", Detail)
    end

    self:ForgetHistory()
    self.MapName = Name ~= Files.Autosave and Name or ""
    self.Unsaved = Name == Files.Autosave
    self:PublishAll()
    self:PublishState()
    self:PublishMaps()
    if #Files.Others > 0 then
        self:Notify(Player, "OpenedOthers", "success", Name, #Items:Sorted(), #Files.Others)
    else
        self:Notify(Player, "Opened", "success", Name, #Items:Sorted())
    end

    Client.opened(false, Player)
end

---@param Player Element
function _MTAX:NewRequest(Player)
    self:KeepUnsaved()
    Files:Clear()
    self:ForgetHistory()
    self.MapName = ""
    self:PublishAll()
    self:PublishState()
    self:PublishMaps()
    self:Notify(Player, "NewMap", "success")
end

---@param Player Element
---@param Name string
---@param Other string
function _MTAX:RenameRequest(Player, Name, Other)
    Other = Files:CleanName(Other)
    if type(Name) ~= "string" or not Files:Known(Name) or not Other then
        return self:Notify(Player, "BadName", "error")
    end

    if Files:Exists(Other) then
        return self:Notify(Player, "NameTaken", "error")
    end

    if not Files:Rename(Name, Other) then
        return self:Notify(Player, "CannotRename", "error")
    end

    if self.MapName == Name then
        self.MapName = Other
    end

    self:PublishState()
    self:PublishMaps()
end

---@param Player Element
---@param Name string
function _MTAX:DuplicateRequest(Player, Name)
    if not Files:Known(Name) then
        return
    end

    local Base, Number = Files:CleanName(Name) or "mapa", 2
    while Files:Exists(Base .. "_" .. Number) do
        Number = Number + 1
    end

    if not Files:Duplicate(Name, Base .. "_" .. Number) then
        return self:Notify(Player, "CannotDuplicate", "error")
    end

    self:PublishMaps()
end

---@param Player Element
---@param Name string
function _MTAX:RemoveRequest(Player, Name)
    if not Files:Known(Name) then
        return
    end

    if not Files:Remove(Name) then
        return self:Notify(Player, "CannotRemove", "error")
    end

    if self.MapName == Name then
        self.MapName = ""
        self:Touched()
        self:PublishState()
    end

    self:PublishMaps()
    self:Notify(Player, "Removed", "success", Name)
end

---@param Player Element
---@param Interior number
---@param Dimension number
function _MTAX:RealmRequest(Player, Interior, Dimension)
    if type(Interior) ~= "number" or type(Dimension) ~= "number" then
        return
    end

    setElementInterior(Player, math.max(0, math.min(255, math.floor(Interior))))
    setElementDimension(Player, math.max(0, math.min(65535, math.floor(Dimension))))
end

---@param Player Element
---@param Wanted boolean
function _MTAX:NpcsRequest(Player, Wanted)
    if Wanted == nil then
        Wanted = not self.CrowdWanted
    end

    self.CrowdWanted = Wanted == true
    self:UpdateCrowd()
    self:PublishState()
    self:Notify(Player, self.CrowdWanted and "CrowdOn" or "CrowdOff")
end

--- Sessions

---@param Player Element
function _MTAX:RestoreAnticheat(Player)
    if not isElement(Player) or self.Editors[Player] or not self.Exempt[Player] then
        return
    end

    self.Exempt[Player] = nil
    setPlayerAnticheatEnabled(Player, true, "movement")
end

---@param Player Element
---@param Before table
---@param X number
---@param Y number
---@param Z number
function _MTAX:StandUp(Player, Before, X, Y, Z)
    if not self:IsPlace(X, Y, Z) then
        X, Y, Z = Before.x, Before.y, Before.z
    end

    setElementPosition(Player, X, Y, Z)
    setElementAlpha(Player, Before.alpha)
    setElementCollisionsEnabled(Player, Before.collisions)
    setElementFrozen(Player, Before.frozen)
    setCameraTarget(Player, Player)
    setTimer(function()
        self:RestoreAnticheat(Player)
    end, ANTICHEAT_DELAY, 1)
end

---@param Player Element
---@param X number
---@param Y number
---@param Z number
function _MTAX:Leave(Player, X, Y, Z)
    local Before = self.Editors[Player]
    if not Before then
        return
    end

    self.Editors[Player] = nil
    self:UpdateCrowd()
    Client.leave(false, Player)
    setElementInterior(Player, Before.interior)
    setElementDimension(Player, Before.dimension)
    self:StandUp(Player, Before, X, Y, Z)
    self:PublishState()
end

---@param Player Element
function _MTAX:Float(Player)
    self.Exempt[Player] = true
    setPlayerAnticheatEnabled(Player, false, "movement")
    setElementAlpha(Player, 0)
    setElementCollisionsEnabled(Player, false)
    setElementFrozen(Player, true)
end

---@param Player Element
function _MTAX:Enter(Player)
    if isPedDead(Player) then
        return
    end

    if isPedInVehicle(Player) then
        return self:Notify(Player, "LeaveVehicle", "error")
    end

    local X, Y, Z = getElementPosition(Player)
    self.Editors[Player] = {
        x = X,
        y = Y,
        z = Z,
        interior = getElementInterior(Player),
        dimension = getElementDimension(Player),
        alpha = getElementAlpha(Player),
        frozen = isElementFrozen(Player),
        collisions = getElementCollisionsEnabled(Player),
    }

    self:Float(Player)
    self:UpdateCrowd()
    Client.enter(false, Player)
    self:SendItems(Player, Items:Sorted())
    self:PublishState()
    self:PublishMaps(Player)
end

---@param Player Element
---@param X number
---@param Y number
---@param Z number
function _MTAX:TestRequest(Player, X, Y, Z)
    if not self:IsPlace(X, Y, Z) then
        return
    end

    local Before = self.Editors[Player]
    Before.workInterior, Before.workDimension = getElementInterior(Player), getElementDimension(Player)
    self.Editors[Player], self.Testers[Player], self.Returning[Player] = nil, Before, nil
    self:UpdateCrowd()
    Client.test(false, Player)
    self:StandUp(Player, Before, X, Y, Z)
end

---@param Player Element
function _MTAX:Resume(Player)
    local Before = self.Testers[Player]
    self.Testers[Player], self.Returning[Player] = nil, nil
    if isPedInVehicle(Player) then
        removePedFromVehicle(Player)
    end

    setElementInterior(Player, Before.workInterior)
    setElementDimension(Player, Before.workDimension)
    self.Editors[Player] = Before
    self:Float(Player)
    self:UpdateCrowd()
    Client.resume(false, Player)
    self:SendItems(Player, Items:Sorted())
    self:PublishState()
    self:PublishMaps(Player)
end

---@param Player Element
function _MTAX:WaitSpawn(Player)
    self.Returning[Player] = true
    self:Notify(Player, "BackOnSpawn")
end

---@param Player Element
function _MTAX:ComeBack(Player)
    if not self:CanEdit(Player) then
        self.Testers[Player], self.Returning[Player] = nil, nil
        Client.leave(false, Player)
        return self:Notify(Player, "NoLongerAllowed", "error")
    end

    if isPedDead(Player) then
        return self:WaitSpawn(Player)
    end

    self:Resume(Player)
end

---@param Player Element
---@param Action string
---@param ... any
function _MTAX:Handle(Player, Action, ...)
    if not isElement(Player) then
        return
    end

    if Action == "resume" and self.Testers[Player] then
        return self:ComeBack(Player)
    end

    local Method = REQUESTS[Action]
    if not Method or not self.Editors[Player] then
        return
    end

    if Action ~= "leave" and not self:CanEdit(Player) then
        self:Notify(Player, "NoLongerAllowed", "error")
        return self:Leave(Player)
    end

    self[Method](self, Player, ...)
end

--- Commands

---@param Player Element
function _MTAX:OpenCommand(Player)
    if not Player then
        return outputDebugString(Language.Text.OnlyInGame)
    end

    if self.Editors[Player] then
        return self:Leave(Player)
    end

    if not self:CanEdit(Player) then
        return self:Notify(Player, "NoPermission", "error", Config.AllowCommand, getPlayerName(Player))
    end

    if self.Testers[Player] then
        return self:ComeBack(Player)
    end

    self:Enter(Player)
end

---@param Source Element
---@param ... any
function _MTAX:AllowCommand(Source, ...)
    if Source then
        return
    end

    local Nick = table.concat({ ... }, " ")
    local Player = Nick ~= "" and getPlayerFromName(Nick)
    if not Player then
        return outputDebugString(Language.Text.AllowUsage:format(Config.AllowCommand))
    end

    self.Allowed[Player] = true
    outputDebugString(Language.Text.AllowedUntilQuit:format(Nick))
    self:Notify(Player, "Allowed", "success", Config.Command)
end

--- Events

---@param Player Element
function _MTAX:PlayerQuit(Player)
    self.Editors[Player], self.Testers[Player], self.Allowed[Player], self.Returning[Player], self.Exempt[Player] =
        nil, nil, nil, nil, nil
    self:UpdateCrowd()
    self:PublishState()
end

---@param Player Element
function _MTAX:PlayerWasted(Player)
    self:Leave(Player)
    if self.Testers[Player] and self:CanEdit(Player) then
        self:WaitSpawn(Player)
    end
end

---@param Player Element
function _MTAX:PlayerSpawn(Player)
    if not self.Returning[Player] then
        return
    end

    setTimer(function()
        if isElement(Player) and self.Testers[Player] and self.Returning[Player] then
            self:ComeBack(Player)
        end
    end, RETURN_DELAY, 1)
end

function _MTAX:Autosave()
    if not self.AutosavePending then
        return
    end

    if Files:Write(Files.Autosave) then
        self.AutosavePending = false
        self:Broadcast("autosaved")
    end
end

function _MTAX:ResourceStop()
    self:Autosave()
    for _, Player in ipairs(getElementsByType("player")) do
        self:Leave(Player)
        self:RestoreAnticheat(Player)
    end

    Items:Clear()
end

Main = _MTAX:New()

Main:Init()

--- Tunnel

Server.request = function(...)
    Main:Handle(client, ...)
end
