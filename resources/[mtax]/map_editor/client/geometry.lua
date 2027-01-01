---@alias Element userdata

local BOUNDS_RETRY = 500
local EDGES = {
    { 1, 2 }, { 2, 4 }, { 4, 3 }, { 3, 1 }, { 5, 6 }, { 6, 8 }, { 8, 7 }, { 7, 5 }, { 1, 5 }, { 2, 6 }, { 3, 7 },
    { 4, 8 },
}
local GUESSED = {
    vehicle = { -1.1, -2.6, -0.8, 1.1, 2.6, 0.8 },
    ped = { -0.4, -0.4, -1, 0.4, 0.4, 0.9 },
    pickup = { -0.4, -0.4, -0.4, 0.4, 0.4, 0.4 },
    blip = { -0.5, -0.5, -0.5, 0.5, 0.5, 0.5 },
    object = { -0.5, -0.5, -0.5, 0.5, 0.5, 0.5 },
}
local LETTERS = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"

local _MTAX = {}

_MTAX.__index = _MTAX

function _MTAX:New()
    local Instance = setmetatable({}, self)
    return Instance
end

function _MTAX:Init()
    self.BoundsCache = {}
    self.LastProbe = {}
    self.Meshes = nil
end

---@param A table
---@param B table
---@return number
function _MTAX:Dot(A, B)
    return A[1] * B[1] + A[2] * B[2] + A[3] * B[3]
end

---@param A table
---@param B table
---@return table
function _MTAX:Cross(A, B)
    return { A[2] * B[3] - A[3] * B[2], A[3] * B[1] - A[1] * B[3], A[1] * B[2] - A[2] * B[1] }
end

---@param A table
---@return number
function _MTAX:Length(A)
    return math.sqrt(self:Dot(A, A))
end

---@param A table
---@param B table
---@return table
function _MTAX:Minus(A, B)
    return { A[1] - B[1], A[2] - B[2], A[3] - B[3] }
end

---@param A table
---@param Direction table
---@param Amount number
---@return table
function _MTAX:Along(A, Direction, Amount)
    return { A[1] + Direction[1] * Amount, A[2] + Direction[2] * Amount, A[3] + Direction[3] * Amount }
end

---@param A table
---@return table
function _MTAX:Normalize(A)
    local Size = self:Length(A)
    if Size < 1e-9 then
        return { 0, 0, 1 }
    end

    return { A[1] / Size, A[2] / Size, A[3] / Size }
end

---@param Vector table
---@param Axis table
---@param Degrees number
---@return table
function _MTAX:Spin(Vector, Axis, Degrees)
    local Angle = math.rad(Degrees)
    local Sine, Cosine = math.sin(Angle), math.cos(Angle)
    local Side, Rest = self:Cross(Axis, Vector), self:Dot(Axis, Vector) * (1 - Cosine)
    return {
        Vector[1] * Cosine + Side[1] * Sine + Axis[1] * Rest,
        Vector[2] * Cosine + Side[2] * Sine + Axis[2] * Rest,
        Vector[3] * Cosine + Side[3] * Sine + Axis[3] * Rest,
    }
end

---@param RX number
---@param RY number
---@param RZ number
---@return number
---@return number
---@return number
function _MTAX:VehicleToWorld(RX, RY, RZ)
    RX, RY, RZ = math.rad(RX), math.rad(RY), math.rad(RZ)
    local SX, CX, SY, CY, SZ, CZ = math.sin(RX), math.cos(RX), math.sin(RY), math.cos(RY), math.sin(RZ), math.cos(RZ)
    return math.deg(math.asin(math.max(-1, math.min(1, SX * CY)))),
        math.deg(math.atan(SY, CX * CY)),
        math.deg(math.atan(CX * SZ - SX * SY * CZ, SX * SY * SZ + CX * CZ))
end

---@param RX number
---@param RY number
---@param RZ number
---@return number
---@return number
---@return number
function _MTAX:WorldToVehicle(RX, RY, RZ)
    RX, RY, RZ = math.rad(RX), math.rad(RY), math.rad(RZ)
    local SX, CX, SY, CY, SZ, CZ = math.sin(RX), math.cos(RX), math.sin(RY), math.cos(RY), math.sin(RZ), math.cos(RZ)
    return math.deg(math.atan(SX, CX * CY)),
        math.deg(math.asin(math.max(-1, math.min(1, CX * SY)))),
        math.deg(math.atan(CY * SZ + SX * SY * CZ, CY * CZ - SX * SY * SZ))
