---@alias Element userdata

local TRACED = 6
local FOUND_BOXES = 80
local BOXES_NEAR, BOXES_LIMIT = 120, 150
local CHOSEN_BOXES = 60
local MARK_RANGE = 500
local MARK_COLORS = {
    marker = { 117, 96, 204 },
    pickup = { 143, 217, 154 },
    blip = { 242, 165, 111 },
    water = { 80, 150, 255 },
}
local COLORS = {
    world = tocolor(255, 212, 121, 255),
    item = tocolor(143, 217, 154, 255),
    foreign = tocolor(180, 180, 184, 255),
    chosen = tocolor(255, 116, 215, 255),
    faint = tocolor(255, 116, 215, 90),
    removal = tocolor(255, 138, 128, 255),
    line = tocolor(255, 230, 120, 255),
    dark = tocolor(12, 12, 17, 224),
    text = tocolor(242, 242, 242, 255),
    ink = tocolor(23, 23, 29, 255),
}

local _MTAX = {}

_MTAX.__index = _MTAX

function _MTAX:New()
    local Instance = setmetatable({}, self)
    return Instance
end

function _MTAX:Init()
    --- Sent to the page with these same keys
    self.Show = { boxes = false, grid = false, ball = true }

    self.Unit = 1
    self.Scale = Config.Scale.Usual
    self.Ink = Config.Scale.Usual
    self.Font = nil
    self.SmallFont = nil
    self.BallSide = nil
    self.NearBoxes = {}
    self.NearAt = 0
end

---@param Text string
---@param X number
---@param Y number
function _MTAX:DrawNote(Text, X, Y)
    local Width, Height = dxGetTextWidth(Text, 1, self.Font), dxGetFontHeight(1, self.Font)
    dxDrawRectangle(X, Y, Width + 20 * self.Ink, Height + 10 * self.Ink, COLORS.dark)
    dxDrawText(
        Text, X + 10 * self.Ink, Y + 5 * self.Ink, X + 10 * self.Ink + Width, Y + 5 * self.Ink + Height,
        COLORS.text, 1, self.Font
    )
end

function _MTAX:DrawMarks()
    local Interior, Dimension = getElementInterior(localPlayer), getElementDimension(localPlayer)
    for Id, Base in pairs(Scene.List) do
        if Scene:IsMarked(Base) and not Scene.Hidden[Id] and FarView:IsHere(Base, Interior, Dimension) then
            local Item = Scene:ItemOf(Id)
            local X, Y, Depth = getScreenFromWorldPosition(Item.x, Item.y, Item.z)
            if X and Depth < MARK_RANGE then
                local Rgb = MARK_COLORS[Item.type]
                local Chosen = Scene:IsChosen("i" .. Id)
                local Fill = tocolor(Rgb[1], Rgb[2], Rgb[3], 230)
                if Chosen then
                    dxDrawCircle(X, Y, 14 * self.Ink, 0, 360, COLORS.chosen, COLORS.chosen, 24)
                end

                dxDrawCircle(X, Y, 11 * self.Ink, 0, 360, Fill, Fill, 24)
                dxDrawText(
                    Language.Letters[Item.type], X - 11 * self.Ink, Y - 11 * self.Ink, X + 11 * self.Ink,
                    Y + 11 * self.Ink, COLORS.ink, 1, self.SmallFont, "center", "center"
                )
            end
        end
    end
end

