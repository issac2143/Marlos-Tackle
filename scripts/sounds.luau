-- The shop's sounds: his screens drip, plop and splash.
-- A page's sounds are those of one SLink user, the one its layout names; the game keeps
-- them in a list though (XLinkHold), so that ours can have one more.
-- They come from a page of their own that nobody sees: a screen is made anew with each tab, which would cut them off
local acnh = require("@acnh")
local screen = require("@acnh/screen")

local sounds = { -- main.luau puts its own here
    isOn = function() return true end,
    isShop = function() return false end, -- whether the player is in his shop with him
}

-- Ours (tools/make_sounds.py), in the file of the voice that says Russian number keys: flat menu sounds, as the cursor's.
-- The sounds of things in the world (the bobber, the register) cannot be heard here: they fade with the distance
local USER, EVENT = "Keyboard_Boy_ru", "Decide_%d_\u{30ED}\u{30B7}\u{30A2}\u{8A9E}"
local EVENTS = {}
for i, what in { "move", "tab", "put", "take", "open", "leave", "pay", "coins" } do
    EVENTS[what] = string.format(EVENT, i)
end
local QUIET = 5 -- frames without a drip after another sound: each tab sets the cursor anew
local WAIT, STAY = 45, 60 -- frames a sound waits for the page at most; the page stays after the last screen
local LOOK = 15 -- frames between looks whether he is there

local LAYOUT, OWN = "SeasonEdit", "UI_SeasonEdit" -- a page of the game's that is never there with ours; its user

local types = acnh.define({
    MarloHold = {
        methods = {
            event = "0x3da4cf4 ptr(SafeString* name)",
            -- Once for each page (0x3c72e88), before the game looks which user has which event (0x3da4ab0)
            user = "0x3da4bd0 void(SafeString* name, bool flag)",
        },
    },
})

local speaker = screen.new({ passive = true, sounds = LAYOUT, build = function() end })
local isAdding = false
types.MarloHold.user:after(function(hold, name, flag)
    if isAdding or not speaker.isOpen or (if type(name) == "string" then name else name:text()) ~= OWN then
        return
    end
    isAdding = true
    hold:user(USER, flag)
    for _, event in EVENTS do
        hold:event(event)
    end
    isAdding = false
end)

local frame, last, since = 0, 0, 0 -- the frame now, of the last sound, with the last screen
local waiting = nil -- what is to be heard as soon as the page is there
local screens = {} -- his, and whether each was open
local isShop = false

function sounds.play(what)
    if not sounds.isOn() or what == "move" and frame - last < QUIET then
        return
    end
    last = frame
    if not (speaker.isReady and speaker:sound(EVENTS[what])) then
        waiting = { what = what, frame = frame }
    end
end

-- From now on this screen is heard when it comes and goes
function sounds.follow(of)
    screens[of] = false
end

game.onFrame(function()
    frame += 1
    local isAny = false
    for of, was in screens do
        isAny = isAny or of.isOpen
        if of.isOpen ~= was then
            screens[of] = of.isOpen
            sounds.play(if of.isOpen then "open" else "leave")
        end
    end
    since = if isAny then frame else since
    if frame % LOOK == 0 then
        isShop = acnh.player() ~= nil and sounds.isShop() -- there it is ready before he is asked
    end
    local wants = sounds.isOn() and acnh.player() ~= nil and (isShop or frame - since < STAY)
    if speaker.isOpen and not wants then
        waiting = nil
        speaker:close()
    elseif wants and not speaker.isOpen then
        speaker:open()
    elseif speaker.isReady and waiting then
        if frame - waiting.frame < WAIT then
            speaker:sound(EVENTS[waiting.what])
        end
        waiting = nil
    end
end)

return sounds
