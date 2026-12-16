-- Marlo's special baits: items of their own (romfs/NookKit, made by tools/make_baits.py), copies of the game's Fish Bait, so they
-- stack and are thrown as that is. Which one was thrown changes which fish comes, and the colour of the crumbs in the water.
-- Only fish the game could have sent there, in that month, come: it is asked again, not told.
local acnh = require("@acnh")
local screen = require("@acnh/screen")
local tables = require("@acnh/tables")
local crumbs = require("./crumbs")

local bait = {}

local SIZES = { "SS", "S", "M", "L", "U", "LL", "LLL", "K", "J" } -- ShadowTypes, small to big; U is long and thin, K and J have fins
local NIGHT = 2 -- of the game's times of day: 0 morning and evening, 1 day, 2 night

local function sizeOf(fish)
    local row = tables.FishStatusParam:find("ItemID", fish)
    for size, name in SIZES do
        if row and row.ShadowType == acnh.hash(name) then
            return size
        end
    end
    return 0
end

local function priceOf(fish)
    local row = tables.ItemParam:find("UniqueID", fish)
    return if row then row.Price else 0
end

local function isNew(fish)
    local land, item = acnh.land(), acnh.item(fish)
    return land ~= nil and item ~= nil and not land.Museum:isDonated(item)
end

-- rolls: how often the game picks a fish at most. enough(fish): stop at that one. by(fish): keep the one with the most.
-- The price is about the most it can add to what a throw is worth (tools/bait_odds.py), so it does not make money by itself.
-- The numbers are in the save: never change them
local KINDS = {
    { id = 6401, was = "bait_worm", res = "Worm", price = 1000, rolls = 6, colors = { { 1.7, 0.45, 0.75 }, { 1.3, 0.22, 0.45 } }, -- pink
        info = "Tiny fish leave it alone.", enough = function(fish) return sizeOf(fish) >= 3 end },
    { id = 6402, was = "bait_glow", res = "Glow", price = 1200, rolls = 1, time = NIGHT, colors = { { 0.25, 1, 2.2 }, { 0.08, 0.4, 1.9 } }, -- light blue
        info = "Night fish come, even at noon." },
    { id = 6403, was = "bait_whopper", res = "Whopper", price = 2000, rolls = 3, colors = { { 1.8, 0.03, 0.02 }, { 1, 0.01, 0.01 } }, -- red
        info = "Calls in the bigger shadows.", by = sizeOf },
    { id = 6404, was = "bait_museum", res = "Museum", price = 2000, rolls = 8, colors = { { 0.03, 0.85, 0.12 }, { 0.01, 0.45, 0.05 } }, -- green
        info = "For fish Blathers doesn't have.", enough = isNew },
    { id = 6405, was = "bait_golden", res = "Golden", price = 3000, rolls = 3, colors = { { 1.9, 1.1, 0.06 }, { 1.5, 0.7, 0.03 } }, -- gold
        info = "Worth more bells, most days.", by = priceOf },
}

local byId = {}
for _, kind in KINDS do
    byId[kind.id] = kind
end

function bait.about(id)
    return byId[id]
end

-- Those the game knows: none without this mod's tables
function bait.ids()
    local out = {}
    for _, kind in KINDS do
        if acnh.item(kind.id) then
            table.insert(out, kind.id)
        end
    end
    return out
end

-- ---- their pictures in the pockets ---------------------------------------------------------------------------------

-- The game loads no more rows of that table than it has itself, and ours would be past the end. But it reads the row's
-- name right after it asks which row: so the Fish Bait's says ours for as long as it is one of ours
local FISH_BAIT, isOurs = 97, false -- its row
acnh.types.ItemAccessor.menuIcon:after(function(accessor, row)
    if row ~= FISH_BAIT then
        return
    end
    local kind = byId[accessor.item.UniqueID]
    if kind or isOurs then
        tables.ItemMenuIcon[FISH_BAIT].ResName = if kind then "FishBaitMarlo" .. kind.res else "FishBait"
        isOurs = kind ~= nil
    end
end)

-- ---- their bags on the ground ------------------------------------------------------------------------------------

-- As the island loads, the game loads the model of every thing that can lie there, by name, and takes no new rows in that
-- table. So ours are loaded right after the Fish Bait's, and whoever asks which model lies there for one of ours is told ours
local LOAD_MODEL, MODEL_NAME, BAG = 0x657850, 0x1138b20, "UnitIconFishBait"
local OUR_BAG = "UnitIconMarlo%dBt" -- 1 to 5
local bags = nil -- our names as the game's strings, once their models are loaded
local ROOM = 64

local function gameText(text)
    local at = mem.alloc(0x18 + ROOM)
    mem.write("u64", at, acnh.address("sead::FixedSafeString<64>::vtable"))
    mem.write("u64", at + 8, at + 0x18)
    mem.write("u32", at + 16, ROOM)
    for i = 1, #text do
        mem.write("u8", at + 0x18 + i - 1, string.byte(text, i))
    end
    return at
end

