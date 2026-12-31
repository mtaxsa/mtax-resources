---@alias Element userdata

local SENSITIVITY = 0.0022
local PITCH_LIMIT = 1.55
local JUMP_LIMIT = 0.6
local FAST, SLOW = 3, 0.2
local SPEED_MIN, SPEED_MAX = 1, 400
local FOLLOW_INTERVAL = 100
local EASE = 12
local TRAVEL_TIME = 220
local FIELD_OF_VIEW = 70
local EDGE = 1
local SIDES = {
    front = { 180, 0 },
    back = { 0, 0 },
    right = { 270, 0 },
    left = { 90, 0 },
    top = { 0, -88.8 },
    bottom = { 0, 88.8 },
}

local _MTAX = {}

_MTAX.__index = _MTAX

function _MTAX:New()
    local Instance = setmetatable({}, self)
    return Instance
end

function _MTAX:Init()
    self.X, self.Y, self.Z = 0, 0, 0
    self.Yaw, self.Pitch = 0, 0
    self.Speed = 25
    self.Sensitivity = 1

    self.Width, self.Height = 1920, 1080
    self.CenterX, self.CenterY = 960, 540
    self.Velocity = { 0, 0, 0 }
    self.Travel = nil
    self.LastFollow = 0
end

function _MTAX:Start()
    local X, Y, Z, LX, LY, LZ = getCameraMatrix()
    local DX, DY, DZ = LX - X, LY - Y, LZ - Z
    local Size = math.sqrt(DX * DX + DY * DY + DZ * DZ)
    self.X, self.Y, self.Z = X, Y, Z
    self.Yaw = math.atan(DX, DY)
    self.Pitch = math.asin(math.max(-1, math.min(1, DZ / math.max(Size, 0.001))))
    self:Resize()
    self.Velocity, self.Travel = { 0, 0, 0 }, nil
end

function _MTAX:Resize()
    self.Width, self.Height = guiGetScreenSize()
    self.CenterX, self.CenterY = math.floor(self.Width / 2), math.floor(self.Height / 2)
end

---@return number
---@return number
function _MTAX:Screen()
    return self.Width, self.Height
end

---@return number
function _MTAX:Focal()
    local Right, _, Ahead = self:Axes()
    local Place = Geometry:Along(self:Place(), Ahead, 10)
    local Side = Geometry:Along(Place, Right, 1)
    local A, B =
        getScreenFromWorldPosition(Place[1], Place[2], Place[3], EDGE),
        getScreenFromWorldPosition(Side[1], Side[2], Side[3], EDGE)
    return A and B and math.abs(B - A) * 10 or 1000
end

function _MTAX:Recenter()
    setCursorPosition(self.CenterX, self.CenterY)
end

---@param Value number
---@return number
function _MTAX:ClampPitch(Value)
    return math.max(-PITCH_LIMIT, math.min(PITCH_LIMIT, Value))
end

---@param CursorX number
---@param CursorY number
---@return number
---@return number
function _MTAX:Drag(CursorX, CursorY)
    local DX, DY = CursorX - self.CenterX, CursorY - self.CenterY
    if DX == 0 and DY == 0 then
        return 0, 0
    end

    setCursorPosition(self.CenterX, self.CenterY)
    if math.abs(DX) > self.CenterX * JUMP_LIMIT or math.abs(DY) > self.CenterY * JUMP_LIMIT then
        return 0, 0
    end

    return DX, DY
end

---@param DX number
---@param DY number
function _MTAX:Look(DX, DY)
    self.Travel = nil
    self.Yaw = self.Yaw + DX * SENSITIVITY * self.Sensitivity
    self.Pitch = self:ClampPitch(self.Pitch - DY * SENSITIVITY * self.Sensitivity)
end

---@return number
---@return number
---@return number
function _MTAX:Direction()
    local Flat = math.cos(self.Pitch)
    return math.sin(self.Yaw) * Flat, math.cos(self.Yaw) * Flat, math.sin(self.Pitch)
end

---@return table
---@return table
---@return table
function _MTAX:Axes()
    local Ahead = { self:Direction() }
    local Right = { math.cos(self.Yaw), -math.sin(self.Yaw), 0 }
    return Right, Geometry:Cross(Right, Ahead), Ahead
end

---@return table
function _MTAX:Place()
    return { self.X, self.Y, self.Z }
end

---@param DX number
---@param DY number
---@param Pivot table
function _MTAX:Orbit(DX, DY, Pivot)
    local Distance = Geometry:Length(Geometry:Minus(Pivot, self:Place()))
    local Before = { self:Direction() }
    local ToPivot = Geometry:Normalize(Geometry:Minus(Pivot, self:Place()))
    self:Look(DX, DY)
    local TurnedYaw = DX * SENSITIVITY * self.Sensitivity
    local After = { self:Direction() }
    local Moved = Geometry:Spin(ToPivot, { 0, 0, 1 }, -math.deg(TurnedYaw))
    local Right = { math.cos(self.Yaw), -math.sin(self.Yaw), 0 }
    local Rise = math.asin(math.max(-1, math.min(1, After[3]))) - math.asin(math.max(-1, math.min(1, Before[3])))
    Moved = Geometry:Spin(Moved, Right, math.deg(Rise))
    self.X, self.Y, self.Z =
        Pivot[1] - Moved[1] * Distance, Pivot[2] - Moved[2] * Distance, Pivot[3] - Moved[3] * Distance
