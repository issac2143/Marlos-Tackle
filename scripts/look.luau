-- What Marlo's screens are made of: the window, price cells, balloons and bell counter of the game's own shops, at the places,
-- sizes and colours its layouts have them (ShopBuy, LBtnListShopBtn, LShopBuyCategory, LShopBuyCategoryLR, LPocketBalloon,
-- MsgWin, MsgWinSelWin, LBellCounterRT). Parts that others use as a part are the game's, from the player's own game; the rest
-- are pictures of ours (tools/menu_pictures.py).
local ui = require("@acnh/ui")
local sounds = require("./sounds")

local look = {}

local CREAM, TEAL, NAME_INK = { 255, 249, 227 }, { 0, 182, 169 }, { 255, 251, 214 }
local TALK, TALK_INK, YELLOW = { 255, 250, 230 }, { 130, 113, 85 }, { 255, 206, 0 }
local TAG, TAG_INK = { 232, 105, 44 }, { 255, 250, 230 }

look.X, look.Y = 212, 172 -- the middle of the window
local LETTER = 0.56 -- of a text's size: about how wide a letter is

function look.commas(number)
    local text = tostring(math.floor(number))
    repeat
        local count
        text, count = string.gsub(text, "^(%d+)(%d%d%d)", "%1,%2")
    until count == 0
    return text
end

-- A text in lines of so many letters: the screen's own wrap is not for one that changes
function look.lines(text, letters)
    local out, length = {}, 0
    for word in string.gmatch(text, "%S+") do
        local size = utf8.len(word) or #word
        if #out > 0 then
            local breaks = length + 1 + size > letters
            table.insert(out, if breaks then "\n" else " ")
            length = if breaks then 0 else length + 1
        end
        table.insert(out, word)
        length += size
    end
    return table.concat(out)
end