game.hook(game.base + LOAD_MODEL, "v(ppu)", function(original, models, name, how)
    original(models, name, how)
    if mem.string(mem.read("u64", name + 8), 64) == BAG then
        if not bags then
            bags = {}
            for _, kind in KINDS do
                bags[kind.id] = gameText(string.format(OUR_BAG, kind.id - 6400))
            end
        end
        for _, kind in KINDS do
            original(models, bags[kind.id], how)
        end
    end
end)
game.hook(game.base + MODEL_NAME, "b(ppupu)", function(original, name, item, how, count, flag)
    local found = original(name, item, how, count, flag)
    local kind = byId[mem.read("u16", item)]
    if kind and found and bags then
        local text, room = mem.read("u64", name + 8), mem.read("u32", name + 16)
        local ours = string.format(OUR_BAG, kind.id - 6400)
        if #ours < room and mem.string(text, room) == BAG then
            for at = 1, #ours do
                mem.write("u8", text + at - 1, string.byte(ours, at))
            end
            mem.write("u8", text + #ours, 0)
        end
    end
    return found
end)

-- ---- a throw -------------------------------------------------------------------------------------------------------

local LATELY = 5 -- frames: the bait leaves the pockets as the throw starts
local frame, isThrowing = 0, false
local had = nil -- how many of each bait were in the pockets a frame ago, while the menu is open
local gone, goneAt = nil, -LATELY -- the kind one was taken of last, and when
local thrown = nil -- the kind that is being thrown

local function counts()
    local now = {}
    local me = acnh.me()
    for _, slot in if me then me:pockets() else {} do
        local id = slot.UniqueID
        if byId[id] then
            now[id] = (now[id] or 0) + slot:accessor():quantity()
        end
    end
    return now
end

local function look()
    local player = acnh.player()
    local state = if player then player:state() else nil
    local starts = state == "groundbaitDemo" and not isThrowing
    if state == "menuWait" or starts then
        local now = counts()
        for id, count in had or {} do
            if (now[id] or 0) < count then
                gone, goneAt = byId[id], frame
            end
        end
        had = now
    else
        had = nil
    end
    isThrowing = state == "groundbaitDemo"
    if starts then
        thrown = if frame - goneAt <= LATELY then gone else nil
        gone = nil
        crumbs.paint(thrown and thrown.colors)
    elseif not isThrowing then
        thrown = nil
    end
end

-- The two functions that pick the fish of a thrown bait, one for rivers and ponds and one for the sea. The game also asks
-- them at other times, but seen during a throw: only for that throw, half a second after it starts.
-- bool(params, u32* fish, rows, u32* month, u32* time, u8* waters, u32 flag)
for _, address in { 0x12f7d50, 0x12fa7e0 } do
    game.hook(game.base + address, "b(ppppppu)", function(original, params, fish, rows, month, time, waters, flag)
        local kind = thrown
        if not kind then
            return original(params, fish, rows, month, time, waters, flag)
        end
        if kind.time then
            mem.write("u32", time, kind.time)
        end
        if not original(params, fish, rows, month, time, waters, flag) then
            return false
        end
        local best = mem.read("u32", fish)
        for _ = 2, kind.rolls do
            if kind.enough and kind.enough(best) then
                break
            end
            if not original(params, fish, rows, month, time, waters, flag) then
                break
            end
            local other = mem.read("u32", fish)
            if not kind.by or kind.by(other) > kind.by(best) then
                best = other
            end
        end
        mem.write("u32", fish, best)
        return true
    end)
end

-- ---- what was bought before version 1.1 -----------------------------------------------------------------------------

-- Then they were only counted, in game.data: { [player] = { count = { [was] = n } } }, before 1.0 in one for all players
local EVERY, waits = 60, 0

local function handOver()
    local me, data = acnh.me(), game.data
    if data.bait then
        data.baits = data.baits or {}
        data.baits[tostring(me.index)] = data.baits[tostring(me.index)] or { count = data.bait }
        data.bait, data.baitPicked = nil, nil
    end
    local all = data.baits
    local mine = all and all[tostring(me.index)]
    if not mine then
        return
    end
    local given, left = 0, 0
    for _, kind in KINDS do
        local count = mine.count[kind.was] or 0
        if count > 0 then
            local fit = if acnh.item(kind.id) then me:give(kind.id, count) else 0
            given += fit
            left += count - fit
            mine.count[kind.was] = count - fit
        end
    end
    if left == 0 then
        all[tostring(me.index)] = nil
        data.baits = if next(all) then all else nil
    end
    if given > 0 then
        screen.toast(if left == 0 then "Marlo: No more Bait Box, bud. Your special bait's in your pockets now!"
            else "Marlo: Your special bait's in your pockets now. Make some room for the rest, bud!", 6)
    end
end

game.onFrame(function()
    frame += 1
    look()
    if game.data.baits or game.data.bait then
        local player = acnh.stage() == "MainField" and acnh.me() and acnh.player()
        waits = if player and player:state() == "wait" then waits + 1 else 0
        if waits >= EVERY then
            waits = -EVERY * 30
            handOver()
        end
    end
end)

return bait