end

---@param RX number
---@param RY number
---@param RZ number
---@return table
---@return table
---@return table
function _MTAX:RotationAxes(RX, RY, RZ)
    RX, RY, RZ = math.rad(RX), math.rad(RY), math.rad(RZ)
    local SX, CX = math.sin(RX), math.cos(RX)
    local SY, CY = math.sin(RY), math.cos(RY)
    local SZ, CZ = math.sin(RZ), math.cos(RZ)
    return { CZ * CY - SZ * SX * SY, CY * SZ + CZ * SX * SY, -CX * SY },
        { -CX * SZ, CZ * CX, SX },
        { CZ * SY + CY * SZ * SX, SZ * SY - CZ * CY * SX, CX * CY }
end

---@param Item table
---@return table
---@return table
---@return table
function _MTAX:ItemAxes(Item)
    if Item.type == "vehicle" then
        return self:RotationAxes(self:VehicleToWorld(Item.rx, Item.ry, Item.rz))
    end

    if Item.type == "ped" then
        return self:RotationAxes(0, 0, Item.rz)
    end

    if not Types.Turns[Item.type] and Item.type ~= "removal" then
        return self:RotationAxes(0, 0, 0)
    end

    return self:RotationAxes(Item.rx, Item.ry, Item.rz)
end

---@param Degrees number
---@return number
function _MTAX:Clean(Degrees)
    Degrees = Degrees % 360
    if Degrees > 359.99995 then
        return 0
    end

    return math.floor(Degrees * 1e4 + 0.5) / 1e4
end

---@param Kind? string
---@param Right table
---@param Front table
---@param Up table
---@return number
---@return number
---@return number
function _MTAX:AnglesOf(Kind, Right, Front, Up)
    local RX = math.asin(math.max(-1, math.min(1, Front[3])))
    local RY, RZ
    if math.abs(Front[3]) > 0.99999 then
        RY, RZ = 0, math.atan(Right[2], Right[1])
    else
        RY, RZ = math.atan(-Right[3], Up[3]), math.atan(-Front[1], Front[2])
    end

    RX, RY, RZ = math.deg(RX), math.deg(RY), math.deg(RZ)
    if Kind == "vehicle" then
        RX, RY, RZ = self:WorldToVehicle(RX, RY, RZ)
    end

    if Kind == "ped" then
        return 0, 0, self:Clean(RZ)
    end

    return self:Clean(RX), self:Clean(RY), self:Clean(RZ)
end

---@param Element? Element
---@return table|nil
function _MTAX:ReadBounds(Element)
    local MinX, MinY, MinZ, MaxX, MaxY, MaxZ = getElementBoundingBox(Element)
    if not MinX then
        return nil
    end

    local CX, CY, CZ = (MinX + MaxX) / 4, (MinY + MaxY) / 4, (MinZ + MaxZ) / 4
    return { MinX - CX, MinY - CY, MinZ - CZ, MaxX - CX, MaxY - CY, MaxZ - CZ }
end

