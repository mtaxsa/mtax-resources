---@alias Element userdata

local WHOLE = 3
local PULSE = 50
local CLICK_REACH, CLICK_TIME, DOUBLE_TIME = 4, 260, 320
local BAND_REACH = 5
local FLOOR_BACK = 0.6
local FREE_KEYS = { F8 = true, F12 = true }
local MODIFIERS = { lctrl = true, rctrl = true, lshift = true, rshift = true, lalt = true, ralt = true }
local FLYING = { w = true, a = true, s = true, d = true, q = true, e = true }
local TRACKED = { w = true, a = true, s = true, d = true, q = true, e = true, pgup = true, pgdn = true }
local ON_TARGET = {
    delete = true,
    duplicate = true,
    copy = true,
    cut = true,
    lock = true,
    hide = true,
    sameModel = true,
    frame = true,
    copyPlace = true,
    copyTurn = true,
    copyBoth = true,
    copyLine = true,
    drop = true,
    zeroTurn = true,
    level = true,
    zeroSize = true,
    grabMove = true,
    grabTurn = true,
    grabSize = true,
}
local WHILE_HOLDING = {
    surface = true,
    lean = true,
    snap = true,
    axes = true,
    grid = true,
    boxes = true,
    sight = true,
    save = true,
}
local AXIS_KEYS = { x = 1, y = 2, z = 3 }

local MOUSE = {
    mouse1 = "LeftButton",
    mouse2 = "RightButton",
    mouse3 = "MiddleButton",
    mouse_wheel_up = "WheelUp",
    mouse_wheel_down = "WheelDown",
}

local _MTAX = {}

_MTAX.__index = _MTAX

function _MTAX:New()
    local Instance = setmetatable({}, self)
    return Instance
end

function _MTAX:Init()
    self.View = { left = 0, top = 0, right = 1, bottom = 1, busy = false, typing = false, listing = false }
    self.Sight = false
    self.Look = nil
    self.Press = nil
    self.Ruler = { On = false, Points = {} }
    self.Held = {}
    self.Hover = nil
    self.BackWithKey = false
    self.LastClick = { At = 0, Key = "" }
    self.PulseAt = 0
    self.HoverAt = 0
end

---@param ... any
---@return boolean
function _MTAX:IsDown(...)
    for _, Key in ipairs({ ... }) do
        if getKeyState(Key) then
            return true
        end
    end

    return false
end

---@return table
function _MTAX:Pointer()
    local Width, Height = Camera:Screen()
    local From = Camera:Place()
    if self.Sight then
        return {
            X = Width / 2,
            Y = Height / 2,
            From = From,
            Way = { Camera:Direction() },
            Inside = true,
            Unit = Overlay.Unit,
        }
    end

    local X, Y
    if self.Look then
        X, Y = self.Look.X, self.Look.Y
    else
        local RX, RY = getCursorPosition()
        X, Y = (RX or 0.5) * Width, (RY or 0.5) * Height
    end

    local PX, PY, PZ = getWorldFromScreenPosition(X, Y, 100)
    local Way = PX and Geometry:Normalize(Geometry:Minus({ PX, PY, PZ }, From)) or { Camera:Direction() }
    local Inside = not self.View.busy and X >= self.View.left * Width and X <= self.View.right * Width
        and Y >= self.View.top * Height and Y <= self.View.bottom * Height
    return { X = X, Y = Y, From = From, Way = Way, Inside = Inside, Unit = Overlay.Unit }
end

--- Camera and sight

---@param Kind? string
function _MTAX:SetLook(Kind)
    if Kind then
        local RX, RY = getCursorPosition()
        local Width, Height = Camera:Screen()
        self.Look = {
            Kind = Kind,
            X = (RX or 0.5) * Width,
            Y = (RY or 0.5) * Height,
            At = getTickCount(),
            Moved = 0,
        }

        setNuiFocus(true, false)
        setCursorAlpha(0)
        Camera:Recenter()
        return
    end

    if not self.Look then
        return
    end

    local X, Y = self.Look.X, self.Look.Y
    self.Look = nil
    if self.Sight then
        return
    end

    setNuiFocus(true, true)
    setCursorAlpha(255)
    setCursorPosition(math.floor(X), math.floor(Y))
end

