-- Marlo's shop on the island without inviting him: he hands over the game's own housing kit, you choose the place, and
-- that plot is his. The next morning at 5 he is there with his house. Only while one of the ten places is free, and only
-- once Resident Services is a building: before that the story counts plots and villagers itself.
-- All of it is done by the game's own functions. Read in the program (3.0.3), CLAUDE.md has the details.
local acnh = require("@acnh")
local screen = require("@acnh/screen")
local ui = require("@acnh/ui")
local who = require("./who")
local types = acnh.types

local SPECIES, NUMBER, marlo = who.SPECIES, who.NUMBER, who.marlo
local KIT = 3349 -- NnpcNewHousingkit: a plot for a new villager
local PLOTS, PLACES = 10, 10
local FIRST_PLOT = 9 -- the first of the ten villagers' houses in StructureInfoParam
local CELL = 5 -- the island's half spaces

local IS_FOR_SALE, PICK_PLOT = 0x25644b0, 0x26e81c0
local NEW_VILLAGER, MOVE_IN = 0x258c7a0, 0x26e9ff0
local HOUSES_DAY, ARRIVE = 0x26d12b0, 0x26e9bf0 -- each new day: all ten houses; a villager in the queue moves in
local HAS_MOVED_IN = 0x1267c + 5 * 2 -- in SaveAnimal: the villager flag MoveInCompletion
local NUMBERS, KNOWN = 0x52e6e93, 0x52e6eb8 -- of each species: the last number, and a bit for each one there is
local MOVED_IN, INVITED = 2, 1 -- how he came: what MOVE_IN itself writes

local FREE = 300 -- frames on the island with nothing going on before he asks
local AGAIN = 1800 -- a minute, when the pockets were full
local AFTER_KIT = 60 -- the same, before the new plot is made his
local EVERY = 30
local DAYS = 3 -- after a "Not now" he does not ask again for so many days
local OFFICE = "BuiltTownOffice" -- the island's flag: Resident Services is a building

local movein = { isOn = function() return true end, today = function() return 0 end } -- main.luau puts its setting and its day here

-- Whether the game has read this mod's tables: without them it has no such villager, and nothing may be made of him
local function isKnown()
    return mem.read("u8", game.base + NUMBERS + SPECIES) >= NUMBER
        and bit32.btest(mem.read("u32", game.base + KNOWN + SPECIES * 4), bit32.lshift(1, NUMBER))
end

-- The plots for sale, a letter each: "0110000000"
local function forSale()
    local plots = ""
    for index = 0, PLOTS - 1 do
        plots ..= if game.call(game.base + IS_FOR_SALE, "b(i)", index) then "1" else "0"
    end
    return plots
end

local chosen -- the plot that is made his, only while MOVE_IN runs: the game would take any that is for sale
game.hook(game.base + PICK_PLOT, "i(pp)", function(original, villagers, count)
    local plot = original(villagers, count)
    return chosen or plot
end)

local record -- of a villager, as the save has them

local function moveIn(plot)
    local all = acnh.land().Npc.NpcVillager
    record = record or mem.alloc(types.SaveAnimal.size)
    local id = mem.temp(4)
    mem.write("u8", id, SPECIES)
    mem.write("u8", id + 1, NUMBER)
    game.call(game.base + NEW_VILLAGER, "v(ppuu)", record, id, MOVED_IN, INVITED)
    chosen = plot
    local ok, done = pcall(game.call, game.base + MOVE_IN, "b(pp)", all._address, record)
    chosen = nil
    local index = marlo()
    print(`Marlo moves in: plot {plot}, {if ok then `the game says {done}` else done}, he is villager {index}`)
    return index ~= nil
end

-- ---- his house, should the mod have been off -----------------------------------------------------------------------
-- An island that loads without this mod has a villager it does not know: the game empties his house and puts the plot up for
-- sale (seen: state, wall, roof, door and who lives there; his furniture stays). He himself stays in the list, without a
-- home. So we remember his house, and give it back as the island loads, before the houses are put up.
local STATE, EMPTY, LIVED_IN = 4, 0, 2 -- of a house: where its state is, and what it can be
local LOOKS = { "WallUniqueID", "RoofUniqueID", "DoorUniqueID" }
local OURS = { 140, 103, 177 } -- as the shop is built
local NO_SPECIES = 0x23 -- an empty place among the ten

local function houseOf(land, index)
    for plot = 0, PLOTS - 1 do
        local house = land.NpcHouseList.HouseList[plot]
        if house.NpcList[0] == index then
            return plot, house
        end
    end
    return nil
end

local function remember()
    local index = marlo()
    if not index then
        return
    end
    local plot, house = houseOf(acnh.land(), index)
    if plot and mem.read("u8", house._address + STATE) == LIVED_IN then
        local kept = { plot = plot, looks = {} }
        for i, name in LOOKS do
            kept.looks[i] = house[name]
        end
        game.data.house = kept
    end
end

-- The plot that was his, if nobody has it now. An older version of this mod remembered nothing: the house still has what was ordered for it
local function lostHouse(land)
    local kept = game.data.house
    for plot = 0, PLOTS - 1 do
        local house = land.NpcHouseList.HouseList[plot]
        if mem.read("u8", house._address + STATE) == EMPTY and house.NpcList[0] < 0 then
            if kept and kept.plot == plot then
                return house, kept.looks
            elseif not kept and house.OrderWallUniqueID == OURS[1] and house.OrderRoofUniqueID == OURS[2] and house.OrderDoorUniqueID == OURS[3] then
                return house, OURS
            end
        end
    end
    return nil
end

