-- "That's the one Marlo's after!": a short message when this player lands a fish he still asks for.
-- Seen in the pockets, before and after the rod: a fish that is let go or does not fit does not count, nor a second one of the same.
local acnh = require("@acnh")
local screen = require("@acnh/screen")
local quests = require("./quests")
local who = require("./who")
local movein = require("./movein")

local reminder = { isOn = function() return true end } -- main.luau puts its setting here

local DAY = { -- the fish of the day
    "Marlo: Hey, that's the {fish} I was after! Bring it by, bud!",
    "Marlo: I can smell that {fish} from here. Come see me, bud!",
    "Marlo: You got my {fish}! Swing by the shop, will ya?",
}
local RARE = "Marlo: Whoa, a {fish}?! That's one of my five, bud! Don't you dare sell it!"
local SECONDS = 6

local function carried() -- { [id] = true } of the fish he asks for in the pockets
    local found, me = {}, acnh.me()
    for _, slot in if me then me:pockets() else {} do
        if not slot:isEmpty() then
            local id = slot:resolvedId()
            if not found[id] and quests.wants(id) then
                found[id] = true
            end
        end
    end
    return found
end

local before, said = nil, 0 -- before: what was carried when the rod came out, nil while not fishing
game.onFrame(function()
    local player = reminder.isOn() and acnh.player()
    if not player then
        before = nil
        return
    end
    local state = tostring(player:state())
    if string.sub(state, 1, 3) == "rod" then
        before = before or (if who.isHome() and (who.marlo() or movein.hasHouse()) then carried() else nil)
    elseif before and (state == "wait" or state == "move") then -- he is done showing it
        local had = before
        before = nil
        for id in carried() do
            if not had[id] then
                local isRare = quests.isRare(id)
                said += 1
                local line = if isRare then RARE else DAY[said % #DAY + 1]
                screen.toast((string.gsub(line, "{fish}", function() return acnh.item(id):name() end)), SECONDS)
                break
            end
        end
    end
end)

return reminder
