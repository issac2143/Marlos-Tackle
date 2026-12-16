-- Marlo's own rods: new items of this mod. Each helps while it is in your hands.
-- Only fish the game could have sent come: where luck helps, the game picks twice and the dearer fish stays.
local acnh = require("@acnh")
local tables = require("@acnh/tables")
local types = acnh.types

local rods = { isOn = function() return true end } -- main.luau puts its setting here

local MARLO, KOI, SHARK, MOON, LIGHT, OCTOPUS = 14987, 14988, 14989, 14990, 14991, 14992
local PATIENCE = 1.6 -- of the time to press A once a fish bites
local REEL = 0.5 -- of the time a hooked fish fights

rods.PRIZE = LIGHT -- of Marlo's five rare fish (quests.luau): it does what all the others do
rods.ids = { MARLO, KOI, SHARK, MOON, LIGHT, OCTOPUS }
rods.info = {
    [MARLO] = "More time to react to a bite.",
    [KOI] = "Better fish in rivers and ponds.",
    [SHARK] = "Reels fish in twice as fast.",
    [MOON] = "Better fish after dark.",
    [LIGHT] = "My best one. It knows every trick.",
    [OCTOPUS] = "No tricks. Just cute.",
}

-- Their pictures in the pockets: the same way as the baits' (bait.luau), in the row of the ordinary rod
local ROD_ROW, isOurs = 20, false
local PICTURES = { [MARLO] = "Marlo", [KOI] = "Koi", [SHARK] = "Shark", [MOON] = "Moon", [LIGHT] = "Light", [OCTOPUS] = "Octo" }
types.ItemAccessor.menuIcon:after(function(accessor, row)
    if row ~= ROD_ROW then
        return
    end
    local name = PICTURES[accessor.item.UniqueID]
    if name or isOurs then
        tables.ItemMenuIcon[ROD_ROW].ResName = if name then "ToolFishingrod" .. name else "Fishingrod"
        isOurs = name ~= nil
    end
end)

-- The number of what this player holds, nil when it has none or perks are off
local function inHand()
    local me = acnh.me()
    return me and me.save.LookPack.Look.OutfitWithTool.ToolPack.Tool.ItemName
end

local function held()
    local item = rods.isOn() and inHand()
    return item and item:resolvedId() or nil
end

-- They never break: the game counts a tool's uses in the upper half of its FreeParam and breaks these at about 90.
-- It goes back to none at each bite, with the perks off too
local function mend()
    local item = inHand()
    if item and PICTURES[item:resolvedId()] and item.FreeParam.value >= 0x10000 then
        item.FreeParam.value %= 0x10000
    end
end

local function isDark()
    local clock = types.GameClock.instance()
    local hour = clock and clock.now.hour
    return hour ~= nil and (hour >= 19 or hour < 5)
end

-- What a fish is worth, nil for what is none: the game also sends other things
local function worth(id)
    local item = acnh.item(id)
    local row = item and item:kind() == "Fish" and tables.ItemParam:find("UniqueID", id)
    return row and row.Price or nil
end

-- The two functions that pick the shadows that come by themselves (those of a thrown bait have their own, see bait.luau):
-- bool(params, u32* fish, bool flag). They keep nothing from one time to the next, so asking twice is harmless
for address, lucky in { [0x12f6010] = KOI, [0x12f8a90] = LIGHT } do -- rivers and ponds, the sea
    game.hook(game.base + address, "b(ppu)", function(original, params, fish, flag)
        if not original(params, fish, flag) then
            return false
        end
        local rod = held()
        if rod ~= lucky and rod ~= LIGHT and not (rod == MOON and isDark()) then
            return true
        end
        local first = mem.read("u32", fish)
        local price = worth(first)
        if price and not (original(params, fish, flag) and (worth(mem.read("u32", fish)) or 0) > price) then
            mem.write("u32", fish, first)
        end
        return true
    end)
end

-- Whether this player is the one fishing. With others around, their fish are theirs
local function isFishing()
    local player = acnh.player()
    return player ~= nil and string.sub(tostring(player:state()), 1, 3) == "rod"
end

types.FishActionFieldActor.enterHit:after(function(action)
    if not isFishing() then
        return
    end
    mend()
    if held() == MARLO or held() == LIGHT then
        action.biteLeft *= PATIENCE -- frames, counted down from biteWindow
    end
end)

types.FishActionFieldActor.enterCaptured:after(function(action)
    if isFishing() and (held() == SHARK or held() == LIGHT) then
        action.reelFrames *= REEL -- the game's own length of the fight, by the fish
    end
end)

return rods