---@return table
function _MTAX:ReadMeshes()
    local Digits, List = {}, {}
    for Index = 1, #LETTERS do
        Digits[LETTERS:byte(Index)] = Index - 1
    end

    local Model, Row, Value, Shift = 0, {}, 0, 0
    for Index = 1, #ModelData.Sizes do
        local Digit = Digits[ModelData.Sizes:byte(Index)]
        Value = Value + (Digit % 32) * 2 ^ Shift
        Shift = Shift + 5
        if Digit < 32 then
            local Number = Value // 2
            Row[#Row + 1] = Value % 2 == 1 and -Number or Number
            Value, Shift = 0, 0
            if #Row == 7 then
                Model = Model + math.floor(Row[1])
                List[Model] = {
                    Row[2] / 10, Row[3] / 10, Row[4] / 10, (Row[2] + Row[5]) / 10, (Row[3] + Row[6]) / 10,
                    (Row[4] + Row[7]) / 10,
                }

                Row = {}
            end
        end
    end

    return List
end

---@param Model number
---@return table|nil
function _MTAX:MeshSize(Model)
    self.Meshes = self.Meshes or self:ReadMeshes()
    return self.Meshes[Model]
end

---@param Model number
---@param Element? Element
---@return table|nil
function _MTAX:ModelBounds(Model, Element)
    if self.BoundsCache[Model] then
        return self.BoundsCache[Model]
    end

    local Now = getTickCount()
    if self.LastProbe[Model] and Now - self.LastProbe[Model] < BOUNDS_RETRY then
        return nil
    end

    self.LastProbe[Model] = Now

    local Bounds
    if isElement(Element) then
        Bounds = self:ReadBounds(Element)
    else
        local Probe = createObject(Model, 0, 0, -1000)
        if Probe then
            Bounds = self:ReadBounds(Probe)
            destroyElement(Probe)
        end
    end

    Bounds = Bounds or self:MeshSize(Model)
    self.BoundsCache[Model] = Bounds
    return Bounds
end

---@param Item table
---@param Element? Element
---@return boolean
function _MTAX:IsSizeKnown(Item, Element)
    if Item.type == "object" then
        return self:ModelBounds(Item.model, Element) ~= nil
    end

    if Item.type ~= "vehicle" or self.BoundsCache[Item.model] then
        return true
    end

    return isElement(Element) and isElementStreamedIn(Element) and self:ModelBounds(Item.model, Element) ~= nil
end

---@param Item table
---@param Element? Element
---@return table
function _MTAX:ItemBounds(Item, Element)
    if Item.type == "object" or Item.type == "removal" then
        return self:ModelBounds(Item.model, Element) or GUESSED.object
    end

    if Item.type == "vehicle" or Item.type == "ped" then
        local Seen = isElement(Element) and isElementStreamedIn(Element)
        return self.BoundsCache[Item.model] or Seen and self:ModelBounds(Item.model, Element) or GUESSED[Item.type]
    end

    if Item.type == "marker" then
        local Half = math.max(0.3, Item.sx / 2)
        return { -Half, -Half, 0, Half, Half, Half * 2 }
    end

    if Item.type == "water" then
        local Box = { math.huge, math.huge, math.huge, -math.huge, -math.huge, -math.huge }
        for _, Point in ipairs(Item.points) do
            for Axis = 1, 3 do
                Box[Axis] = math.min(Box[Axis], Point[Axis])
                Box[Axis + 3] = math.max(Box[Axis + 3], Point[Axis])
            end
        end

        return Box
    end

    return GUESSED[Item.type]
end

---@param Item table
---@param Bounds table
---@param Across number
---@param Along number
---@param Height number
---@return table
function _MTAX:PointIn(Item, Bounds, Across, Along, Height)
    local Right, Front, Up = self:ItemAxes(Item)
    local SX, SY, SZ = 1, 1, 1
    if Item.type == "object" then
        SX, SY, SZ = Item.sx, Item.sy, Item.sz
    end

    local X = (Bounds[1] + (Bounds[4] - Bounds[1]) * Across) * SX
    local Y = (Bounds[2] + (Bounds[5] - Bounds[2]) * Along) * SY
    local Z = (Bounds[3] + (Bounds[6] - Bounds[3]) * Height) * SZ
    return {
        Item.x + Right[1] * X + Front[1] * Y + Up[1] * Z,
        Item.y + Right[2] * X + Front[2] * Y + Up[2] * Z,
        Item.z + Right[3] * X + Front[3] * Y + Up[3] * Z,
    }
end

---@param Item table
---@param Element? Element
---@return table
function _MTAX:ItemMiddle(Item, Element)
    return self:PointIn(Item, self:ItemBounds(Item, Element), 0.5, 0.5, 0.5)
end

---@param Item table
---@param Bounds table
---@return table
function _MTAX:CornersOf(Item, Bounds)
    local Right, Front, Up = self:ItemAxes(Item)
    local SX, SY, SZ = 1, 1, 1
    if Item.type == "object" then
        SX, SY, SZ = Item.sx, Item.sy, Item.sz
    end

    local List = {}
    for _, Z in ipairs({ Bounds[3] * SZ, Bounds[6] * SZ }) do
        for _, Y in ipairs({ Bounds[2] * SY, Bounds[5] * SY }) do
            for _, X in ipairs({ Bounds[1] * SX, Bounds[4] * SX }) do
                List[#List + 1] = {
                    Item.x + Right[1] * X + Front[1] * Y + Up[1] * Z,
                    Item.y + Right[2] * X + Front[2] * Y + Up[2] * Z,
                    Item.z + Right[3] * X + Front[3] * Y + Up[3] * Z,
                }
            end
        end
    end

    return List
end

---@param Item table
---@param Element? Element
---@return table
function _MTAX:ItemCorners(Item, Element)
    return self:CornersOf(Item, self:ItemBounds(Item, Element))
end

---@param Item table
---@param Element? Element
---@return number
---@return number
function _MTAX:WorldBox(Item, Element)
    local Low, High = { math.huge, math.huge, math.huge }, { -math.huge, -math.huge, -math.huge }
    for _, Corner in ipairs(self:ItemCorners(Item, Element)) do
        for Axis = 1, 3 do
            Low[Axis] = math.min(Low[Axis], Corner[Axis])
            High[Axis] = math.max(High[Axis], Corner[Axis])
        end
    end

    return Low, High
end

---@param List table
---@return number
---@return number
function _MTAX:ItemsBox(List)
    local Low, High = { math.huge, math.huge, math.huge }, { -math.huge, -math.huge, -math.huge }
    for _, Item in ipairs(List) do
        local A, B = self:WorldBox(Item)
        for Axis = 1, 3 do
            Low[Axis], High[Axis] = math.min(Low[Axis], A[Axis]), math.max(High[Axis], B[Axis])
        end
    end

    return Low, High
end

---@param Item table
---@param Element? Element
---@return number
---@return number
---@return number
function _MTAX:ItemSize(Item, Element)
    local Bounds = self:ItemBounds(Item, Element)
    local SX, SY, SZ = 1, 1, 1
    if Item.type == "object" then
        SX, SY, SZ = Item.sx, Item.sy, Item.sz
    end

    return (Bounds[4] - Bounds[1]) * SX, (Bounds[5] - Bounds[2]) * SY, (Bounds[6] - Bounds[3]) * SZ
end

---@param Item table
---@param Element? Element
---@param NX number
---@param NY number
---@param NZ number
---@return number
function _MTAX:SupportDistance(Item, Element, NX, NY, NZ)
    local Furthest = -math.huge
    for _, Corner in ipairs(self:ItemCorners(Item, Element)) do
        Furthest = math.max(
            Furthest,
            -((Corner[1] - Item.x) * NX + (Corner[2] - Item.y) * NY + (Corner[3] - Item.z) * NZ)
        )
    end

    return Furthest
end

---@param Item table
---@param Element? Element
---@param Color table
---@param Width number
function _MTAX:DrawItemBox(Item, Element, Color, Width)
    if Item.type == "water" then
        local Order = #Item.points == 4 and { 1, 2, 4, 3 } or { 1, 2, 3 }
        for Index, Corner in ipairs(Order) do
            local A, B = Item.points[Corner], Item.points[Order[Index % #Order + 1]]
            dxDrawLine3D(
                Item.x + A[1], Item.y + A[2], Item.z + A[3], Item.x + B[1], Item.y + B[2], Item.z + B[3], Color,
                Width
            )
        end

        return
    end

    local Points = self:ItemCorners(Item, Element)
    for _, Edge in ipairs(EDGES) do
        local A, B = Points[Edge[1]], Points[Edge[2]]
        dxDrawLine3D(A[1], A[2], A[3], B[1], B[2], B[3], Color, Width)
    end
end

---@param From table
---@param Way table
---@param Item table
---@param Element? Element
---@return number|nil
function _MTAX:RayHitsItem(From, Way, Item, Element)
    local Bounds = self:ItemBounds(Item, Element)
    local Right, Front, Up = self:ItemAxes(Item)
    local SX, SY, SZ = 1, 1, 1
    if Item.type == "object" then
        SX, SY, SZ = Item.sx, Item.sy, Item.sz
    end

    local Offset = { From[1] - Item.x, From[2] - Item.y, From[3] - Item.z }
    local Scale = { SX, SY, SZ }
    local Near, Far = 0, math.huge
    for Axis, Direction in ipairs({ Right, Front, Up }) do
        local Start, Speed = self:Dot(Offset, Direction), self:Dot(Way, Direction)
        local Low, High = Bounds[Axis] * Scale[Axis], Bounds[Axis + 3] * Scale[Axis]
        if math.abs(Speed) < 1e-9 then
            if Start < Low or Start > High then
                return nil
            end
        else
            local A, B = (Low - Start) / Speed, (High - Start) / Speed
            if A > B then
                A, B = B, A
            end

            Near, Far = math.max(Near, A), math.min(Far, B)
            if Near > Far then
                return nil
            end
        end
    end

    return Near
end

Geometry = _MTAX:New()

Geometry:Init()