local function giveBack(land)
    local index = marlo()
    if not index or houseOf(land, index) then
        return
    end
    local house, looks = lostHouse(land)
    if house then
        for i, name in LOOKS do
            house[name] = looks[i]
        end
        house.NpcList[0] = index
        mem.write("u8", house._address + STATE, LIVED_IN)
        print("Marlo has his house back")
    else
        -- Somebody else lives there by now: he leaves the list, and asks for a new spot
        mem.write("u8", land.Npc.NpcVillager._address + index * types.SaveAnimal.size, NO_SPECIES)
        game.data.house = nil
        print("Marlo's plot is taken: he will ask for a new one")
    end
end

-- A sold plot gets its house on the new day its villager "moves in". The game's own queue for that does not reach Marlo
-- on every island (seen: sold for days), so he moves in right before the houses are looked at, where the game needs it
game.hook(game.base + HOUSES_DAY, "v(pp)", function(original, houses, change)
    local land = acnh.land()
    if land and isKnown() then
        giveBack(land)
    end
    local index = marlo()
    if land and index and mem.read("s32", change) >= 1 then
        local all = land.Npc.NpcVillager._address
        local him = all + index * types.SaveAnimal.size
        if mem.read("u16", him + HAS_MOVED_IN) == 0 then
            game.call(game.base + ARRIVE, "v(ppii)", all, him, index, 1) -- 1: since today
            print(`Marlo's house is built today, moved in: {mem.read("u16", him + HAS_MOVED_IN)}`)
        end
    end
    original(houses, change)
end)

local function hasKit()
    for _, slot in acnh.me():pockets() do
        if slot.UniqueID == KIT then
            return true
        end
    end
    return false
end

local frame, free = 0, 0 -- free: for how many the player has stood or walked about on the island
local asked = false -- once each time the game starts

local function ask()
    asked = true
    screen.confirm({
        text = "Marlo: Hey, bud! Room on your island for a tackle shop? I'll give ya a kit, you pick the spot.",
        yes = "Sure, Marlo!",
        no = "Not now",
    }, function(yes)
        if not yes then
            game.data.askAgain = movein.today() + DAYS
            screen.toast("Marlo: No rush, bud. I'll ask again in a few days.")
            return
        end
        game.data.askAgain = nil
        local before = forSale()
        if acnh.me():give(KIT, 1) == 0 then
            asked, free = false, -AGAIN
            screen.toast("Marlo: Your pockets are full, bud! Make some room.")
            return
        end
        game.data.plotsBefore = before
        print(`Marlo's kit given, plots for sale before: {before}`)
        screen.toast("Marlo: Kit's in your pockets. Set it down where you want my shop!", 6)
    end)
end

-- He may take a plot once it is there and nothing is going on any more
local function takePlot()
    local before, now = game.data.plotsBefore, forSale()
    for index = 0, PLOTS - 1 do
        if string.sub(now, index + 1, index + 1) == "1" and string.sub(before, index + 1, index + 1) == "0" then
            game.data.plotsBefore = nil -- one try: should it fail, the plot simply stays for sale
            if moveIn(index) then
                screen.toast("Marlo: Great spot! I'll be all set up tomorrow mornin', bud.", 6)
            else
                screen.toast("Marlo: Huh, couldn't get that plot. Somethin's off, bud.", 6)
            end
            return true
        end
    end
    return false
end

game.onFrame(function()
    frame += 1
    if frame % EVERY ~= 0 then
        return
    end
    if acnh.stage() == "MainField" and who.isHome() then
        remember()
    end
    local player = movein.isOn() and acnh.stage() == "MainField" and acnh.land() and acnh.me() and acnh.player()
    local state = player and string.lower(tostring(player:state()))
    if state ~= "wait" and state ~= "move" and state ~= "turn" then
        free = 0
        return
    end
    free += EVERY
    if free < AFTER_KIT or not game.data.plotsBefore and (asked or free < FREE) then
        return
    end
    local index, count = marlo()
    if index or count >= PLACES or not isKnown() or not who.isHome() then
        return
    end
    if game.data.plotsBefore and (takePlot() or hasKit()) then
        return
    end
    local later = game.data.askAgain
    local mayAsk = not later or movein.today() >= later or later - movein.today() > DAYS -- the clock was set back
    if not asked and free >= FREE and mayAsk and acnh.flag(OFFICE) ~= 0 then
        ask() -- also when the kit is gone and there is no plot
    end
end)

-- Whether his house stands and he lives in it
function movein.hasHouse()
    local land, index = acnh.land(), marlo()
    local _, house = nil, nil
    if land and index then
        _, house = houseOf(land, index)
    end
    return house ~= nil and mem.read("u8", house._address + STATE) == LIVED_IN
end

-- ---- his shop on the map --------------------------------------------------------------------------------------------

-- Where his house is, a vector, nil while he has none
function movein.place()
    local land, index = acnh.land(), marlo()
    local plot = land and index and houseOf(land, index)
    if not plot then
        return nil
    end
    local structures = land.MainField.MainFieldStructure.StructureList
    for at = 0, #structures - 1 do
        local structure = structures[at]
        if structure.StructureIndexUniqueID == FIRST_PLOT + plot then
            return vector.create(structure.BaseUnitX * CELL, 0, structure.BaseUnitZ * CELL)
        end
    end
    return nil
end

local known, at = -EVERY, nil

ui.onMap(function(corner)
    if frame - known >= EVERY then
        known, at = frame, movein.place()
    end
    return at and { { position = at, texture = ui.texture("Layout_MarloAppShop"), size = if corner then 28 else 44 } } or {}
end)

return movein