-- How wide a line about is: commas and the like are narrow
local function wide(text, size)
    local _, narrow = string.gsub(text, "[,%.'il%s!]", "")
    return ((utf8.len(text) or #text) - narrow * 0.5) * LETTER * size
end

-- Four corners of a picture each, around the middle
local function corners(node, name, x, y, width, height, color)
    for side, sign in { L = -1, R = 1 } do
        for part, up in { T = 1, B = -1 } do
            node:image({ x = sign * x, y = up * y, width = width, height = height, texture = `Layout_Marlo{name}{part}{side}`, color = color })
        end
    end
end

-- ---- the pond: the window the goods are in ---------------------------------------------------------------------------

local clock = 0 -- seconds, for what moves
game.onFrame(function()
    clock = os.clock()
end)

local function sway(seconds, shift, far) -- to and fro
    return math.sin((clock / seconds + shift) * math.pi * 2) * far
end

local BOBBERS = 152 -- the middle of the tabs
local HALF_WIDE, EDGE_UP, FOOT = 440, 225, 290 -- the water, from the middle of the window (tools/pond_pictures.py has the same)
local TILE_COLUMNS, TILE_ROWS, WAVE = 6, 4, 64
local TILE_WIDE, TILE_TALL = 2 * HALF_WIDE / TILE_COLUMNS, (EDGE_UP + FOOT) / TILE_ROWS
local SHADOW = { 28, 92, 112 } -- a fish's, in the water
local OFF_INK = { 62, 128, 134 } -- a sign's on a bobber that is not up

local function waves(window, texture, y, seconds, shift)
    for column = 1, TILE_COLUMNS do
        window:image({
            x = -HALF_WIDE + (column - 0.5) * TILE_WIDE, y = function() return y + sway(seconds, shift, 3) end,
            width = TILE_WIDE + 1, height = WAVE, texture = texture,
        })
    end
end

-- A fish's shadow that swims through, as those in the game's rivers, and back some time later
local function swimmer(window, y, long, seconds, shift)
    local REACH = HALF_WIDE - long * 0.6
    local function at() -- from -1 to 1 and back, and whether it is on its way back
        local t = (clock / seconds + shift) % 2
        return if t < 1 then t * 2 - 1 else 3 - t * 2, t >= 1
    end
    for _, isBack in { false, true } do
        window:image({
            x = function() return (at()) * REACH end, y = function() return y + sway(5, shift, 10) end,
            width = long, height = long, texture = if isBack then "Layout_MarloPondFishL" else "Layout_MarloPondFishR", color = SHADOW,
            visible = function() return select(2, at()) == isBack end,
            alpha = function() return math.clamp((1 - math.abs((at()))) * 5, 0, 1) * 0.2 end, -- it comes out of the deep
        })
    end
end

-- A small bubble from the sand to the waves
local function bead(window, x, size, seconds, shift)
    local FROM, TO = -200, EDGE_UP - 30
    local function t() return (clock / seconds + shift) % 1 end
    window:image({
        x = function() return x + sway(2.6, shift, 7) end, y = function() return FROM + (TO - FROM) * t() end,
        width = size, height = size, texture = "Layout_MarloPondBead",
        alpha = function() return math.clamp(math.min(t(), 1 - t()) * 8, 0, 1) * 0.8 end,
    })
end

-- name: what is shown; sign: its sign, where there are no tabs; tabs: signs, shown as bobbers on the water, with the at()th up
function look.window(root, name, sign, tabs, at)
    local window = root:group({ x = look.X, y = look.Y, width = 2 * HALF_WIDE, height = 640 })
    waves(window, "Layout_MarloPondWaveBack", EDGE_UP + 8, 3.4, 0.5)
    for i, icon in tabs or {} do
        local x, shift = BOBBERS + (i - (#tabs + 1) / 2) * 102, i * 0.23
        local isUp = i == at
        local size = if isUp then 124 else 98
        local bobber = window:group({
            x = x, y = function() return (if isUp then 282 else 266) + sway(2.8, shift, 4) end, width = size, height = size,
            rotate = function() return sway(3.6, shift, 4) end,
        })
        bobber:image({ width = size, height = size, texture = if isUp then "Layout_MarloPondBobberOn" else "Layout_MarloPondBobberOff" })
        bobber:image({ y = size * 0.015, width = size * 0.43, height = size * 0.43, texture = icon, color = if isUp then TAG else OFF_INK })
    end
    for row = 1, TILE_ROWS do
        for column = 1, TILE_COLUMNS do
            window:image({
                x = -HALF_WIDE + (column - 0.5) * TILE_WIDE, y = EDGE_UP - (row - 0.5) * TILE_TALL,
                width = TILE_WIDE + 2, height = TILE_TALL + 2, texture = `Layout_MarloPondWater{row}{column}`,
            })
        end
    end
    swimmer(window, -118, 170, 17, 0.2)
    swimmer(window, 92, 110, 23, 1.3)
    for i, x in { -304, -116, 4, 188, 318 } do
        bead(window, x, 12 + i % 3 * 5, 7 + i % 4, i * 0.37)
    end
    waves(window, "Layout_MarloPondWave", EDGE_UP + 2, 3, 0)

    local SIZE, ICON = 38, 50 -- the name, as over the fitting room's tabs
    local long = wide(name, SIZE) + if sign then ICON + 10 else 0
    local tag = window:group({ x = if tabs then -HALF_WIDE + (long + 84) / 2 - 6 else 0, y = 284, width = long + 84, height = 64 })
    tag:panel({ width = long + 84, height = 60, radius = 30, color = TAG })
    tag:text(name, { x = if sign then (ICON + 10) / 2 else 0, y = 2, width = long + 40, height = 54, size = SIZE, color = NAME_INK })
    if sign then
        tag:image({ x = -(long - ICON) / 2, width = ICON, height = ICON, texture = sign, color = NAME_INK })
    end
    return window
end

-- The L and R of the game's own tabs (a part of Nook Shopping's), at the ends of the bobbers
-- count: how many bobbers there are
function look.sides(window, count)
    local reach = ((count or 5) - 1) * 51
    window:part("LCatalogCategoryOther", { x = BOBBERS, y = 300, width = 640, height = 138, onFrame = function(control)
        control:find("W_CategoryBase_00").visible = false
        for i = 0, 8 do
            control:find(`L_Category_0{i}`).visible = false
        end
        for side, sign in { L = -1, R = 1 } do
            for k = 0, 2 do -- theirs are 318 further out
                control:find(`N_{side}_0{k}`):moveTo(sign * (reach + 75 - 318), 0)
            end
        end
    end })
end

-- ---- what is in it -------------------------------------------------------------------------------------------------

local COLUMNS, PITCH, ROW = 4, 196, 205
local PRICE, BELL, SPACE, ICON, ORB = 31, 38, 5, 126, 162
local WORDS = 1.2 -- letters are wider than the digits of a price
local PLATE = { 31, 116, 130 } -- behind the price

-- count(), picture(index), price(index) (a number; or a text, then without the bell), faded(index), onPress(index),
-- onFocus(index), badge(index) (how many of it are in the barrel), zoom(index): the pictures are the Critterpedia's, drawn so much bigger
function look.list(window, props)
    local list
    list = window:list({
        y = 6, width = COLUMNS * PITCH, height = ROW * 2, columns = COLUMNS, rowHeight = ROW, gap = 0, around = 1,
        count = props.count, onPress = props.onPress,
        onFocus = function(index)
            sounds.play("move")
            if props.onFocus then
                props.onFocus(index)
            end
        end,
        cell = function(cell, index)
            local big = 1 -- the one with the cursor grows a little, as the game's
            local function isFaded() return props.faded ~= nil and props.faded(index()) == true end
            local function price()
                local value = props.price(index())
                return if type(value) == "number" then look.commas(value) else value or "", type(value) == "number"
            end
            local function long()
                local text, hasBell = price()
                return if hasBell then wide(text, PRICE) + BELL + SPACE else wide(text, PRICE) * WORDS
            end
            local function lift() return 20 + sway(4.2, index() * 0.29, 3) end -- they float
            cell:image({
                y = lift, width = ORB, height = ORB, texture = "Layout_MarloPondBubble",
                scale = function()
                    big += ((if cell.owner.focused == cell then 1.12 else 1) - big) * 0.3
                    return big
                end,
                alpha = function() return if isFaded() then 0.5 else 1 end,
            })
            for _, layer in { { down = 5, color = SHADOW, part = 0.22 }, { down = 0, color = { 255, 255, 255 }, part = 1 } } do -- its shadow, then it
                cell:image({
                    y = function() return lift() - layer.down end, width = if props.zoom then ORB - 14 else ICON, height = if props.zoom then (ORB - 14) / 2 else ICON, color = layer.color,
                    texture = function() return props.picture(index()) end,
                    scale = function() return big * (if props.zoom then props.zoom(index()) else 1) end,
                    alpha = function() return layer.part * (if isFaded() then 0.45 else 1) end,
                })
            end
            cell:panel({ y = -72, width = function() return long() + 56 end, height = 42, radius = 21, color = PLATE })
            cell:part("LBtnListShopBtn", { width = PITCH, height = ROW, onFrame = function(control) -- only its bell is used
                for _, name in { "P_Icon_00", "N_Capture_00", "T_Price_00", "P_Line_00", "P_LineL_00", "P_LineR_00", "L_LoadingIcon_00" } do
                    local pane = control:find(name)
                    if pane then
                        pane.visible = false
                    end
                end
                local bell = control:find("N_BellIcon_00")
                bell.visible = select(2, price())
                bell:moveTo(-long() / 2 + BELL / 2, -14)
            end })
            cell:text(function() return (price()) end, {
                x = function()
                    local _, hasBell = price()
                    return -long() / 2 + (if hasBell then BELL + SPACE else 0) + 80
                end, y = -71, width = 160, height = 38, size = PRICE, color = CREAM, align = "left", room = 24,
            })
            if props.badge then -- as the basket on what is picked in the game's fitting room, with how many
                local function many() return props.badge(index()) or 0 end
                local function wideOf() return if many() > 1 then 72 + #tostring(many()) * 17 else 54 end
                local badge = cell:group({ x = -64, y = 70, width = 120, height = 50, visible = function() return many() > 0 end })
                badge:panel({ x = function() return (wideOf() - 54) / 2 end, width = wideOf, height = 50, radius = 25, color = TAG })
                badge:image({ width = 36, height = 36, texture = "Layout_MarloSignBarrel", color = CREAM })
                badge:text(function() return if many() > 1 then tostring(many()) else "" end, {
                    x = function() return 22 + (wideOf() - 66) / 2 end, width = 70, height = 40, size = 32, color = CREAM,
                })
            end
        end,
    })
    -- The kit stops with the cursor's row wherever it fits: here always at whole rows, two of them
    local first, was = 0, nil -- the row at the top, and how far the goods were moved
    local function follow()
        local cell, content = list.owner.focused, list.content
        if not content or not list.start or not cell or cell.of ~= list then
            return 0
        end
        local line, last = (cell.index - 1) // COLUMNS, (props.count() - 1) // COLUMNS
        first = math.clamp(first, math.max(line - 1, 0), line)
        first = math.clamp(first, 0, math.max(last - 1, 0))
        local wanted = list.start + first * ROW
        local y = was and was + (wanted - was) * 0.3 or wanted
        if math.abs(wanted - y) < 1 then
            y = wanted
        end
        if content.props.y ~= y then
            content:set({ y = y })
            list.owner.relinks = true -- where the cursor goes from here
        end
        was, list.free = y, cell -- so the kit leaves it alone
        return 0
    end
    window:group({ x = follow, width = 1, height = 1 })
    return list
end

-- A name on the sand. text()
function look.nameTag(window, text)
    local SIZE = 36
    local tag = window:group({ y = -246, width = 740, height = 62, visible = function() return text() ~= "" end })
    tag:panel({ width = function() return math.max(wide(text(), SIZE) + 100, 200) end, height = 58, radius = 29, color = TEAL })
    tag:text(text, { y = 2, width = 700, height = 54, size = SIZE, color = NAME_INK, room = 48 })
end

-- A line on a plate, as the prices have. text()
function look.plate(window, text, y)
    window:panel({ y = y, width = function() return wide(text(), PRICE) * WORDS + 64 end, height = 46, radius = 23, color = PLATE })
    window:text(text, { y = y + 1, width = 760, height = 40, size = PRICE, color = CREAM, room = 48 })
end

-- One fish, big, that swims on the spot. texture: the Critterpedia's, twice as wide as tall. isPale()
function look.fish(window, texture, zoom, isPale)
    window:image({
        x = function() return sway(5.2, 0, 12) end, y = function() return 40 + sway(3.1, 0.3, 7) end, rotate = function() return sway(4.3, 0.6, 2) end,
        width = 540 * zoom, height = 270 * zoom, texture = texture,
        alpha = function() return if isPale() then 0.4 else 1 end,
    })
end

-- The name of what the cursor is on, on the sand: there it covers nothing. And an arrow while there is more below. name(index)
function look.nameOf(window, list, name, count)
    local function index()
        local cell = list.owner.focused
        return if cell and cell.of == list then cell.index else nil
    end
    local function text()
        local at = index()
        return at and name(at) or ""
    end
    look.nameTag(window, text)
    window:image({
        y = function() return -201 + sway(1.2, 0, 3) end, width = 64, height = 18, texture = "Layout_MarloBeak", color = CREAM,
        visible = function()
            if list.props.visible == false then -- the goods are hidden ("How many?")
                return false
            end
            local line = ((index() or 1) - 1) // COLUMNS
            return (count() - 1) // COLUMNS > math.max(line, 1)
        end,
    })
end

-- ---- Marlo's words, the answers, the bells -------------------------------------------------------------------------

-- How the game's own talk moves, from its files (MsgWin_In and _Out, MsgWinSelWin_In and _Out): { frame, size, slope }
local FRAMES = 30 -- a second
local LETTERS, BREATH = 28, 0.12 -- letters a second, seconds from the last one to the answers
local TALK_IN, TALK_IS_IN = { { -6, 0.47, 0 }, { 3, 0.878, 0.043 }, { 11, 1.01, 0 }, { 17, 1, 0 } }, 17
local TAG_IN = { { 0, 0.9, 0.017 }, { 11, 1, 0 } }
local TALK_OUT = { { 0, 1, -0.005 }, { 3, 0.99, 0 }, { 8, 1.05, 0.021 } }
local ANSWER_IN = { { 0, 0.8, 0.057 }, { 4, 1.03, 0 }, { 8, 1, 0 } }
local ANSWER_OUT = { { 4, 1, 0 }, { 12, 1.05, 0.006 } }
local IS_OUT = 10

local function curve(keys, frame)
    if frame <= keys[1][1] then
        return keys[1][2]
    end
    for i = 2, #keys do
        local from, to = keys[i - 1], keys[i]
        if frame < to[1] then
            local long = to[1] - from[1]
            local t = (frame - from[1]) / long
            return from[2] * (2 * t ^ 3 - 3 * t ^ 2 + 1) + from[3] * long * (t ^ 3 - 2 * t ^ 2 + t)
                + to[2] * (3 * t ^ 2 - 2 * t ^ 3) + to[3] * long * (t ^ 3 - t ^ 2)
        end
    end
    return keys[#keys][2]
end

-- A talk as the game's: the balloon pops up, the words come letter by letter, then the answers pop up.
-- words(): what he says; another text is said from its start. focus(): the cursor may go to the answers.
-- A text that changes while the screen still draws the last frame flickers (words gone, or a mix of both), and here it
-- changes with each letter. So there are SHEETS of them: the next words go on one that has not been seen for a while
local SHEETS = 4
function look.speech(words, focus)
    local speech = { isReady = false }
    local sheets, top = table.create(SHEETS, ""), 1
    local time, told, waited, answered, said, letters, leaving, done = 0, 0, 0, 0, nil, 0, nil, nil

    function speech.start()
        time, told, waited, answered, said, leaving, done = 0, 0, 0, 0, nil, nil, nil
        speech.isReady = false
    end

    local function go(seconds)
        if leaving then
            leaving += seconds * FRAMES
            if leaving >= IS_OUT and done then
                local f = done
                done = nil
                f()
            end
            return
        end
        local text = words()
        if text ~= said then
            said, letters = text, utf8.len(text) or #text
            told, waited, answered, speech.isReady = 0, 0, 0, false
        end
        time += seconds * FRAMES
        if time < TALK_IS_IN then
            return
        elseif told < letters then
            told = math.min(told + seconds * LETTERS, letters)
        elseif not speech.isReady then
            waited += seconds
            if waited >= BREATH then
                speech.isReady = true
                focus()
            end
        else
            answered += seconds * FRAMES
        end
    end

    function speech.update(seconds)
        go(seconds)
        local text = speech.text()
        if text ~= sheets[top] then
            top = top % SHEETS + 1
            sheets[top] = text
        end
    end

    function speech.sheet(i)
        return sheets[i]
    end

    function speech.isTop(i)
        return i == top
    end

    -- A: while he talks, all of it at once, as in the game; after it, f()
    function speech.press(f)
        if leaving then
            return
        elseif speech.isReady then
            f()
        else
            time, told = math.max(time, TALK_IS_IN), letters
        end
    end

    -- All of it goes, then f()
    function speech.leave(f)
        if not leaving then
            leaving, done = 0, f
        end
    end

    function speech.text()
        if not said or told < 1 then
            return ""
        elseif told >= letters then
            return said
        end
        return string.sub(said, 1, utf8.offset(said, math.floor(told) + 1) - 1)
    end

    local function fade(from) -- out, from a frame on
        return if leaving then math.clamp(1 - (leaving - from) / 6, 0, 1) else 1
    end
    function speech.size()
        return if leaving then curve(TALK_OUT, leaving) else curve(TALK_IN, time)
    end
    function speech.alpha()
        return if said then math.min(time, 1) * fade(2) else 0
    end
    function speech.tagSize()
        return curve(TAG_IN, time)
    end
    function speech.tagAlpha()
        return math.clamp((time - 2) / 2, 0, 1)
    end
    function speech.answerSize()
        return if leaving then curve(ANSWER_OUT, leaving) else curve(ANSWER_IN, answered)
    end
    function speech.answerAlpha()
        return if speech.isReady then math.min(answered, 1) * fade(4) else 0
    end
    return speech
end

-- As MsgWin: the balloon at the bottom, the name at its upper left. words(): at most three lines, from the top; or a speech
function look.talk(root, words, speech)
    local function fromTop(text)
        local _, breaks = string.gsub(text, "\n", "")
        return text .. string.rep("\n ", math.max(2 - breaks, 0))
    end
    local talk = root:group({ y = -320, width = 1400, height = 420, scale = speech and speech.size, alpha = speech and speech.alpha })
    talk:rect({ width = 612, height = 343, color = TALK })
    corners(talk, "Talk", 469, 90, 330, 180, TALK)
    for i = 1, if speech then SHEETS else 1 do
        talk:text(function() return fromTop(if speech then speech.sheet(i) else words()) end, {
            x = 2, y = -6, width = 1060, height = 242, size = 46, color = TALK_INK, align = "left", room = 160,
            visible = speech and function() return speech.isTop(i) end,
        })
    end
    local tag = talk:group({
        x = -478, y = 160, width = 260, height = 70, rotate = 4, scale = speech and speech.tagSize, alpha = speech and speech.tagAlpha,
    })
    tag:panel({ width = 240, height = 70, radius = 35, color = TAG })
    tag:text("Marlo", { y = 1, width = 220, height = 54, size = 42, color = TAG_INK })
    return talk
end

-- As MsgWinSelWin with up to five answers. list: { text, onPress }; gives the buttons.
-- With a speech they are there once he is done, and A before that only hurries him
function look.answers(root, list, speech)
    local tall = math.max(#list * 82 + 172, 420)
    local balloon, buttons = root:group({
        x = 600, y = math.min(tall / 2 - 100, 530 - tall / 2), width = 600, height = tall, scale = speech and speech.answerSize, alpha = speech and speech.answerAlpha,
    }), {}
    corners(balloon, "Answer", 150, tall / 4, 300, tall / 2, TALK)
    for i, answer in list do
        local long, button = wide(answer.text, 42), nil
        button = balloon:button({ y = (#list + 1) / 2 * 82 - i * 82, width = 492, height = 78, onPress = function()
            if speech then speech.press(answer.onPress) else answer.onPress() end
        end })
        button:panel({ y = -13, width = long + 48, height = 34, radius = 17, color = YELLOW, visible = function()
            return button.owner.focused == button
        end })
        button:text(answer.text, { width = 490, height = 54, size = 42, color = TALK_INK })
        table.insert(buttons, button)
    end
    return buttons
end

-- As the counter at the upper right in the game's shops. bells()
-- The game's grows to the left from x 950 to fit its own number; ours is in the middle of it at its least width
function look.bells(root, bells)
    local counter = root:group({ x = 932, y = 416, width = 302, height = 170 })
    counter:part("LBellCounterRT", { width = 302, height = 170, onFrame = function(control)
        control:find("N_BU_00"):moveTo(0, 0)
        control:find("T_Num_00").visible = false -- ours is over it
    end })
    counter:text(function() return look.commas(bells()) end, { x = -127, y = 5, width = 230, height = 62, size = 44, color = CREAM, room = 24, rotate = -3 })
end

-- The bank card over the bell counter: what is bought here is paid from the bank first
function look.card(root)
    root:image({ x = 812, y = 482, width = 104, height = 104, texture = "Layout_MarloCard" })
end

-- The fishing barrel what is picked goes into, and what it comes to. props: total() (a number or a text), label, count(), picture(nth) of the last ones in it; with a second value it is the Critterpedia's, drawn so much bigger, and looks out
function look.barrel(root, props)
    local PALE = { 255, 251, 232 }
    local at = root:group({ x = -690, y = 250, width = 460, height = 520 })
    local jump, before = 0, props.count()
    local function hop() -- it jumps a little when something is put in
        local now = props.count()
        if now > before then
            jump = 1
        end
        before = now
        jump *= 0.86
        return 1 + jump * 0.07
    end
    local size = 1
    local tub = at:group({ y = function() return 66 + sway(3.2, 0, 5) end, width = 300, height = 330, rotate = function() return sway(4.4, 0.2, 1.6) end })
    local function image(texture, x, y, width, more)
        local all = { x = x, y = y, width = width, height = width, texture = texture }
        for k, v in more or {} do
            all[k] = v
        end
        tub:image(all)
    end
    image("Layout_MarloBarrelBack", 0, 0, 300, { scale = function() size = hop(); return size end })
    for nth, place in { { -46, 92, 10 }, { 46, 94, -9 }, { 0, 84, 2 } } do
        tub:image({
            x = place[1], y = place[2], width = 128, height = 128, rotate = place[3],
            texture = function() return (props.picture(nth)) end,
            visible = function() local picture, zoom = props.picture(nth); return picture ~= nil and not zoom end,
            scale = function() return size end,
        })
        tub:image({
            x = place[1] * 1.1, y = place[2] - 6, width = 220, height = 110, rotate = -80 + place[3],
            texture = function() return (props.picture(nth)) end,
            visible = function() local picture, zoom = props.picture(nth); return picture ~= nil and zoom ~= nil end,
            scale = function() return size * (select(2, props.picture(nth)) or 1) end,
        })
    end
    image("Layout_MarloBarrelFront", 0, 0, 300, { scale = function() return size end })
    local sign = at:group({ y = -118, width = 360, height = 164 })
    for i = 1, 3 do
        sign:image({ x = (i - 2) * 120, width = 122, height = 164, texture = `Layout_MarloPondTotal{i}` })
    end
    sign:text(props.label or "Total", { y = 11, width = 260, height = 50, size = 36, color = PALE })
    sign:text(function()
        local total = props.total()
        return if type(total) == "number" then look.commas(total) else total
    end, { y = -44, width = 280, height = 62, size = 46, color = PALE, room = 24 })
end

-- "How many?" in place of the goods (hide them: the game's price tags are drawn over all of ours), in the pond's own look: the thing in its bubble, the number between two beaks, what it comes to on a
-- plate. props: picture, count(), price(), onPress, onLeft, onRight. The button that has the cursor is returned
function look.counter(window, props)
    local at = window:group({ y = 6, width = COLUMNS * PITCH + 40, height = ROW * 2 + 20 })
    at:panel({ width = COLUMNS * PITCH - 20, height = ROW * 2 - 20, radius = 48, color = SHADOW, alpha = 0.55 })
    local float = function() return sway(4.2, 0, 4) end
    at:image({ x = -170, y = function() return 24 + float() end, width = 250, height = 250, texture = "Layout_MarloPondBubble" })
    at:image({ x = -170, y = function() return 24 + float() end, width = 170, height = 170, texture = props.picture })
    local jump, before = 0, props.count()
    local function pop() -- the number jumps a little when it changes
        local now = props.count()
        if now ~= before then
            jump, before = 1, now
        end
        jump *= 0.8
        return 1 + jump * 0.12
    end
    at:text(function() return tostring(props.count()) end, { x = 150, y = 40, width = 220, height = 120, size = 100, color = CREAM, room = 8, scale = pop })
    for side = -1, 1, 2 do
        at:image({
            x = function() return 150 + side * (165 + sway(1.2, 0, 6)) end, y = 40, width = 96, height = 27,
            texture = "Layout_MarloBeak", color = CREAM, rotate = side * 90,
        })
    end
    look.plate(at:group({ x = 150, width = 400, height = 100 }), function() return look.commas(props.price()) .. " bells" end, -96)
    return at:button({
        width = COLUMNS * PITCH, height = ROW * 2, up = false, down = false,
        onPress = props.onPress, onLeft = props.onLeft, onRight = props.onRight,
    })
end

return look
