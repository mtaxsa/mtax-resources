---@alias Element userdata

local FOLDER = "maps"
local PREVIOUS, REMOVED = "maps/_anteriores/", "maps/_tirados/"
local ESCAPES = { ["&"] = "&amp;", ["<"] = "&lt;", [">"] = "&gt;", ['"'] = "&quot;" }
local TAGS = {
    object = "object",
    vehicle = "vehicle",
    ped = "ped",
    pickup = "pickup",
    marker = "marker",
    blip = "blip",
    water = "water",
    removeWorldObject = "removal",
}
local WRITE_ORDER = { "removal", "object", "vehicle", "ped", "pickup", "marker", "blip", "water" }
local PLAIN_NAMES = {
    object = "objeto",
    vehicle = "veiculo",
    ped = "pessoa",
    pickup = "coletavel",
    marker = "marcador",
    blip = "icone",
    water = "agua",
    removal = "removido",
}
local BASE_ORDER = {
    "id", "model", "lodModel", "type", "interior", "dimension", "radius", "size", "scale", "scaleX", "scaleY",
    "scaleZ", "posX", "posY", "posZ", "rotX", "rotY", "rotZ",
}

local AUTOSAVE = "_autosave"

local _MTAX = {}

_MTAX.__index = _MTAX

function _MTAX:New()
    local Instance = setmetatable({}, self)
    return Instance
end

function _MTAX:Init()
    self.Autosave = AUTOSAVE
    self.Others = {}
    self.RootAttributes = {}
    self.TagOf = {}

    for Tag, Kind in pairs(TAGS) do
        self.TagOf[Kind] = Tag
    end
end

---@param Name string
---@return string
function _MTAX:PathOf(Name)
    return FOLDER .. "/" .. Name .. ".map"
end

---@param Value number
---@return string
function _MTAX:Number(Value)
    local Text = ("%.5f"):format(Value):gsub("0+$", ""):gsub("%.$", "")
    return Text == "-0" and "0" or Text
end