---@param On boolean
function _MTAX:SetSight(On)
    self:SetLook(nil)
    self.Sight = On
    Area.Now, self.Press, self.Hover, Gizmo.Hot = nil, nil, nil, nil
    setNuiFocus(true, not On)
    setNuiFocusKeepInput(true)
    setCursorAlpha(On and 0 or 255)
    Camera:Recenter()
end

---@param At table
---@return table
function _MTAX:Pointed(At)
    local Hit = Scene:Cast(At.From, At.Way)
    return Hit and Hit.place or Geometry:Along(At.From, At.Way, 25)
end

---@param At table
---@return table|nil
function _MTAX:FloorOf(At)
    local Way = { Camera:Direction() }
    local Hit = Scene:Cast(At.From, Way)
    local Above = Hit and Geometry:Along(Hit.place, Way, -FLOOR_BACK) or At.From
    local Under = Scene:Cast(Above, { 0, 0, -1 })
    local Ground, Water = Under and Under.place[3], getWaterLevel(Above[1], Above[2], Above[3], true)
    if not Ground and not Water then
        return nil
    end

    return { Above[1], Above[2], math.max(Ground or Water, Water or Ground) }
end

---@param Subject table
function _MTAX:Refuse(Subject)
    Page:Notify(Subject.owner and Language.Text.OwnedBy:format(Subject.owner) or Language.Text.Foreign, "error")
end

--- Mouse

---@param Doing string
---@param Held number
function _MTAX:StartGrab(Doing, Held)
    if Placing.Now or Gizmo.Drag then
        return
    end

    if #Scene.Chosen == 0 then
        return Page:Notify(Language.Text.ChooseFirst)
    end

    local Ok, Reason = Gizmo:Begin(Doing, Held, true, self:Pointer())
    if not Ok then
        Page:Notify(Reason or Language.Text.ChosenLocked, "error")
    end
end

function _MTAX:FinishDrag()
    if Gizmo:Finish() then
        Page:Changed()
    end
end

