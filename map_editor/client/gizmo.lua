---@alias Element userdata

local PIXELS, NEAR, OUTER_RING = 95, 9, 1.18
local PLANE_FROM, PLANE_TO = 0.26, 0.5
local RING_STEPS = 48
local WHOLE, PLANES = 3, 4
local SLOW = 0.1
local SCALE_MIN, SCALE_MAX, SCALE_STEP, SCALE_PIXELS = 0.01, 1000, 0.1, 150
local BOX_REACH, BOX_LIMIT, BOX_PULL = 40, 150, 0.12
local LIFT_SPEED = 3
local TWIST_STEP, TWIST_BIG, TWIST_FINE = 15, 45, 1
local LONG = 60
local COLORS = { { 235, 80, 70 }, { 110, 210, 90 }, { 80, 150, 255 } }
local LIT = { 255, 230, 120 }
local AXIS_NAMES = { "X", "Y", "Z" }
local BALL = { { 1, "X" }, { 2, "Y" }, { 3, "Z" } }
local BALL_SIDES = { { "right", "left" }, { "front", "back" }, { "top", "bottom" } }

local _MTAX = {}

_MTAX.__index = _MTAX

function _MTAX:New()
    local Instance = setmetatable({}, self)
    return Instance
end

function _MTAX:Init()
    --- Kept in the preferences file and sent to the page with these same keys
    self.Tool = {
        mode = "move",
        own = false,
        snap = false,
        snapTo = "steps",
        step = 0.25,
        turnStep = 15,
        pivot = "middle",
        slide = true,
        lean = false,
        onlyMap = false,
    }

    self.Hot = nil
    self.Drag = nil
end

---@param Rgb table
---@param Alpha? number
---@return number
function _MTAX:Paint(Rgb, Alpha)
    return tocolor(Rgb[1], Rgb[2], Rgb[3], Alpha or 255)
end

---@param Place table
---@return table|nil
function _MTAX:Project(Place)
    local X, Y = getScreenFromWorldPosition(Place[1], Place[2], Place[3], 3, true)
    if not X then
        return nil
    end

    return { X, Y }
end

---@param A table
---@param B table
---@param Color table
---@param Width number
function _MTAX:LineBetween(A, B, Color, Width)
    local From, To = self:Project(A), self:Project(B)
    if From and To then
        dxDrawLine(From[1], From[2], To[1], To[2], Color, Width)
    end
end

---@param X number
---@param Y number
---@param A table
---@param B table
---@return number
function _MTAX:AwayFrom(X, Y, A, B)
    local DX, DY = B[1] - A[1], B[2] - A[2]
    local Size = DX * DX + DY * DY
    local Part = Size > 0 and math.max(0, math.min(1, ((X - A[1]) * DX + (Y - A[2]) * DY) / Size)) or 0
    return math.sqrt((X - A[1] - DX * Part) ^ 2 + (Y - A[2] - DY * Part) ^ 2)
end

---@param Place table
---@param Unit number
---@return number|nil
function _MTAX:Metres(Place, Unit)
    local Middle = self:Project(Place)
    if not Middle then
        return nil
    end

    local Right = Camera:Axes()
    local Shift = math.max(0.01, Geometry:Length(Geometry:Minus(Place, Camera:Place())) * 0.05)
    local Beside = self:Project(Geometry:Along(Place, Right, Shift))
    if not Beside then
        return nil
    end

    local Pixels = math.sqrt((Beside[1] - Middle[1]) ^ 2 + (Beside[2] - Middle[2]) ^ 2)
    return Pixels > 0.01 and PIXELS * Unit * Shift / Pixels or nil
end