---@param Attributes table
---@return string
function _MTAX:AttributeText(Attributes)
    local Parts, Written = {}, {}
    local function Add(Key)
        if Written[Key] or Attributes[Key] == nil then
            return
        end

        Written[Key] = true
        Parts[#Parts + 1] = (' %s="%s"'):format(Key, (tostring(Attributes[Key]):gsub('[&<>"]', ESCAPES)))
    end

    for _, Key in ipairs(BASE_ORDER) do
        Add(Key)
    end

    local Rest = {}
    for Key in pairs(Attributes) do
        Rest[#Rest + 1] = Key
    end

    table.sort(Rest)
    for _, Key in ipairs(Rest) do
        Add(Key)
    end

    return table.concat(Parts)
end

---@param Item table
---@return table
function _MTAX:AttributesOf(Item)
    local Out = {}
    for Key, Value in pairs(Item.attributes) do
        Out[Key] = Value
    end

    Out.id = Item.name ~= "" and Item.name or ("%s (%d)"):format(PLAIN_NAMES[Item.type], Item.id)
    if Item.group ~= "" then
        Out.editorGroup = Item.group
    end

    if Item.locked then
        Out.editorLocked = "true"
    end

    if Item.type == "water" then
        for Index, Point in ipairs(Item.points) do
            Out["posX" .. Index] = self:Number(Item.x + Point[1])
            Out["posY" .. Index] = self:Number(Item.y + Point[2])
            Out["posZ" .. Index] = self:Number(Item.z + Point[3])
        end
    else
        Out.posX, Out.posY, Out.posZ = self:Number(Item.x), self:Number(Item.y), self:Number(Item.z)
    end

    if Item.model then
        Out.model = getModelName(Item.model) or tostring(Item.model)
    end

    if Item.type == "removal" then
        Out.lodModel, Out.radius = tostring(Item.lodModel), self:Number(Item.radius)
    end

    if Item.type == "removal" or Item.type == "object" or Item.type == "vehicle" then
        Out.rotX, Out.rotY, Out.rotZ = self:Number(Item.rx), self:Number(Item.ry), self:Number(Item.rz)
    elseif Item.type == "ped" then
        Out.rotZ = self:Number(Item.rz)
    elseif Item.type == "marker" then
        Out.size = self:Number(Item.sx)
    end

    if Item.type == "object" or Item.type == "removal" or Item.interior ~= 0 then
        Out.interior = tostring(Item.interior)
    end

    if Item.type == "object" or Item.type ~= "removal" and Item.dimension ~= 0 then
        Out.dimension = tostring(Item.dimension)
    end

    if Item.type == "object" then
        if Item.sx == Item.sy and Item.sy == Item.sz then
            Out.scale = self:Number(Item.sx)
        else
            Out.scaleX, Out.scaleY, Out.scaleZ = self:Number(Item.sx), self:Number(Item.sy), self:Number(Item.sz)
        end
    end

    return Out
end

---@param Node table
---@param Indent string
---@param Out table
function _MTAX:NodeText(Node, Indent, Out)
    local Head = Indent .. "<" .. Node.name .. self:AttributeText(Node.attributes)
    local Text = Node.text:gsub('[&<>"]', ESCAPES)
    if #Node.children == 0 then
        Out[#Out + 1] = Head .. (Text == "" and "/>" or ">" .. Text .. "</" .. Node.name .. ">")
        return
    end

    Out[#Out + 1] = Head .. ">" .. Text:match("^%s*(.-)%s*$")
    for _, Child in ipairs(Node.children) do
        self:NodeText(Child, Indent .. "    ", Out)
    end

    Out[#Out + 1] = Indent .. "</" .. Node.name .. ">"
end

---@param Name string
---@return boolean
function _MTAX:Write(Name)
    local Out = { "<map" .. self:AttributeText(self.RootAttributes) .. ">" }
    for _, Kind in ipairs(WRITE_ORDER) do
        for _, Item in ipairs(Items:Sorted(Kind)) do
            Out[#Out + 1] = "    <" .. self.TagOf[Kind] .. self:AttributeText(self:AttributesOf(Item)) .. "/>"
        end
    end

    for _, Node in ipairs(self.Others) do
        self:NodeText(Node, "    ", Out)
    end

    Out[#Out + 1] = "</map>\n"

    if Name ~= self.Autosave and fileExists(self:PathOf(Name)) then
        fileCopy(self:PathOf(Name), PREVIOUS .. Name .. ".map", true)
    end

    local Handle = fileCreate(self:PathOf(Name))
    if not Handle then
        return false
    end

    local Text = table.concat(Out, "\n")
    local Written = fileWrite(Handle, Text)
    fileClose(Handle)
    return Written == #Text
end

---@param Node table
---@return table
function _MTAX:Capture(Node)
    local Captured = {
        name = xmlNodeGetName(Node),
        attributes = xmlNodeGetAttributes(Node) or {},
        text = xmlNodeGetValue(Node) or "",
        children = {},
    }

    for _, Child in ipairs(xmlNodeGetChildren(Node) or {}) do
        Captured.children[#Captured.children + 1] = self:Capture(Child)
    end

    return Captured
end

---@param Attributes table
---@param Raw table
function _MTAX:ReadWater(Attributes, Raw)
    local Corners, X, Y, Z = {}, 0, 0, 0
    for Index = 1, 4 do
        local PX, PY, PZ =
            tonumber(Attributes["posX" .. Index]),
            tonumber(Attributes["posY" .. Index]),
            tonumber(Attributes["posZ" .. Index])
        if not PX or not PY or not PZ then
            break
        end

        Corners[Index] = { PX, PY, PZ }
        X, Y, Z = X + PX, Y + PY, Z + PZ
        for _, Axis in ipairs({ "posX", "posY", "posZ" }) do
            Raw.attributes[Axis .. Index] = nil
        end
    end

    if #Corners < 3 then
        return
    end

    Raw.x, Raw.y, Raw.z = X / #Corners, Y / #Corners, Z / #Corners
    Raw.points = {}
    for Index, Corner in ipairs(Corners) do
        Raw.points[Index] = { Corner[1] - Raw.x, Corner[2] - Raw.y, Corner[3] - Raw.z }
    end
end

---@param Kind? string
---@param Id number
---@return string|number
function _MTAX:ReadName(Kind, Id)
    if not Id or Id:match("^" .. PLAIN_NAMES[Kind] .. " %(%d+%)$") then
        return ""
    end

    return Id
end

---@param Kind? string
---@param Attributes table
---@return boolean
function _MTAX:ReadNode(Kind, Attributes)
    local Scale = tonumber(Attributes.scale) or 1
    local Raw = {
        type = Kind,
        name = self:ReadName(Kind, Attributes.id),
        group = Attributes.editorGroup,
        locked = Attributes.editorLocked == "true",
        x = Attributes.posX,
        y = Attributes.posY,
        z = Attributes.posZ,
        rx = Attributes.rotX,
        ry = Attributes.rotY,
        rz = Attributes.rotZ,
        sx = Attributes.scaleX or Scale,
        sy = Attributes.scaleY or Scale,
        sz = Attributes.scaleZ or Scale,
        interior = Attributes.interior,
        dimension = Attributes.dimension,
        lodModel = Attributes.lodModel,
        radius = Attributes.radius,
        attributes = {},
    }

    for Key, Value in pairs(Attributes) do
        Raw.attributes[Key] = Value
    end

    if Attributes.model then
        local Info = not tonumber(Attributes.model) and getModelInfo(Attributes.model)
        Raw.model = tonumber(Attributes.model) or Info and Info.id
    end

    if Kind == "removal" then
        if not tonumber(Attributes.radius) then
            return false
        end

        Raw.attributes.lodModel, Raw.attributes.radius = nil, nil
    elseif Kind == "marker" then
        local Size = tonumber(Attributes.size) or 4
        Raw.sx, Raw.sy, Raw.sz = Size, Size, Size
        Raw.attributes.size = nil
    elseif Kind == "water" then
        self:ReadWater(Attributes, Raw)
    end

    local Item = Items:Clean(Raw, Items:NewId())
    return Item and Items:Put(Item.id, Item)
end

---@param Name string
---@return boolean
---@return string|nil
---@return string|nil
function _MTAX:Open(Name)
    local Path = self:PathOf(Name)
    local Document = fileExists(Path) and xmlLoadFile(Path, true)
    if not Document then
        return false, "CannotRead", Path
    end

    if xmlNodeGetName(Document) ~= "map" then
        xmlUnloadFile(Document)
        return false, "NotAMap", Name
    end

    self:Clear()
    self.RootAttributes = xmlNodeGetAttributes(Document) or {}
    for _, Node in ipairs(xmlNodeGetChildren(Document) or {}) do
        local Kind = TAGS[xmlNodeGetName(Node)]
        local Simple = Kind and #(xmlNodeGetChildren(Node) or {}) == 0
        if not Simple or not self:ReadNode(Kind, xmlNodeGetAttributes(Node) or {}) then
            self.Others[#self.Others + 1] = self:Capture(Node)
        end
    end

    xmlUnloadFile(Document)
    return true
end

function _MTAX:Clear()
    Items:Clear()
    self.Others, self.RootAttributes = {}, {}
end

---@param Name string
---@return string|nil
function _MTAX:CleanName(Name)
    if type(Name) ~= "string" then
        return nil
    end

    Name = Name:gsub("%.map$", ""):gsub("%s+", "_"):gsub("[^%w_%-]", "")
    if Name == "" or #Name > 48 then
        return nil
    end

    return Name
end

---@param Name string
---@return boolean
function _MTAX:Exists(Name)
    return fileExists(self:PathOf(Name))
end

---@param Name string
---@return boolean
function _MTAX:Known(Name)
    for _, Other in ipairs(self:Names()) do
        if Other == Name then
            return true
        end
    end

    return false
end

---@return table
function _MTAX:Names()
    local Names = {}
    for _, Entry in ipairs(pathListDir(FOLDER) or {}) do
        local Name = Entry:match("^(.+)%.map$")
        if Name then
            Names[#Names + 1] = Name
        end
    end

    table.sort(Names, function(A, B)
        return A:lower() < B:lower()
    end)
    return Names
end

---@return boolean
function _MTAX:Recoverable()
    local Path = self:PathOf(self.Autosave)
    local Handle = fileExists(Path) and fileOpen(Path, true)
    if not Handle then
        return false
    end

    local Text = fileRead(Handle, math.min(4096, fileGetSize(Handle)))
    fileClose(Handle)
    return type(Text) == "string" and Text:find("<%a+[^>]*/>") ~= nil
end

---@param Name string
---@param Other string
---@return boolean
function _MTAX:Rename(Name, Other)
    return fileRename(self:PathOf(Name), self:PathOf(Other))
end

---@param Name string
---@param Other string
---@return boolean
function _MTAX:Duplicate(Name, Other)
    return fileCopy(self:PathOf(Name), self:PathOf(Other), false)
end

---@param Name string
---@return boolean
function _MTAX:Remove(Name)
    return fileCopy(self:PathOf(Name), REMOVED .. Name .. ".map", true) and fileDelete(self:PathOf(Name))
end

Files = _MTAX:New()

Files:Init()
