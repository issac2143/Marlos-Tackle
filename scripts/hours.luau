-- Marlo minds the shop from 5 AM to 10 PM: only after that does he go out, or to bed, as any villager.
-- The game gives each villager a plan for the day, a list of what they do from when to when. The first that fits the time
-- counts. We put "at home all day, up and about" (a kind the game has itself) first in his, until 22:00, each time right
-- before the game chooses: so when the island loads he is put in his shop, not outside. (Once he is outside and you are
-- there too, the game does not send him home: it would look as if he vanished.)
-- Nothing here runs each frame, and nothing may wait for the island: see who.luau.
-- Read in the program (3.0.3), CLAUDE.md has the details.
local acnh = require("@acnh")
local marlo = require("./who").marlo
local types = acnh.types

local OPENS, CLOSES = 5, 22

local VILLAGERS, SIZE = 0x52fe348, 0xba0 -- what the game keeps of the ten villagers while it runs
local IS_HERE, PLAN, NOW = 0xaf9, 0x8b0, 0xaa0 -- NOW: the part of the plan that counts
local DAYS = 0x10 -- of a plan: how many parts his getting up and going to bed has, 2 or more once it is made
local LIST, FIRST, COUNT, ROOM = 0x70, 0x78, 0x80, 0x98 -- of a plan
local LINK = 0x10 -- of a part: where the one before and the one after it are
local ADD_FIRST, CHOOSE, SET_PLACE = 0x204d3b0, 0x204d690, 0x20dafb0
local AT_HOME = 4 -- the kind of plan, a row of NpcCastScheduleData
local AGREED = { [19] = true, [20] = true, [21] = true, [22] = true, [23] = true, [24] = true, [25] = true, [26] = true, [27] = true }
    -- treasure hunts, visits and parties: what he does with you is not broken off
local OUTDOORS, HOME = 0, 1

local hours = { isOn = function() return true end } -- main.luau puts its setting here

function hours.isOpen()
    local clock = types.GameClock.instance()
    local hour = clock and clock.now.hour
    return hour ~= nil and hour >= OPENS and hour < CLOSES
end

local function addressOf(index)
    return game.base + VILLAGERS + SIZE * index
end

local function kindNow(index)
    local now = mem.read("u64", addressOf(index) + NOW)
    return if now ~= 0 then mem.read("u32", now + 4) else nil
end

-- The link of ours, when it is in his plan
local function ours(plan)
    local link = mem.read("u64", plan + FIRST)
    for _ = 1, mem.read("u32", plan + COUNT) do
        if link == 0 or link == plan + LIST then
            break
        end
        local part = link - LINK
        if mem.read("u32", part + 4) == AT_HOME and mem.read("u8", part) == OPENS and mem.read("u8", part + 2) == CLOSES then
            return link
        end
        link = mem.read("u64", link + 8)
    end
    return nil
end

local function putFirst(plan, link)
    local before, after, first = mem.read("u64", link), mem.read("u64", link + 8), mem.read("u64", plan + FIRST)
    mem.write("u64", before + 8, after)
    mem.write("u64", after, before)
    mem.write("u64", link, plan + LIST)
    mem.write("u64", link + 8, first)
    mem.write("u64", first, link)
    mem.write("u64", plan + FIRST, link)
end

local function keepHome(index, plan)
    if mem.read("u8", addressOf(index) + IS_HERE) == 0 or mem.read("u32", plan + DAYS) < 2 then
        return -- no plan yet: ADD_FIRST reads the first two of DAYS without looking, and the game crashes (seen 2026-12-13)
    end
    local first = mem.read("u64", plan + FIRST)
    if first == 0 then
        return
    end
    if AGREED[kindNow(index) or -1] or first ~= plan + LIST and AGREED[mem.read("u32", first - LINK + 4)] then
        return
    end
    local link = ours(plan)
    if link then
        if link ~= first then
            putFirst(plan, link) -- the game put a visit to another villager or the like before it
        end
        return
    end
    if mem.read("u32", plan + COUNT) >= mem.read("u32", plan + ROOM) then
        return
    end
    local part = mem.temp(16) -- from hour, minute, to hour, minute, kind; the rest stays 0: he sleeps and dozes as usual
    mem.write("u8", part, OPENS)
    mem.write("u8", part + 2, CLOSES)
    mem.write("u32", part + 4, AT_HOME)
    mem.write("u8", part + 10, 1) -- as the game's own row has it: he finds things to do
    game.call(game.base + ADD_FIRST, "v(ppb)", plan, part, false)
end

-- (plan, index, ?, even if a player would see it)
game.hook(game.base + CHOOSE, "b(pubb)", function(original, plan, index, ...)
    if hours.isOn() and index == marlo() and plan == addressOf(index) + PLAN then
        keepHome(index, plan)
    end
    return original(plan, index, ...)
end)

local told

-- Should he still want to go out, he stays. (index*, place*, ...)
game.hook(game.base + SET_PLACE, "v(pppbbb)", function(original, who, place, ...)
    local index = mem.read("u32", who)
    if index == marlo() then
        local kind = kindNow(index)
        if mem.read("u32", place) == OUTDOORS and kind == AT_HOME and hours.isOn() and hours.isOpen() then
            place = mem.temp(4)
            mem.write("u32", place, HOME)
        end
        hours.place = mem.read("u32", place)
        local news = `Marlo's place: {hours.place}, his plan: {kind}`
        if news ~= told then
            told = news
            print(news)
        end
    end
    return original(who, place, ...)
end)

return hours