---@return table
function _MTAX:Movable()
    local List = {}
    for _, Subject in ipairs(Scene.Chosen) do
        if not Subject.item.locked and Subject.item.type ~= "removal" then
            List[#List + 1] = Subject
        end
    end

    return List
end

---@param Subjects table
---@return table
function _MTAX:PivotOf(Subjects)
    local Last = Subjects[#Subjects].item
    if #Subjects == 1 or self.Tool.pivot ~= "middle" then
        return { Last.x, Last.y, Last.z }
    end

    local X, Y, Z = 0, 0, 0
    for _, Subject in ipairs(Subjects) do
        X, Y, Z = X + Subject.item.x, Y + Subject.item.y, Z + Subject.item.z
    end

    return { X / #Subjects, Y / #Subjects, Z / #Subjects }
end

---@param Subjects table
---@param Mode? number
---@return table
function _MTAX:AxesFor(Subjects, Mode)
    if self.Tool.own or Mode == "size" and #Subjects == 1 then
        return { Geometry:ItemAxes(Subjects[#Subjects].item) }
    end

    return { { 1, 0, 0 }, { 0, 1, 0 }, { 0, 0, 1 } }
end

---@return table|nil
function _MTAX:Anchor()
    local Subjects = self:Movable()
    if #Subjects == 0 then
        return nil
    end

    return self:PivotOf(Subjects), self:AxesFor(Subjects, self.Tool.mode)
end

---@param Origin table
---@param Axes table
---@param Axis string
---@param Metres number
---@param Step number
---@return table
function _MTAX:RingPoint(Origin, Axes, Axis, Metres, Step)
    local Angle = 2 * math.pi * Step / RING_STEPS
    local A, B = Axes[Axis % 3 + 1], Axes[(Axis + 1) % 3 + 1]
    return Geometry:Along(Geometry:Along(Origin, A, math.cos(Angle) * Metres), B, math.sin(Angle) * Metres)
end

---@param Origin table
---@param Axes table
---@param Across string
---@param Metres number
---@return table|nil
function _MTAX:PlaneCorners(Origin, Axes, Across, Metres)
    local A, B = Axes[Across % 3 + 1], Axes[(Across + 1) % 3 + 1]
    local List = {}
    for Index, Part in ipairs({
        { PLANE_FROM, PLANE_FROM }, { PLANE_TO, PLANE_FROM }, { PLANE_TO, PLANE_TO }, { PLANE_FROM, PLANE_TO },
    }) do
        List[Index] = self:Project(Geometry:Along(Geometry:Along(Origin, A, Part[1] * Metres), B, Part[2] * Metres))
        if not List[Index] then
            return nil
        end
    end

    return List
end

---@param X number
---@param Y number
---@param Unit number
---@return number|nil
function _MTAX:Under(X, Y, Unit)
    local Origin, Axes = self:Anchor()
    local Middle = Origin and self:Project(Origin)
    local Metres = Middle and self:Metres(Origin, Unit)
    if not Metres then
        return nil
    end

    local Best, Hot = NEAR * Unit, nil
    if self.Tool.mode == "turn" then
        for Axis = 1, 3 do
            for Step = 0, RING_STEPS - 1 do
                local A, B =
                    self:Project(self:RingPoint(Origin, Axes, Axis, Metres, Step)),
                    self:Project(self:RingPoint(Origin, Axes, Axis, Metres, Step + 1))
                local Away = A and B and self:AwayFrom(X, Y, A, B)
                if Away and Away < Best then
                    Best, Hot = Away, Axis - 1
                end
            end
        end

        local Distance = math.sqrt((X - Middle[1]) ^ 2 + (Y - Middle[2]) ^ 2)
        if not Hot and math.abs(Distance - PIXELS * Unit * OUTER_RING) < NEAR * Unit * 0.8 then
            Hot = WHOLE
        end

        return Hot
    end

    if math.sqrt((X - Middle[1]) ^ 2 + (Y - Middle[2]) ^ 2) < NEAR * Unit then
        return WHOLE
    end

    for Axis = 1, 3 do
        local Tip = self:Project(Geometry:Along(Origin, Axes[Axis], Metres))
        local Away = Tip and self:AwayFrom(X, Y, Middle, Tip)
        if Away and Away < Best then
            Best, Hot = Away, Axis - 1
        end
    end

    if Hot or self.Tool.mode == "size" then
        return Hot
    end

    for Across = 1, 3 do
        local Corners = self:PlaneCorners(Origin, Axes, Across, Metres)
        local Side = 0
        for Index = 1, Corners and 4 or 0 do
            local A, B = Corners[Index], Corners[Index % 4 + 1]
            Side = Side + ((B[1] - A[1]) * (Y - A[2]) - (B[2] - A[2]) * (X - A[1]) > 0 and 1 or -1)
        end

        if Corners and math.abs(Side) == 4 then
            return PLANES + Across - 1
        end
    end

    return nil
end

---@param From table
---@param Way table
---@param Origin table
---@param Axis string
---@return number
function _MTAX:RayAlong(From, Way, Origin, Axis)
    local Offset = Geometry:Minus(Origin, From)
    local Slant = Geometry:Dot(Axis, Way)
    return (Slant * Geometry:Dot(Way, Offset) - Geometry:Dot(Axis, Offset)) / math.max(1 - Slant * Slant, 1e-3)
end

---@param From table
---@param Way table
---@param Origin table
---@param Across string
---@return table|nil
function _MTAX:RayOnPlane(From, Way, Origin, Across)
    local Slant = Geometry:Dot(Way, Across)
    if math.abs(Slant) < 0.03 then
        return nil
    end

    local Distance = Geometry:Dot(Geometry:Minus(Origin, From), Across) / Slant
    return Distance > 0 and Geometry:Along(From, Way, Distance) or nil
end

---@param X number
---@param Y number
---@param Origin table
---@param Axis string
---@return number
function _MTAX:ScreenAngle(X, Y, Origin, Axis)
    local Middle = self:Project(Origin)
    if not Middle then
        return 0
    end

    local ToEye = Geometry:Minus(Camera:Place(), Origin)
    return math.deg(math.atan(Y - Middle[2], X - Middle[1])) * (Geometry:Dot(Axis, ToEye) < 0 and 1 or -1)
end

---@param Movers table
---@return table
function _MTAX:GatherBoxes(Movers)
    local Moving, Boxes = {}, {}
    for _, Mover in ipairs(Movers) do
        Moving[Mover.Subject.key] = true
    end

    local Lead = Movers[#Movers].Start
    local Interior, Dimension = getElementInterior(localPlayer), getElementDimension(localPlayer)
    for Id, Item in pairs(Scene.List) do
        if #Boxes >= BOX_LIMIT then
            break
        end

        if not Moving["i" .. Id] and not Scene.Hidden[Id] and Item.type ~= "removal" and Item.type ~= "blip"
            and FarView:IsHere(Item, Interior, Dimension)
            and math.abs(Item.x - Lead.x) < BOX_REACH and math.abs(Item.y - Lead.y) < BOX_REACH
            and math.abs(Item.z - Lead.z) < BOX_REACH
        then
            local Low, High = Geometry:WorldBox(Item, Scene.Elements[Id])
            Boxes[#Boxes + 1] = { Low, High }
        end
    end

    return Boxes
end

---@param Movers table
---@return number
---@return number
function _MTAX:SpanOf(Movers)
    local Low, High = { math.huge, math.huge, math.huge }, { -math.huge, -math.huge, -math.huge }
    for _, Mover in ipairs(Movers) do
        local A, B = Geometry:WorldBox(Mover.Start, Mover.Element)
        for Axis = 1, 3 do
            Low[Axis], High[Axis] = math.min(Low[Axis], A[Axis]), math.max(High[Axis], B[Axis])
        end
    end

    return Low, High
end

---@param Drag table
function _MTAX:BegunAt(Drag)
    if Drag.Held < WHOLE then
        Drag.Begun = self:RayAlong(Drag.From, Drag.Way, Drag.Origin, Drag.Axes[Drag.Held + 1])
    elseif Drag.Held >= PLANES then
        Drag.BegunOn = self:RayOnPlane(Drag.From, Drag.Way, Drag.Origin, Drag.Axes[Drag.Held - PLANES + 1])
    end

    Drag.LastAngle = nil
    Drag.Turned = 0
end

---@param Doing string
---@param Held number
---@param Follows boolean
---@param Pointer table
---@return boolean
---@return string|nil
function _MTAX:Begin(Doing, Held, Follows, Pointer)
    local Subjects = self:Movable()
    if #Subjects == 0 then
        return false
    end

    local Movers = {}
    for _, Subject in ipairs(Subjects) do
        local Mover = { Subject = Subject, Start = Types:Copy(Subject.item) }
        if Subject.kind == "world" then
            Subject.ghost = Scene:CreateGhost(Subject.item)
            if Subject.ghost then
                removeWorldModel(
                    Subject.item.model, Scene.RemoveRadius, Subject.item.x, Subject.item.y, Subject.item.z
                )
            end

            Mover.Element = Subject.ghost
        else
            Mover.Element = Scene:Element(Subject.id)
            if Mover.Element and Types.Turns[Subject.item.type] then
                setElementCollisionsEnabled(Mover.Element, false)
            end
        end

        if Subject.kind ~= "world" or Subject.ghost then
            Movers[#Movers + 1] = Mover
        end
    end

    if #Movers == 0 then
        return false, Language.Text.CannotMove
    end

    local Drag = {
        Doing = Doing,
        Held = Held,
        Follows = Follows,
        Movers = Movers,
        Origin = self:PivotOf(Subjects),
        Axes = self:AxesFor(Subjects, Doing),
        From = Pointer.From,
        Way = Pointer.Way,
        X = Pointer.X,
        Y = Pointer.Y,
        AtX = Pointer.X,
        AtY = Pointer.Y,
        Amount = { 0, 0, 0 },
        Degrees = 0,
        Factor = 1,
        Twist = 0,
        Lift = 0,
        Typed = "",
        Turned = 0,
        Told = "",
        Distance = math.max(2, Geometry:Length(Geometry:Minus(self:PivotOf(Subjects), Pointer.From))),
    }

    Drag.Low, Drag.High = self:SpanOf(Movers)
    if self.Tool.snapTo == "boxes" and Doing == "move" then
        Drag.Boxes = self:GatherBoxes(Movers)
    end

    self:BegunAt(Drag)
    self.Drag = Drag
    return true
end

---@param Axis string
---@param Plane boolean
function _MTAX:HoldAxis(Axis, Plane)
    local Drag = self.Drag
    if not Drag then
        return
    end

    local Wanted = Plane and PLANES + Axis - 1 or Axis - 1
    if Drag.Held == Wanted then
        self.Tool.own = not self.Tool.own
        Drag.Axes = self:AxesFor(self:Movable(), Drag.Doing)
    end

    Drag.Held = Wanted
    Drag.Amount, Drag.Degrees, Drag.Factor = { 0, 0, 0 }, 0, 1
    self:BegunAt(Drag)
end

---@param Character string
function _MTAX:Type(Character)
    local Drag = self.Drag
    if Character == "backspace" then
        Drag.Typed = Drag.Typed:sub(1, -2)
    elseif Character == "-" then
        Drag.Typed = Drag.Typed:sub(1, 1) == "-" and Drag.Typed:sub(2) or "-" .. Drag.Typed
    elseif #Drag.Typed < 12 and (Character ~= "." or not Drag.Typed:find(".", 1, true)) then
        Drag.Typed = Drag.Typed .. Character
    end
end

---@param Direction number
function _MTAX:Twist(Direction)
    local Step = getKeyState("lshift") and TWIST_BIG or getKeyState("lalt") and TWIST_FINE or TWIST_STEP
    self.Drag.Twist = (self.Drag.Twist + Step * Direction) % 360
end

---@param Value number
---@param Step number
---@return number
function _MTAX:Rounded(Value, Step)
    return math.floor(Value / Step + 0.5) * Step
end

---@param Drag table
---@param Pointer table
---@return table
function _MTAX:SlideOver(Drag, Pointer)
    local Lead = Drag.Movers[#Drag.Movers]
    local Hit = Scene:Cast(Pointer.From, Pointer.Way)
    if not Hit then
        local Place = Geometry:Along(Pointer.From, Pointer.Way, Drag.Distance)
        return Geometry:Minus(Place, { Lead.Start.x, Lead.Start.y, Lead.Start.z })
    end

    Drag.Distance = Geometry:Length(Geometry:Minus(Hit.place, Pointer.From))
    local Normal = Hit.normal
    if Normal[3] > 0.5 and not self.Tool.lean then
        Normal = { 0, 0, 1 }
    end

    Drag.LeanTo = self.Tool.lean and Normal or nil
    local Gap = Normal[3] > 0.99 and Lead.Start.z - Drag.Low[3]
        or Geometry:SupportDistance(Lead.Start, Lead.element, Normal[1], Normal[2], Normal[3])

    if Drag.LeanTo then
        Gap = -(Geometry:ItemBounds(Lead.Start, Lead.element)[3] * (Lead.Start.type == "object" and Lead.Start.sz or 1))
    end

    local Place = Geometry:Along(Hit.place, Normal, Gap)
    if not Drag.Offset then
        local X, Y = Lead.Start.x - Place[1], Lead.Start.y - Place[2]
        local Close = math.sqrt(X * X + Y * Y) < Geometry:Length(Geometry:Minus(Drag.High, Drag.Low)) * 0.75 + 2
        Drag.Offset = Close and { X, Y } or { 0, 0 }
    end

    return {
        Place[1] + Drag.Offset[1] - Lead.Start.x, Place[2] + Drag.Offset[2] - Lead.Start.y,
        Place[3] - Lead.Start.z,
    }
end

---@param Drag table
---@param Amount number
---@param Metres number
function _MTAX:PullToBoxes(Drag, Amount, Metres)
    local Pull = Metres * BOX_PULL
    Drag.Meetings = {}
    for Axis = 1, 3 do
        local Best, Shift, At = Pull, nil, nil
        if math.abs(Amount[Axis]) > 1e-6 or Drag.Held == WHOLE then
            for _, Box in ipairs(Drag.Boxes) do
                for _, Edge in ipairs({ Box[1][Axis], Box[2][Axis] }) do
                    for _, Own in ipairs({ Drag.Low[Axis] + Amount[Axis], Drag.High[Axis] + Amount[Axis] }) do
                        if math.abs(Edge - Own) < Best then
                            Best, Shift, At = math.abs(Edge - Own), Edge - Own, Edge
                        end
                    end
                end
            end
        end

        if Shift then
            Amount[Axis] = Amount[Axis] + Shift
            Drag.Meetings[#Drag.Meetings + 1] = { Axis, At }
        end
    end
end

---@param Drag table
---@param Metres number
---@return any
function _MTAX:SnapMove(Drag, Metres)
    local World = not self.Tool.own
    if self.Tool.snapTo == "boxes" and World then
        Drag.Boxes = Drag.Boxes or self:GatherBoxes(Drag.Movers)
        return self:PullToBoxes(Drag, Drag.Amount, Metres)
    end

    for Axis = 1, 3 do
        if math.abs(Drag.Amount[Axis]) > 1e-9 and not (Drag.Held == WHOLE and Axis == 3) then
            if self.Tool.snapTo == "grid" and World then
                local Lead = Drag.Movers[#Drag.Movers].Start
                local Start = Axis == 1 and Lead.x or Axis == 2 and Lead.y or Lead.z
                Drag.Amount[Axis] = self:Rounded(Start + Drag.Amount[Axis], self.Tool.step) - Start
            else
                Drag.Amount[Axis] = self:Rounded(Drag.Amount[Axis], self.Tool.step)
            end
        end
    end
end

---@param Drag table
---@param Pointer table
---@param Snap boolean
function _MTAX:ReckonMove(Drag, Pointer, Snap)
    local Typed = tonumber(Drag.Typed)
    local Metres = self:Metres(Drag.Origin, Pointer.Unit) or 1
    Drag.LeanTo, Drag.Meetings = nil, nil
    if Drag.Held < WHOLE then
        local Axis = Drag.Axes[Drag.Held + 1]
        local Amount = Typed or self:RayAlong(Pointer.From, Pointer.Way, Drag.Origin, Axis) - Drag.Begun
        if not Typed and getKeyState("lshift") then
            Amount = Amount * SLOW
        end

        Drag.Amount = { 0, 0, 0 }
        Drag.Amount[Drag.Held + 1] = math.max(-1e4, math.min(1e4, Amount))
    elseif Drag.Held >= PLANES then
        local Across = Drag.Held - PLANES + 1
        local Place = self:RayOnPlane(Pointer.From, Pointer.Way, Drag.Origin, Drag.Axes[Across])
        if Place and Drag.BegunOn then
            local Gone = Geometry:Minus(Place, Drag.BegunOn)
            for Axis = 1, 3 do
                Drag.Amount[Axis] = Axis == Across and 0 or Geometry:Dot(Gone, Drag.Axes[Axis])
            end
        end
    else
        local Gone
        if self.Tool.slide then
            Gone = self:SlideOver(Drag, Pointer)
        else
            local Right, Up = Camera:Axes()
            local Scale = Metres / (PIXELS * Pointer.Unit)
            Gone = Geometry:Along(
                Geometry:Along({ 0, 0, 0 }, Right, (Pointer.X - Drag.X) * Scale), Up,
                -(Pointer.Y - Drag.Y) * Scale
            )
        end

        Gone[3] = Gone[3] + Drag.Lift
        for Axis = 1, 3 do
            Drag.Amount[Axis] = Geometry:Dot(Gone, Drag.Axes[Axis])
        end
    end

    if Snap and not Typed then
        self:SnapMove(Drag, Metres)
    end
end

---@param Drag table
---@param Pointer table
---@param Snap boolean
function _MTAX:ReckonTurn(Drag, Pointer, Snap)
    local Typed = tonumber(Drag.Typed)
    Drag.Axis = Drag.Held < WHOLE and Drag.Axes[Drag.Held + 1]
        or Geometry:Normalize(Geometry:Minus(Camera:Place(), Drag.Origin))

    if Typed then
        Drag.Degrees = Typed
        return
    end

    local Angle = self:ScreenAngle(Pointer.X, Pointer.Y, Drag.Origin, Drag.Axis)
    local Change = (Angle - (Drag.LastAngle or Angle) + 180) % 360 - 180
    Drag.LastAngle = Angle
    Drag.Turned = Drag.Turned + Change * (getKeyState("lshift") and SLOW or 1)
    Drag.Degrees = Snap and self:Rounded(Drag.Turned, self.Tool.turnStep) or Drag.Turned
end

---@param Drag table
---@param Pointer table
---@param Snap boolean
function _MTAX:ReckonSize(Drag, Pointer, Snap)
    local Factor = tonumber(Drag.Typed)
    if not Factor or Factor <= 0 then
        local Metres = self:Metres(Drag.Origin, Pointer.Unit) or 1
        if Drag.Held < WHOLE then
            Factor = 1
                + (self:RayAlong(Pointer.From, Pointer.Way, Drag.Origin, Drag.Axes[Drag.Held + 1]) - Drag.Begun)
                / Metres
        elseif Drag.Follows then
            local Middle = self:Project(Drag.Origin) or { Drag.X, Drag.Y }
            local Before = math.sqrt((Drag.X - Middle[1]) ^ 2 + (Drag.Y - Middle[2]) ^ 2)
            Factor = math.sqrt((Pointer.X - Middle[1]) ^ 2 + (Pointer.Y - Middle[2]) ^ 2) / math.max(Before, 8)
        else
            Factor = 1 + (Pointer.X - Drag.X) / (SCALE_PIXELS * Pointer.Unit)
        end

        if Snap then
            Factor = self:Rounded(Factor, SCALE_STEP)
        end
    end

    Drag.Factor = math.max(SCALE_MIN, math.min(SCALE_MAX, Factor))
end

---@param Item table
---@param Axis string
---@param Degrees number
function _MTAX:TurnItem(Item, Axis, Degrees)
    if not Types.Turns[Item.type] then
        return
    end

    if Item.type == "ped" then
        Item.rz = (Item.rz + Degrees * (Axis[3] >= 0 and 1 or -1) * (math.abs(Axis[3]) > 0.5 and 1 or 0)) % 360
        return
    end

    local Right, Front, Up = Geometry:ItemAxes(Item)
    Item.rx, Item.ry, Item.rz = Geometry:AnglesOf(
        Item.type, Geometry:Spin(Right, Axis, Degrees), Geometry:Spin(Front, Axis, Degrees),
        Geometry:Spin(Up, Axis, Degrees)
    )
end

---@param Item table
---@param Origin table
---@param Axis string
---@param Degrees number
function _MTAX:About(Item, Origin, Axis, Degrees)
    local Offset = Geometry:Spin({ Item.x - Origin[1], Item.y - Origin[2], Item.z - Origin[3] }, Axis, Degrees)
    Item.x, Item.y, Item.z = Origin[1] + Offset[1], Origin[2] + Offset[2], Origin[3] + Offset[3]
end

---@param Drag table
function _MTAX:Put(Drag)
    local Each = self.Tool.pivot == "each"
    local Lead = Drag.Movers[#Drag.Movers].Start
    for _, Mover in ipairs(Drag.Movers) do
        local Item = Types:Copy(Mover.Start)
        if Drag.Doing == "move" then
            if Drag.Twist ~= 0 then
                self:About(Item, { Lead.x, Lead.y, Lead.z }, { 0, 0, 1 }, Drag.Twist)
                self:TurnItem(Item, { 0, 0, 1 }, Drag.Twist)
            end

            if Drag.LeanTo and Types.Turns[Item.type] and Item.type ~= "ped" then
                local _, _, Up = Geometry:ItemAxes(Item)
                local Axis = Geometry:Cross(Up, Drag.LeanTo)
                if Geometry:Length(Axis) > 1e-6 then
                    self:TurnItem(
                        Item, Geometry:Normalize(Axis),
                        math.deg(math.acos(math.max(-1, math.min(1, Geometry:Dot(Up, Drag.LeanTo)))))
                    )
                end
            end

            for Axis = 1, 3 do
                local Amount = Drag.Amount[Axis]
                Item.x = Item.x + Drag.Axes[Axis][1] * Amount
                Item.y = Item.y + Drag.Axes[Axis][2] * Amount
                Item.z = Item.z + Drag.Axes[Axis][3] * Amount
            end
        elseif Drag.Doing == "turn" then
            local Axis = Drag.Axis
            if Each and self.Tool.own and Drag.Held < WHOLE then
                Axis = ({ Geometry:ItemAxes(Mover.Start) })[Drag.Held + 1]
            end

            if not Each then
                self:About(Item, Drag.Origin, Axis, Drag.Degrees)
            end

            self:TurnItem(Item, Axis, Drag.Degrees)
        elseif Types.Scales[Item.type] or not Each then
            local Single = Drag.Held < WHOLE
            if Types.Scales[Item.type] then
                for Axis, Key in ipairs({ "sx", "sy", "sz" }) do
                    if not Single or Axis == Drag.Held + 1 or Item.type == "marker" then
                        Item[Key] = math.max(SCALE_MIN, math.min(SCALE_MAX, Item[Key] * Drag.Factor))
                    end
                end
            end

            if not Each and #Drag.Movers > 1 then
                for Axis = 1, 3 do
                    if not Single or Axis == Drag.Held + 1 then
                        local Direction = Drag.Axes[Axis]
                        local Gone = Geometry:Dot({
                            Mover.Start.x - Drag.Origin[1], Mover.Start.y - Drag.Origin[2],
                            Mover.Start.z - Drag.Origin[3],
                        }, Direction) * (Drag.Factor - 1)

                        Item.x, Item.y, Item.z =
                            Item.x + Direction[1] * Gone, Item.y + Direction[2] * Gone, Item.z + Direction[3] * Gone
                    end
                end
            end
        end

        Scene:SetLive(Mover.Subject, Item)
    end
end

---@param Drag table
---@return string
function _MTAX:Tell(Drag)
    local Out = Language.Doing[Drag.Doing]
    if Drag.Held < WHOLE then
        Out = Out .. Language.Text.OnAxis:format(AXIS_NAMES[Drag.Held + 1])
    elseif Drag.Held >= PLANES then
        Out = Out .. Language.Text.WithoutAxis:format(AXIS_NAMES[Drag.Held - PLANES + 1])
    end

    if Drag.Held ~= WHOLE then
        Out = Out .. (self.Tool.own and Language.Text.OfObject or Language.Text.OfWorld)
    end

    local Typed = Drag.Typed ~= "" and " [" .. Drag.Typed .. "]" or ""
    if Drag.Doing == "turn" then
        return ("%s:%s %.1f°"):format(Out, Typed, Drag.Degrees)
    end

    if Drag.Doing == "size" then
        return ("%s:%s %.3fx"):format(Out, Typed, Drag.Factor)
    end

    if Drag.Held < WHOLE then
        return ("%s:%s %.3f m"):format(Out, Typed, Drag.Amount[Drag.Held + 1])
    end

    return ("%s: X %.2f  Y %.2f  Z %.2f"):format(Out, Drag.Amount[1], Drag.Amount[2], Drag.Amount[3])
end

---@param Pointer table
---@param Lift number
---@param Milliseconds number
function _MTAX:Update(Pointer, Lift, Milliseconds)
    local Drag = self.Drag
    for Index = #Drag.Movers, 1, -1 do
        if not Scene:IsChosen(Drag.Movers[Index].Subject.key) then
            self:PutBack(table.remove(Drag.Movers, Index))
        end
    end

    if #Drag.Movers == 0 then
        self.Drag = nil
        return
    end

    if Lift ~= 0 then
        Drag.Lift = Drag.Lift + Lift * LIFT_SPEED * (getKeyState("lshift") and 5 or 1) * Milliseconds / 1000
    end

    local Still = math.abs(Pointer.X - Drag.X) < 2 and math.abs(Pointer.Y - Drag.Y) < 2
    if Still and not Drag.Follows and not Drag.Moved and Drag.Typed == "" then
        return
    end

    Drag.Moved = true
    Drag.AtX, Drag.AtY = Pointer.X, Pointer.Y

    local Snap = self.Tool.snap ~= (getKeyState("lctrl") or getKeyState("rctrl"))
    if Drag.Doing == "move" then
        self:ReckonMove(Drag, Pointer, Snap)
    elseif Drag.Doing == "turn" then
        self:ReckonTurn(Drag, Pointer, Snap)
    else
        self:ReckonSize(Drag, Pointer, Snap)
    end

    self:Put(Drag)
    Drag.Told = self:Tell(Drag)
end

---@param Mover table
function _MTAX:Solidify(Mover)
    local Subject = Mover.Subject
    local Element = Subject.kind == "item" and Scene:Element(Subject.id)
    if Element and Types.Turns[Mover.Start.type] then
        setElementCollisionsEnabled(Element, Mover.Start.attributes.collisions ~= "false")
    end
end

--- Undoes what the drag did to one of its items
---@param Mover table
function _MTAX:PutBack(Mover)
    local Subject = Mover.Subject
    self:Solidify(Mover)
    Subject.item = Mover.Start
    if Subject.kind == "item" then
        return Scene:Settle(Subject.id)
    end

    if isElement(Subject.ghost) then
        destroyElement(Subject.ghost)
    end

    Subject.ghost = nil
    restoreWorldModel(Mover.Start.model, Scene.RemoveRadius, Mover.Start.x, Mover.Start.y, Mover.Start.z)
end

---@param Drag table
function _MTAX:LetGo(Drag)
    for _, Mover in ipairs(Drag.Movers) do
        self:Solidify(Mover)
    end

    self.Drag = nil
end

function _MTAX:Cancel()
    local Drag = self.Drag
    if not Drag then
        return
    end

    self.Drag = nil
    for _, Mover in ipairs(Drag.Movers) do
        self:PutBack(Mover)
    end
end

---@return boolean
function _MTAX:Finish()
    local Drag = self.Drag
    if not Drag then
        return false
    end

    if not Drag.Moved then
        self:Cancel()
        return false
    end

    self:LetGo(Drag)
    local Operations, Ghosts, Returns, Kept = {}, {}, {}, {}
    for _, Mover in ipairs(Drag.Movers) do
        local Subject, Item = Mover.Subject, Mover.Subject.item
        if Subject.kind == "item" then
            local Fields = {}
            for _, Key in ipairs(Types.TransformKeys) do
                Fields[Key] = Item[Key]
            end

            Operations[#Operations + 1] = { op = "update", id = Subject.id, fields = Fields }
            Scene.List[Subject.id], Scene.Live[Subject.id] = Item, nil
            Kept[#Kept + 1] = Subject
        else
            Operations[#Operations + 1] = { op = "create", item = Scene:RemovalOf(Mover.Start) }
            Operations[#Operations + 1] = { op = "create", item = Item }
            Ghosts[#Ghosts + 1] = Subject.ghost
            Returns[#Returns + 1] = Mover.Start
        end
    end

    if #Ghosts > 0 then
        Scene.Chosen = Kept
    end

    Scene:Send(Operations, { Ghosts = Ghosts, Returns = Returns, Choose = #Ghosts > 0 })
    return true
end

---@param Middle table
---@param Tip table
---@param Color table
---@param Unit number
---@param Square boolean
function _MTAX:DrawArrow(Middle, Tip, Color, Unit, Square)
    local DX, DY = Tip[1] - Middle[1], Tip[2] - Middle[2]
    local Size = math.sqrt(DX * DX + DY * DY)
    if Size < 6 * Unit then
        return
    end

    DX, DY = DX / Size, DY / Size
    dxDrawLine(Middle[1], Middle[2], Tip[1], Tip[2], Color, 3 * Unit)
    if Square then
        dxDrawRectangle(Tip[1] - 6 * Unit, Tip[2] - 6 * Unit, 12 * Unit, 12 * Unit, Color)
    else
        dxDrawPrimitive(
            "trianglelist", false, { Tip[1] + DX * 13 * Unit, Tip[2] + DY * 13 * Unit, Color },
            { Tip[1] - DY * 6 * Unit, Tip[2] + DX * 6 * Unit, Color },
            { Tip[1] + DY * 6 * Unit, Tip[2] - DX * 6 * Unit, Color }
        )
    end
end

---@param Origin table
---@param Axes table
---@param Axis string
---@param Metres number
---@param Color table
---@param Width number
function _MTAX:DrawRing(Origin, Axes, Axis, Metres, Color, Width)
    local Before = self:Project(self:RingPoint(Origin, Axes, Axis, Metres, 0))
    for Step = 1, RING_STEPS do
        local Point = self:Project(self:RingPoint(Origin, Axes, Axis, Metres, Step))
        if Before and Point then
            dxDrawLine(Before[1], Before[2], Point[1], Point[2], Color, Width)
        end

        Before = Point
    end
end

---@param X number
---@param Y number
---@param Radius number
---@param Color table
---@param Width number
function _MTAX:DrawCircle(X, Y, Radius, Color, Width)
    local Steps, Before = 40, nil
    for Step = 0, Steps do
        local Angle = 2 * math.pi * Step / Steps
        local Point = { X + math.cos(Angle) * Radius, Y + math.sin(Angle) * Radius }
        if Before then
            dxDrawLine(Before[1], Before[2], Point[1], Point[2], Color, Width)
        end

        Before = Point
    end
end

---@param Drag table
---@param Unit number
function _MTAX:DrawHeld(Drag, Unit)
    if Drag.Held ~= WHOLE then
        for Axis = 1, 3 do
            local Moves = Drag.Held < WHOLE and Drag.Held == Axis - 1
                or Drag.Held >= PLANES and Drag.Held - PLANES ~= Axis - 1

            if Moves then
                local Reach = (self:Metres(Drag.Origin, Unit) or 1) * LONG
                for Part = -4, 3 do
                    self:LineBetween(
                        Geometry:Along(Drag.Origin, Drag.Axes[Axis], Reach * Part / 16),
                        Geometry:Along(Drag.Origin, Drag.Axes[Axis], Reach * (Part + 1) / 16),
                        self:Paint(COLORS[Axis], 170), 1.5 * Unit
                    )
                end
            end
        end
    end

    local Middle = Drag.Doing ~= "move" and self:Project(Drag.Origin)
    if Middle and Drag.Follows then
        dxDrawLine(Middle[1], Middle[2], Drag.AtX, Drag.AtY, tocolor(255, 255, 255, 110), 1.2 * Unit)
    end

    for _, Meeting in ipairs(Drag.Meetings or {}) do
        local Item = Drag.Movers[#Drag.Movers].Subject.item
        local Place = { Item.x, Item.y, Item.z }
        Place[Meeting[1]] = Meeting[2]
        local Mark = self:Project(Place)
        if Mark then
            self:DrawCircle(Mark[1], Mark[2], 6 * Unit, self:Paint(LIT), 2 * Unit)
        end
    end
end

---@param Unit number
function _MTAX:Draw(Unit)
    if self.Drag and (self.Drag.Follows or self.Drag.Held == WHOLE and self.Drag.Moved) then
        return self:DrawHeld(self.Drag, Unit)
    end

    local Origin, Axes = self:Anchor()
    local Middle = Origin and self:Project(Origin)
    local Metres = Middle and self:Metres(Origin, Unit)
    if not Metres then
        return
    end

    if self.Drag then
        self:DrawHeld(self.Drag, Unit)
    end

    local Hot = self.Drag and self.Drag.Held or self.Hot
    if self.Tool.mode == "turn" then
        for Axis = 1, 3 do
            local Lit = Hot == Axis - 1
            self:DrawRing(
                Origin, Axes, Axis, Metres, self:Paint(Lit and LIT or COLORS[Axis]), (Lit and 3.5 or 2.2) * Unit
            )
        end

        self:DrawCircle(
            Middle[1], Middle[2], PIXELS * Unit * OUTER_RING,
            Hot == WHOLE and self:Paint(LIT) or tocolor(255, 255, 255, 120), (Hot == WHOLE and 3 or 1.6) * Unit
        )
        return
    end

    if self.Tool.mode == "move" then
        for Across = 1, 3 do
            local Corners = self:PlaneCorners(Origin, Axes, Across, Metres)
            if Corners then
                local Lit = Hot == PLANES + Across - 1
                local Color = self:Paint(Lit and LIT or COLORS[Across], Lit and 170 or 70)
                dxDrawPrimitive(
                    "trianglefan", false, { Corners[1][1], Corners[1][2], Color },
                    { Corners[2][1], Corners[2][2], Color }, { Corners[3][1], Corners[3][2], Color },
                    { Corners[4][1], Corners[4][2], Color }
                )

                for Index = 1, 4 do
                    local A, B = Corners[Index], Corners[Index % 4 + 1]
                    dxDrawLine(A[1], A[2], B[1], B[2], self:Paint(Lit and LIT or COLORS[Across]), 1.4 * Unit)
                end
            end
        end
    end

    for Axis = 1, 3 do
        local Tip = self:Project(Geometry:Along(Origin, Axes[Axis], Metres))
        local Lit = Hot == Axis - 1 or Hot == WHOLE and self.Tool.mode == "size"
            or Hot and Hot >= PLANES and Hot - PLANES ~= Axis - 1

        if Tip then
            self:DrawArrow(Middle, Tip, self:Paint(Lit and LIT or COLORS[Axis]), Unit, self.Tool.mode == "size")
        end
    end

    local Plain = Hot == WHOLE and self:Paint(LIT) or tocolor(255, 255, 255, 235)
    dxDrawCircle(Middle[1], Middle[2], 6 * Unit, 0, 360, Plain, Plain, 24)
end

---@param X number
---@param Y number
---@param Radius number
---@param Unit number
---@param MouseX number
---@param MouseY number
---@param Font Element
---@return string|nil
function _MTAX:Ball(X, Y, Radius, Unit, MouseX, MouseY, Font)
    local Right, Up, Ahead = Camera:Axes()
    local Ends = {}
    for _, Entry in ipairs(BALL) do
        local Axis = Entry[1]
        local Vector = { 0, 0, 0 }
        for Sign = 1, -1, -2 do
            Vector = { 0, 0, 0 }
            Vector[Axis] = Sign
            Ends[#Ends + 1] = {
                X = X + Geometry:Dot(Vector, Right) * Radius,
                Y = Y - Geometry:Dot(Vector, Up) * Radius,
                Depth = Geometry:Dot(Vector, Ahead),
                Axis = Axis,
                Positive = Sign == 1,
                Side = BALL_SIDES[Axis][Sign == 1 and 1 or 2],
                Letter = Entry[2],
            }
        end
    end

    table.sort(Ends, function(A, B)
        return A.Depth > B.Depth
    end)

    local Over
    for _, Tip in ipairs(Ends) do
        if MouseX and (MouseX - Tip.X) ^ 2 + (MouseY - Tip.Y) ^ 2 < (11 * Unit) ^ 2 then
            Over = Tip
        end
    end

    for _, Tip in ipairs(Ends) do
        local Alpha = Tip.Depth > 0.3 and 130 or 255
        local Color = self:Paint(Tip == Over and LIT or COLORS[Tip.Axis], Alpha)
        if Tip.Positive then
            dxDrawLine(X, Y, Tip.X, Tip.Y, Color, 2.5 * Unit)
        end

        local Fill = Tip.Positive and Color or self:Paint(COLORS[Tip.Axis], 110)
        dxDrawCircle(Tip.X, Tip.Y, (Tip.Positive and 11 or 7) * Unit, 0, 360, Fill, Fill, 24)
        if Tip.Positive then
            dxDrawText(
                Tip.Letter, Tip.X - 11 * Unit, Tip.Y - 11 * Unit, Tip.X + 11 * Unit, Tip.Y + 11 * Unit,
                tocolor(23, 23, 29, 255), 1, Font, "center", "center"
            )
        end
    end

    return Over and Over.Side
end

Gizmo = _MTAX:New()

Gizmo:Init()