---@param At table
function _MTAX:Measure(At)
    if #self.Ruler.Points >= 2 then
        self.Ruler.Points = {}
    end

    self.Ruler.Points[#self.Ruler.Points + 1] = self:Pointed(At)
end

---@param At table
---@param Mode? number
function _MTAX:ClickAt(At, Mode)
    local Subject = Scene:MarkAt(At.X, At.Y, Overlay.Unit) or Scene:Pick(At.From, At.Way, Overlay.Unit)
    if Subject and Subject.kind == "foreign" then
        return self:Refuse(Subject)
    end

    local Now = getTickCount()
    local Double = Subject and Subject.key == self.LastClick.Key and Now - self.LastClick.At < DOUBLE_TIME
    self.LastClick = { At = Now, Key = Subject and Subject.key or "" }
    Scene:Click(Subject, Mode, Double)
    Page:Changed()
end

function _MTAX:SightClick()
    local At = self:Pointer()
    if Gizmo.Drag then
        return self:FinishDrag()
    end

    if Placing.Now then
        return Placing:Drop(self:IsDown("lshift"))
    end

    if self.Ruler.On then
        return self:Measure(At)
    end

    local Subject = Scene:MarkAt(At.X, At.Y, Overlay.Unit) or Scene:Pick(At.From, At.Way, Overlay.Unit)
    if not Subject then
        Scene:Choose({}, "set")
        return Page:Changed()
    end

    if Subject.kind == "foreign" then
        return self:Refuse(Subject)
    end

    if not Scene:IsChosen(Subject.key) then
        Scene:Click(Subject, "set")
    end

    Page:Changed()
    self:StartGrab("move", WHOLE)
end

function _MTAX:FinishArea()
    local Mode = Area.Now.Mode
    local Subjects, Limit = Area:Finish()
    Scene:Choose(Subjects, Mode)
    Page:Changed()
    if Limit then
        return Page:Notify(Language.Text.AreaLimit:format(Limit))
    end

    if #Subjects == 0 then
        Page:Notify(Gizmo.Tool.onlyMap and Language.Text.AreaNoItems or Language.Text.AreaEmpty)
    end
end

---@param Down boolean
function _MTAX:LeftButton(Down)
    if self.Sight then
        if Down then
            self:SightClick()
        end

        return
    end

    local At = self:Pointer()
    if not Down then
        if self.Look and self.Look.Kind == "orbit" then
            return self:SetLook(nil)
        end

        if Gizmo.Drag and not Gizmo.Drag.Follows then
            self:FinishDrag()
        end

        if Area.Now then
            self:FinishArea()
        elseif self.Press then
            self:ClickAt(At, self.Press.Mode)
        end

        self.Press = nil
        return
    end

    if not At.Inside or self.Look then
        return
    end

    if Gizmo.Drag then
        return self:FinishDrag()
    end

    if Placing.Now then
        return Placing:Drop(self:IsDown("lshift"))
    end

    if self.Ruler.On then
        return self:Measure(At)
    end

    if Overlay.BallSide then
        local Middle, Radius = Actions:ChosenMiddle()
        return Camera:Side(Overlay.BallSide, Middle, Radius)
    end

    if self:IsDown("lalt") then
        self:SetLook("orbit")
        self.Look.Pivot = Actions:ChosenMiddle() or self:Pointed(At)
        return
    end

    local Hot = not self:IsDown("lshift") and Gizmo:Under(At.X, At.Y, Overlay.Unit)
    if Hot then
        local Ok, Reason = Gizmo:Begin(Gizmo.Tool.mode, Hot, false, At)
        if not Ok and Reason then
            Page:Notify(Reason, "error")
        end

        return
    end

    self.Press = { X = At.X, Y = At.Y, Mode = self:IsDown("lshift", "lctrl") and "toggle" or "set" }
end

---@param Down boolean
function _MTAX:RightButton(Down)
    if self.Sight then
        if Down then
            if Gizmo.Drag then
                Gizmo:Cancel()
            else
                Placing:Cancel()
            end

            Page:Changed()
        end

        return
    end

    if Down then
        if self:Pointer().Inside and not self.Look then
            self:SetLook("look")
        end

        return
    end

    if not self.Look or self.Look.Kind ~= "look" then
        return
    end

    local Short = self.Look.Moved < CLICK_REACH and getTickCount() - self.Look.At < CLICK_TIME
    self:SetLook(nil)
    if not Short then
        return
    end

    if Gizmo.Drag then
        Gizmo:Cancel()
        return Page:Changed()
    end

    if Placing:Cancel() then
        return
    end

    local At = self:Pointer()
    local Subject = Scene:MarkAt(At.X, At.Y, Overlay.Unit) or Scene:Pick(At.From, At.Way, Overlay.Unit)
    if Subject and Subject.kind ~= "foreign" and not Scene:IsChosen(Subject.key) then
        Scene:Click(Subject, "set")
        Page:Changed()
    end

    Page:SendSelection()
    local Width, Height = Camera:Screen()
    Page:Send(
        "menu",
        {
            x = At.X / Width,
            y = At.Y / Height,
            kind = #Scene.Chosen > 0 and Scene:Leading().kind or "none",
        }
    )
end

---@param Down boolean
function _MTAX:MiddleButton(Down)
    if self.Sight then
        return
    end

    if not Down then
        if self.Look and self.Look.Kind == "pan" then
            self:SetLook(nil)
        end

        return
    end

    local At = self:Pointer()
    if not At.Inside or self.Look then
        return
    end

    local Distance = Geometry:Length(Geometry:Minus(self:Pointed(At), At.From))
    self:SetLook("pan")
    self.Look.Scale = math.max(
        0.002,
        (Gizmo:Metres(Geometry:Along(At.From, { Camera:Direction() }, Distance), 1) or Distance * 0.1) / 95
    )
end

---@param Direction number
function _MTAX:Wheel(Direction)
    local At = self:Pointer()
    if not At.Inside or Area.Now then
        return
    end

    if Placing.Now then
        return Placing:Wheel(Direction)
    end

    if Gizmo.Drag then
        if Gizmo.Drag.Doing == "move" then
            Gizmo:Twist(Direction)
        end

        return
    end

    if self.Sight or self.Look then
        return Camera:ChangeSpeed(Direction > 0 and 1.25 or 0.8)
    end

    Camera:Toward(self:Pointed(At), Direction)
end

---@param Down boolean
function _MTAX:WheelUp(Down)
    if Down then
        self:Wheel(1)
    end
end

---@param Down boolean
function _MTAX:WheelDown(Down)
    if Down then
        self:Wheel(-1)
    end
end

--- Keyboard

---@param Key string
function _MTAX:TypeInto(Key)
    local Digit = Key:match("^num_(%d)$") or Key:match("^(%d)$")
    if Digit then
        return Gizmo:Type(Digit)
    end

    if Key == "." or Key == "," or Key == "num_dec" then
        return Gizmo:Type(".")
    end

    if Key == "-" or Key == "num_sub" then
        return Gizmo:Type("-")
    end

    if Key == "backspace" then
        return Gizmo:Type("backspace")
    end
end

---@param Key string
---@param Chord string
function _MTAX:KeyWhileHolding(Key, Chord)
    if self:IsDown("lctrl", "rctrl") and AXIS_KEYS[Key] then
        return
    end

    if Key == "g" then
        return Actions:Surface()
    end

    if Gizmo.Drag then
        if AXIS_KEYS[Key] then
            return Gizmo:HoldAxis(AXIS_KEYS[Key], self:IsDown("lshift"))
        end

        if Key == "enter" or Key == "num_enter" or Key == "space" then
            return self:FinishDrag()
        end

        if Key == "delete" then
            Gizmo:Cancel()
            return Actions:Delete()
        end

        if self:TypeInto(Key) then
            return
        end
    else
        if Key == "r" then
            return Placing:NextAxis()
        end

        if Key == "enter" or Key == "num_enter" then
            return Placing:Drop(self:IsDown("lshift"))
        end

        if Key == "backspace" or Key == "delete" then
            return Placing:Cancel()
        end
    end

    local Action = Shortcuts.ByChord[Chord]
    if Action and WHILE_HOLDING[Action] then
        return Actions:Run(Action)
    end
end

---@return boolean
function _MTAX:ChooseTarget()
    if not self.Hover then
        return false
    end

    if self.Hover.kind == "foreign" then
        self:Refuse(self.Hover)
        return false
    end

    if not Scene:IsChosen(self.Hover.key) then
        Scene:Choose({ self.Hover }, "set")
        Page:Changed()
    end

    return true
end

---@param Chord string
---@return boolean
function _MTAX:Capture(Chord)
    if not Shortcuts.Capturing then
        return false
    end

    Shortcuts:Change(Shortcuts.Capturing, Chord)
    Shortcuts.Capturing = nil
    Page:Send("shortcuts", { list = Shortcuts:List() })
    return true
end

---@param Chord string
function _MTAX:FunctionKey(Chord)
    Nudge:Finish()
    if self.BackWithKey or self:Capture(Chord) then
        return
    end

    local Action = Shortcuts.ByChord[Chord]
    if not Action then
        return
    end

    if self.View.typing or self.View.busy then
        return Page:Send("hurry", { id = Action })
    end

    if Gizmo.Drag and not WHILE_HOLDING[Action] then
        return
    end

    if Placing.Now and not WHILE_HOLDING[Action] then
        Placing:Cancel()
    end

    if self.Sight and ON_TARGET[Action] and not self:ChooseTarget() and (Action == "delete" or Action == "cut") then
        return
    end

    if Action then
        Actions:Run(Action)
    end
end

---@param Key string
---@param Down? boolean
function _MTAX:Key(Key, Down)
    if FREE_KEYS[Key] then
        return
    end

    if TRACKED[Key] then
        self.Held[Key] = Down or nil
    end

    if Main.Testing then
        return
    end

    cancelEvent()
    if Down and not Nudge:IsKey(Key) and not MODIFIERS[Key] then
        Nudge:Finish()
    end

    if MOUSE[Key] then
        return self[MOUSE[Key]](self, Down)
    end

    if not Down or MODIFIERS[Key] or Key == "escape" or Key:match("^F%d+$") then
        return
    end

    if self:Capture(Shortcuts:ChordOf(Key)) or self.View.typing or self.View.busy then
        return
    end

    if (self.Sight or self.Look) and FLYING[Key] and not self:IsDown("lctrl", "rctrl") then
        return
    end

    local Chord = Shortcuts:ChordOf(Key)
    local Action = Shortcuts.ByChord[Chord]
    if Gizmo.Drag or Placing.Now then
        return self:KeyWhileHolding(Key, Chord)
    end

    if self.Sight and ON_TARGET[Action] and not self:ChooseTarget() and (Action == "delete" or Action == "cut") then
        return
    end

    if Action then
        return Actions:Run(Action)
    end

    if self.View.listing and Key:sub(1, 6) == "arrow_" then
        return
    end

    if Nudge:IsKey(Key) and #Scene.Chosen > 0 then
        Nudge:Press(Key)
    end
end

function _MTAX:Escape()
    if Main.Testing then
        return
    end

    cancelEvent()
    if Shortcuts.Capturing then
        Shortcuts.Capturing = nil
        return Page:Send("shortcuts", { list = Shortcuts:List() })
    end

    if self.View.busy or self.View.typing then
        return Page:Send("escape")
    end

    if Gizmo.Drag then
        Gizmo:Cancel()
        return Page:Changed()
    end

    if Placing:Cancel() then
        return
    end

    if self.Ruler.On then
        self.Ruler.On, self.Ruler.Points = false, {}
        return
    end

    if #Scene.Chosen > 0 then
        Scene:Choose({}, "set")
        return Page:Changed()
    end

    if self.Sight then
        self:SetSight(false)
    end
end

---@param X number
---@param Y number
function _MTAX:CursorMove(X, Y)
    if not self.Sight and not self.Look then
        return
    end

    local DX, DY = Camera:Drag(X, Y)
    if DX == 0 and DY == 0 then
        return
    end

    if self.Look then
        self.Look.Moved = self.Look.Moved + math.abs(DX) + math.abs(DY)
    end

    if self.Sight or self.Look.Kind == "look" then
        return Camera:Look(DX, DY)
    end

    if self.Look.Kind == "orbit" then
        return Camera:Orbit(DX, DY, self.Look.Pivot)
    end

    Camera:Pan(DX, DY, self.Look.Scale)
end

---@return table
function _MTAX:Movement()
    if not self.Sight and not (self.Look and self.Look.Kind == "look") or self.View.typing
        or self:IsDown("lctrl", "rctrl")
    then
        return { Forward = 0, Side = 0, Rise = 0 }
    end

    local function On(Key)
        return self.Held[Key] and getKeyState(Key) and 1 or 0
    end

    return { Forward = On("w") - On("s"), Side = On("d") - On("a"), Rise = On("e") - On("q") }
end

--- Frame

---@param Now number
function _MTAX:Pulse(Now)
    if Now - self.PulseAt < PULSE then
        return
    end

    self.PulseAt = Now
    Adding:Settle()
    if self.BackWithKey and not getKeyState("f5") then
        self.BackWithKey = false
    end

    if Page.SelectionDirty and not Gizmo.Drag then
        Page:SendSelection()
    end

    if Nudge.Walk or Gizmo.Drag and Gizmo.Drag.Moved then
        Page:SendLive()
    end

    Page:SendMode()
    Page:SendHover()
end

---@param Milliseconds number
function _MTAX:PreRender(Milliseconds)
    Camera:Update(self:Movement(), Milliseconds)
    Nudge:Keep(getTickCount(), Milliseconds)
    local At = self:Pointer()
    local Lift = (self.Held.pgup and getKeyState("pgup") and 1 or 0)
        - (self.Held.pgdn and getKeyState("pgdn") and 1 or 0)
    local Now = getTickCount()
    if Placing.Now then
        self.Hover, Gizmo.Hot = nil, nil
        Placing:Update(At, Lift, Milliseconds)
    elseif Gizmo.Drag then
        self.Hover = nil
        Gizmo:Update(At, Lift, Milliseconds)
    else
        if self.Press and not Area.Now
            and math.abs(At.X - self.Press.X) + math.abs(At.Y - self.Press.Y) > BAND_REACH * Overlay.Unit
        then
            Area:Begin(self.Press.X, self.Press.Y, self.Press.Mode == "toggle" and "add" or "set", Overlay.Unit)
        end

        if Area.Now then
            Area:Stretch(At.X, At.Y)
        end

        if Now - self.HoverAt > PULSE then
            self.HoverAt = Now
            if Area.Now then
                Area:Search()
            end

            local Free = At.Inside and not Area.Now and (self.Sight or not self.Look)
            Gizmo.Hot = Free and not self.Sight and not self.Ruler.On and not self:IsDown("lshift")
                and Gizmo:Under(At.X, At.Y, Overlay.Unit)
                or nil

            self.Hover = Free and not Gizmo.Hot and not self.Ruler.On
                and (Scene:MarkAt(At.X, At.Y, Overlay.Unit) or Scene:Pick(At.From, At.Way, Overlay.Unit))
                or nil
        end
    end

    self:Pulse(Now)
end

Input = _MTAX:New()

Input:Init()