end

---@param DX number
---@param DY number
---@param MetresPerPixel number
function _MTAX:Pan(DX, DY, MetresPerPixel)
    self.Travel = nil
    local Right, Up = self:Axes()
    local Place = Geometry:Along(Geometry:Along(self:Place(), Right, -DX * MetresPerPixel), Up, DY * MetresPerPixel)
    self.X, self.Y, self.Z = Place[1], Place[2], Place[3]
end

---@param Place table
---@param Steps number
function _MTAX:Toward(Place, Steps)
    self.Travel = nil
    local Way = Geometry:Minus(Place, self:Place())
    local Distance = Geometry:Length(Way)
    local Amount = Steps > 0 and math.max(Distance * 0.18, 0.4) or -math.max(Distance * 0.22, 0.6)
    local Moved = Geometry:Along(self:Place(), Geometry:Normalize(Way), Amount)
    self.X, self.Y, self.Z = Moved[1], Moved[2], Moved[3]
end

---@param Factor number
function _MTAX:ChangeSpeed(Factor)
    self.Speed = math.max(SPEED_MIN, math.min(SPEED_MAX, self.Speed * Factor))
end

---@param Middle table
---@param Radius number
function _MTAX:Frame(Middle, Radius)
    local DX, DY, DZ = self:Direction()
    local Distance = math.max(Radius, 0.4) * 2.1 + 1
    self.Travel = {
        At = getTickCount(),
        From = self:Place(),
        To = { Middle[1] - DX * Distance, Middle[2] - DY * Distance, Middle[3] - DZ * Distance },
    }

    self.Speed = math.max(4, math.min(60, Radius * 4))
end

---@param Place table
function _MTAX:Go(Place)
    if Geometry:Length(Geometry:Minus(Place, self:Goal())) < 0.01 then
        return
    end

    self.Travel = { At = getTickCount(), From = self:Place(), To = { Place[1], Place[2], Place[3] } }
end

---@return table
function _MTAX:Goal()
    return self.Travel and { self.Travel.To[1], self.Travel.To[2], self.Travel.To[3] } or self:Place()
end

---@param Name string
---@param Middle table
---@param Radius number
function _MTAX:Side(Name, Middle, Radius)
    local Side = SIDES[Name]
    self.Yaw, self.Pitch = math.rad(Side[1]), math.rad(Side[2])
    if Middle then
        self:Frame(Middle, Radius)
    end
end

---@param Way table
---@param Milliseconds number
function _MTAX:Update(Way, Milliseconds)
    local Fast, Slow = getKeyState("lshift"), getKeyState("lalt")
    local Speed = self.Speed * (Fast and FAST or Slow and SLOW or 1)
    local Right, _, Ahead = self:Axes()
    local Blend = math.min(1, Milliseconds / 1000 * EASE)
    for Axis = 1, 3 do
        local Wanted = (Ahead[Axis] * Way.Forward + Right[Axis] * Way.Side + (Axis == 3 and Way.Rise or 0)) * Speed
        self.Velocity[Axis] = self.Velocity[Axis] + (Wanted - self.Velocity[Axis]) * Blend
        if math.abs(self.Velocity[Axis]) < 0.001 then
            self.Velocity[Axis] = 0
        end
    end

    if Way.Forward ~= 0 or Way.Side ~= 0 or Way.Rise ~= 0 then
        self.Travel = nil
    end

    local Now = getTickCount()
    if self.Travel then
        local Part = math.min(1, (Now - self.Travel.At) / TRAVEL_TIME)
        local Soft = 1 - (1 - Part) ^ 3
        self.X = self.Travel.From[1] + (self.Travel.To[1] - self.Travel.From[1]) * Soft
        self.Y = self.Travel.From[2] + (self.Travel.To[2] - self.Travel.From[2]) * Soft
        self.Z = self.Travel.From[3] + (self.Travel.To[3] - self.Travel.From[3]) * Soft
        if Part >= 1 then
            self.Travel = nil
        end
    else
        local Step = math.min(Milliseconds, 100) / 1000
        self.X, self.Y, self.Z =
            self.X + self.Velocity[1] * Step, self.Y + self.Velocity[2] * Step, self.Z + self.Velocity[3] * Step
    end

    setCameraMatrix(
        self.X, self.Y, self.Z, self.X + Ahead[1], self.Y + Ahead[2], self.Z + Ahead[3], 0, FIELD_OF_VIEW
    )

    if Now - self.LastFollow >= FOLLOW_INTERVAL then
        self.LastFollow = Now
        setElementPosition(localPlayer, self.X, self.Y, self.Z)
    end
end

Camera = _MTAX:New()

Camera:Init()