---@param Now number
function _MTAX:DrawNearBoxes(Now)
    if Now - self.NearAt > 500 then
        self.NearAt, self.NearBoxes = Now, {}
        local Interior, Dimension = getElementInterior(localPlayer), getElementDimension(localPlayer)
        for Id, Item in pairs(Scene.List) do
            if #self.NearBoxes >= BOXES_LIMIT then
                break
            end

            if not Scene.Hidden[Id] and FarView:IsHere(Item, Interior, Dimension)
                and getDistanceBetweenPoints3D(Item.x, Item.y, Item.z, Camera.X, Camera.Y, Camera.Z) < BOXES_NEAR
            then
                self.NearBoxes[#self.NearBoxes + 1] = Id
            end
        end
    end

    for _, Id in ipairs(self.NearBoxes) do
        local Item = Scene:ItemOf(Id)
        if Item and not Scene:IsChosen("i" .. Id) then
            Geometry:DrawItemBox(
                Item, Scene.Elements[Id], Item.type == "removal" and COLORS.removal or COLORS.item, 1
            )
        end
    end
end

function _MTAX:DrawGrid()
    local Lead = Scene:Leading()
    local Place = Lead and { Lead.item.x, Lead.item.y, Lead.item.z } or Input:Pointed(Input:Pointer())
    local Far = Geometry:Length(Geometry:Minus(Place, Camera:Place()))
    local Square = Far < 25 and 1 or Far < 120 and 5 or 20
    local X, Y, Z =
        math.floor(Place[1] / Square + 0.5) * Square, math.floor(Place[2] / Square + 0.5) * Square, Place[3] + 0.02
    local Reach = 10 * Square
    for Step = -10, 10 do
        local Color = Step == 0 and tocolor(255, 255, 255, 110) or tocolor(255, 255, 255, 45)
        dxDrawLine3D(X + Step * Square, Y - Reach, Z, X + Step * Square, Y + Reach, Z, Color, 1)
        dxDrawLine3D(X - Reach, Y + Step * Square, Z, X + Reach, Y + Step * Square, Z, Color, 1)
    end
end

function _MTAX:DrawRuler()
    local A = Input.Ruler.Points[1]
    if not A then
        return
    end

    local B = Input.Ruler.Points[2] or Input:Pointed(Input:Pointer())
    dxDrawLine3D(A[1], A[2], A[3], B[1], B[2], B[3], COLORS.line, 2)
    local X, Y = getScreenFromWorldPosition((A[1] + B[1]) / 2, (A[2] + B[2]) / 2, (A[3] + B[3]) / 2)
    if not X then
        return
    end

    local Flat = math.sqrt((A[1] - B[1]) ^ 2 + (A[2] - B[2]) ^ 2)
    self:DrawNote(
        Language.Text.Ruler:format(Geometry:Length(Geometry:Minus(A, B)), Flat, math.abs(A[3] - B[3])),
        X + 12 * self.Unit, Y - 12 * self.Unit
    )
end

---@param At table
function _MTAX:DrawArea(At)
    local Now = Area.Now
    local X, Y, ToX, ToY = Now.Low[1], Now.Low[2], Now.High[1], Now.High[2]
    for Index, Entry in ipairs(Now.Found) do
        if Index > FOUND_BOXES then
            break
        end

        local Subject = Entry.Subject or Scene:ItemSubject(Entry.Id)
        if Subject then
            Geometry:DrawItemBox(Subject.item, Subject.element, COLORS[Subject.kind], 2)
        end
    end

    dxDrawRectangle(X, Y, ToX - X, ToY - Y, tocolor(255, 116, 215, 34))
    for _, Line in ipairs({ { X, Y, ToX, Y }, { ToX, Y, ToX, ToY }, { ToX, ToY, X, ToY }, { X, ToY, X, Y } }) do
        dxDrawLine(Line[1], Line[2], Line[3], Line[4], COLORS.chosen, 1.5 * self.Unit)
    end

    if #Now.Found > 0 then
        self:DrawNote(
            #Now.Found == 1 and Language.Text.OneItem or Language.Text.ManyItems:format(#Now.Found),
            At.X + 16 * self.Ink, At.Y + 16 * self.Ink
        )
    end
end

function _MTAX:Render()
    local Width, Height = Camera:Screen()
    if self.Show.grid then
        self:DrawGrid()
    end

    if self.Show.boxes then
        self:DrawNearBoxes(getTickCount())
    end

    if Input.Hover and not Scene:IsChosen(Input.Hover.key)
        and not Bare:Draw(Input.Hover.item, COLORS[Input.Hover.kind], 2)
    then
        Geometry:DrawItemBox(Input.Hover.item, Input.Hover.element, COLORS[Input.Hover.kind], 2)
    end

    for Index = math.max(1, #Scene.Chosen - CHOSEN_BOXES + 1), #Scene.Chosen do
        local Subject = Scene.Chosen[Index]
        local Color = Subject.item.type == "removal" and COLORS.removal or Index == #Scene.Chosen and COLORS.chosen
            or COLORS.faint

        if Index <= #Scene.Chosen - TRACED or not Bare:Draw(Subject.item, Color, 2) then
            Geometry:DrawItemBox(Subject.item, Subject.element, Color, 2)
        end
    end

    for Index, Item in ipairs(Placing.Now and Placing.Now.Items or {}) do
        if not Placing.Now.Shown then
            Geometry:DrawItemBox(Item, Placing.Now.Ghosts[Index], COLORS.chosen, 2)
        end
    end

    self:DrawMarks()
    self:DrawRuler()
    if not Placing.Now and (not Input.Sight or Gizmo.Drag) then
        Gizmo:Draw(self.Unit)
    end

    local At = Input:Pointer()
    if Gizmo.Drag and Gizmo.Drag.Told ~= "" then
        self:DrawNote(Gizmo.Drag.Told, At.X + 18 * self.Unit, At.Y + 18 * self.Unit)
    end

    if Area.Now then
        self:DrawArea(At)
    end

    self.BallSide = nil
    if self.Show.ball and not Input.Sight then
        self.BallSide = Gizmo:Ball(
            Input.View.right * Width - 70 * self.Ink, Input.View.top * Height + 70 * self.Ink, 44 * self.Ink,
            self.Ink, At.Inside and At.X, At.Y, self.SmallFont
        )
    end
end

function _MTAX:Resize()
    self.Unit = select(2, guiGetScreenSize()) / 1080
    if self.Font and self.Ink == self.Unit * self.Scale then
        return
    end

    self.Ink = self.Unit * self.Scale
    for _, Old in ipairs({ self.Font or nil, self.SmallFont or nil }) do
        destroyElement(Old)
    end

    self.Font = dxCreateFont("web/build/fonts/FigtreeMedium.ttf", math.max(8, math.floor(13 * self.Ink + 0.5)))
    self.SmallFont = dxCreateFont("web/build/fonts/FigtreeBold.ttf", math.max(7, math.floor(11 * self.Ink + 0.5)))
end

function _MTAX:Restore()
    Camera:Resize()
    self:Resize()
end

Overlay = _MTAX:New()

Overlay:Init()
