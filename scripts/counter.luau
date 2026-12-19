-- At home Marlo stands behind his counter, whatever the hour: no walks through the room, no sitting, no naps. Press A at the
-- counter or beside him, and he asks at once what you want: no talk of the game's before it.
-- At home villagers are at "cBlockWander" most of the time. For him we make that "cWait", as shopkeepers have it. Read and tried in the game 2026-12-13 (3.0.3); CLAUDE.md has the details.
local acnh = require("@acnh")
local hours = require("./hours")
local who = require("./who")
local marlo = who.marlo
local types = acnh.types

local ID = "^bea16/AIC:Indoor"
-- Where he minds the shop: his spot and where customers stand. In his house the room's floor is x and z 130 to 190, the counter
-- x 150 to 180, z 150 to 160. His own shop building is a copy of Lottie's office (stage name WherearenOffice): the long counter at
-- x 140 to 180, z 150 to 158 (tools/make_marlo_room.py). Lottie's real office never has him in it, so there it stays the game's.
local PLACES = {
    { stage = "^NpcHouse", isHome = true, spot = vector.create(165, 0, 145), front = { left = 153, right = 187, back = 160, front = 176 } },
    { stage = "^WherearenOffice", spot = vector.create(165, 0, 145), front = { left = 153, right = 187, back = 160, front = 176 } },
}
local BESIDE, SLACK = 17, 1.5 -- how near to him A counts too, how far he may be off his spot
local PUT = 0x1d39778 -- (NpcActor, position, angle: 0 faces the front, ?): as ActionNpcSetPos does it
local ACTOR, TEXT = 0x48, 0x20 -- of a TalkEvent: whose it is; of an EventParam
local STATES = {} -- what he does alone; parties, sickness and greetings stay the game's
for name in string.gmatch("BlockWander BlockWanderWait Wander MoveSpot SpotWait Observe StandSleep Doze WorkMotion CleaningIndoor "
    .. "Watering WateringOnetime OperateSwitch PlayMusic SingSong RhythmSound DIY ReturnDIYPos Cooking HarvestCooking", "%a+") do
    STATES["c" .. name] = true
end
local WAIT = "cWait"
local MIND, ASK = 0x3b8, 0x7910 -- of an NpcActor: its behaviour; of that: what is asked of it
local MACHINE = 0x10 -- of ASK
local STATE, COUNT, NAMES = 0x8, 0x1c, 0x40 -- of MACHINE
local HOME = 1

local counter = { isOn = function() return true end, onAsk = function() end, hasRadio = function() return true end } -- main.luau puts its own here

local around = acnh.watch("NpcActor", function(npc)
    return if string.find(npc.name:text(), ID) then npc else nil
end)

-- The place he minds the shop in, if the player is in one with him
local function place()
    local stage = acnh.stage()
    for _, at in PLACES do
        if string.find(stage, at.stage) then
            if at.isHome and (hours.place or HOME) ~= HOME then
                return nil
            end
            return if at.isHome or around()[1] ~= nil then at else nil
        end
    end
    return nil
end

local function isShop()
    return counter.isOn() and place() ~= nil
end

local function isHis(action)
    local actor = mem.read("u64", action.event._address + ACTOR)
    return actor ~= 0 and string.find(types.ActorBase(actor).name:text(), ID) ~= nil
end

-- A text of the game's: its place is 8 after the start
local function textAt(address)
    local at, letters = mem.read("u64", address + 8), {}
    for i = 0, 40 do
        local letter = mem.read("u8", at + i)
        if letter == 0 then
            break
        end
        letters[i + 1] = string.char(letter)
    end
    return table.concat(letters)
end

-- What he is at: the steps of his behaviour have names. Puts him at "cWait"
local numbers -- the game's number of each of STATES and of WAIT, while it runs always the same
local function makeWait(npc)
    local ask = mem.read("u64", npc._address + MIND) + ASK
    local machine = mem.read("u64", ask + MACHINE)
    if machine == 0 then
        return
    end
    if not numbers then
        local found, names = { alone = {} }, mem.read("u64", machine + NAMES)
        for i = 0, mem.read("s32", machine + COUNT) - 1 do
            local name = textAt(names + 16 * i)
            if name == WAIT then
                found.wait = i
            elseif STATES[name] then
                found.alone[i] = true
            end
        end
        numbers = found
    end
    if numbers.wait and numbers.alone[mem.read("s32", machine + STATE)] then
        types.StateMachine(machine):changeState(numbers.wait)
    end
end

-- What makes them sit down, look at the fish and the like: the game's script turns it on, for him it stays off
acnh.actions.SetIsStartNeedActivity.run:replace(function(original, action, ...)
    if isShop() and isHis(action) and action:get("UpdateRequest") ~= "cOff" then
        local at = action.params[0]._address + TEXT -- its only one
        local old = mem.read("u64", at)
        action:set("UpdateRequest", "cOff")
        original(action, ...)
        mem.write("u64", at, old) -- the script is everyone's
    else
        original(action, ...)
    end
end)

local function away(a, b)
    return math.sqrt((a.x - b.x) ^ 2 + (a.z - b.z) ^ 2)
end

local him, at -- while he is there: him, and the place
local isAsking = false
local seen = 0 -- frames he has been there

-- Whether the player is in the shop with him
function counter.isMinded()
    return place() ~= nil and around()[1] ~= nil
end

game.onFrame(function()
    at = if counter.isOn() then place() else nil
    him = if at then around()[1] else nil
    if not him then
        isAsking = false
        seen = 0
        return
    end
    local spot = at.spot
    -- In his shop he came out facing the wall (seen 2026-12-18): turn him to the room as he shows up, again as the game settles him
    seen += 1
    local isTurn = not at.isHome and (seen == 1 or seen == 20 or seen == 60)
    if isTurn or away(him.body.position, spot) > SLACK then
        local to, angle = mem.temp(12), mem.temp(4)
        mem.write("f32", to, spot.x)
        mem.write("f32", to + 4, spot.y)
        mem.write("f32", to + 8, spot.z)
        mem.write("s32", angle, 0)
        game.call(game.base + PUT, "v(pppb)", him._address, to, angle, false)
    end
    makeWait(him)
    if isAsking then
        isAsking = false
        counter.onAsk()
    end
end)

-- A at the counter is for him: the game does not get it, or the player would also ring the register
types.PlayerInput.update:after(function(input)
    local player = input.player
    if not him or not player or not input.pressed.act then
        return
    end
    local state, by, front = tostring(player:state()), player.body.position, at.front
    if state ~= "wait" and state ~= "move" and state ~= "turn" then
        return
    end
    local isAtCounter = by.x > front.left and by.x < front.right and by.z >= front.back and by.z < front.front
    if isAtCounter or away(by, at.spot) < BESIDE then
        mem.write("u64", input.pressed._address, 0)
        isAsking = true
    end
end)

-- The island keeps a copy of his room from the day the house was built, and the game lets a villager move his things about
-- (seen: the cooler pushed to the front, on a new day). So before anyone goes in, everything is put where the plan has it:
-- the rows of tools/shop_room.py, { item, color, x, z, turn, layer }. What the plan does not know stays as it is
local PLAN = {
    { 14994, 0, 26, 26, 0, 0 }, { 14994, 0, 28, 26, 0, 0 }, { 3587, 0, 30, 26, 0, 0 }, { 3587, 0, 32, 26, 0, 0 },
    { 14994, 0, 34, 26, 0, 0 }, { 14994, 0, 36, 26, 0, 0 }, { 14995, 0, 30, 30, 0, 0 }, { 12768, 5, 34, 30, 0, 0 },
    { 12713, 2, 34, 30, 2, 1 }, { 1266, 0, 26, 30, 0, 0 }, { 787, 0, 26, 30, 0, 1 }, { 14994, 0, 26, 28, 1, 0 },
    { 7838, 0, 26, 32, 1, 0 }, { 14994, 0, 36, 30, 3, 0 }, { 2250, 0, 36, 32, 3, 0 }, { 13210, 2, 36, 36, 3, 0 },
    { 14997, 0, 30, 24, 0, 2 }, { 11127, 0, 27, 24, 0, 2 }, { 12486, 0, 35, 24, 0, 2 }, { 14996, 0, 27, 24, 1, 3 },
    { 14996, 0, 32, 24, 1, 3 }, { 11128, 0, 33, 24, 3, 5 }, { 14996, 0, 28, 24, 3, 5 }, { 7361, 0, 29, 32, 0, 6 },
}
local COUNTER, BARREL, RADIO, NOTHING = 14995, 1266, 787, 0xfffe -- ours, FtrPirateBarrel, FtrRadicase (a tape deck: the portable radio plays no songs)
local THINGS, THING, PLOTS = 36, 12, 10
local TURN, COLOR, UNIT_X, UNIT_Z, DIRECTION, LAYER = 2, 4, 8, 9, 10, 11 -- the turn is there twice, the game keeps both
local FLOOR, OLD_FLOOR, NEW_FLOOR = 0x12880 + 0x10, 5019, 13484 -- of SaveAnimal, RoomFloorWall.FloorItem; light boards, old boards
local frame = 0

local isOurs = {}
for _, thing in PLAN do
    isOurs[thing[1]] = true
end

local function isAt(at, thing)
    return mem.read("u16", at) == thing[1] and mem.read("u8", at + COLOR) == thing[2] and mem.read("u8", at + UNIT_X) == thing[3]
        and mem.read("u8", at + UNIT_Z) == thing[4] and mem.read("u8", at + DIRECTION) == thing[5] and mem.read("u8", at + TURN) == thing[5]
        and mem.read("u8", at + LAYER) == thing[6]
end

local function put(at, item, color, x, z, turn, layer)
    mem.write("u32", at, item + turn * 65536)
    mem.write("u32", at + COLOR, color)
    mem.write("u8", at + UNIT_X, x)
    mem.write("u8", at + UNIT_Z, z)
    mem.write("u8", at + DIRECTION, turn)
    mem.write("u8", at + LAYER, layer)
end

local function tidy(list)
    local left, hasCounter = {}, false -- the slots that are not as planned
    local wanted = {}
    for _, thing in PLAN do
        if counter.hasRadio() or thing[1] ~= BARREL and thing[1] ~= RADIO then
            table.insert(wanted, thing)
        end
    end
    for at = list, list + (THINGS - 1) * THING, THING do
        local isRight = false
        for i, thing in wanted do
            if isAt(at, thing) then
                table.remove(wanted, i)
                isRight = true
                break
            end
        end
        local id = mem.read("u16", at)
        hasCounter = hasCounter or id == COUNTER
        if not isRight and (id == NOTHING or isOurs[id]) then
            table.insert(left, at)
        end
    end
    if not hasCounter or #left < #wanted then
        return -- not his shop, or too full
    end
    local isMoved = #wanted > 0
    for i, at in left do
        local thing = wanted[i]
        if thing then
            put(at, thing[1], thing[2], thing[3], thing[4], thing[5], thing[6])
        elseif mem.read("u16", at) ~= NOTHING then
            put(at, NOTHING, 0, 255, 255, 0, 0)
            isMoved = true
        end
    end
    if isMoved then
        print("Marlo's things are where they belong")
    end
end

function counter.arrange()
    local land, index = acnh.land(), marlo()
    if not land or not index then
        return
    end
    local floor = land.Npc.NpcVillager._address + index * acnh.types.SaveAnimal.size + FLOOR
    if mem.read("u16", floor) == OLD_FLOOR then
        mem.write("u16", floor, NEW_FLOOR)
        print("Marlo has a new floor")
    end
    for plot = 0, PLOTS - 1 do
        local house = land.NpcHouseList.HouseList[plot]
        if house.NpcList[0] == index then
            tidy(house.FtrList._address)
        end
    end
end

-- A radio is off when a room is made. His is on when the player comes in; who turns it off has it quiet until the next time.
-- As the game's scripts switch furniture (ActionFtrChangeSwitch, 9e1834)
local ITEM, ACTION, SWITCH, SETTLED = 0x288, 0xa88, 0x1a8, 10 -- which item it is (furniture has no name); what it does; its function for on and off; frames it has been there
local radios = acnh.watch("FtrActor", function(thing)
    return if mem.read("u16", thing._address + ITEM) == RADIO then thing else nil
end)
local there = 0

game.onFrame(function()
    local radio = if counter.hasRadio() and counter.isMinded() then radios()[1] else nil
    there = if radio then there + 1 else 0
    if there == SETTLED then
        local action = mem.read("u64", radio._address + ACTION)
        if action ~= 0 and acnh.is(action, "FtrActionAudio") then
            game.call(mem.read("u64", mem.read("u64", action) + SWITCH), "v(pb)", action, true)
            print("Marlo's radio is on")
        else
            print("Marlo's radio has no switch")
        end
    end
end)

-- His shirt: villagers change what they wear (seen 2026-12-18: a striped one over his green pocket tee). What he "usually" wears and
-- the shirt of his stock go back to his own, so the next time he is made (going in his shop) it is green again
local SHIRT, USUALLY, WEARS = 8355, 0x13214, 0x125ec -- the green pocket tee; of SaveAnimal: the SaveItemName of what he usually wears
game.onFrame(function()
    frame += 1
    if frame % 60 == 0 and acnh.stage() == "MainField" and who.isHome() then
        counter.arrange()
    end
    if frame % 30 == 7 and acnh.stage() == "MainField" then
        local land, index = acnh.land(), marlo()
        if land and index then
            local animal = land.Npc.NpcVillager._address + index * acnh.types.SaveAnimal.size
            local usually = mem.read("u16", animal + USUALLY)
            if usually ~= SHIRT then
                print("Marlo's shirt was " .. usually .. ", back to " .. SHIRT)
                mem.write("u16", animal + USUALLY, SHIRT)
            end
            local wears = mem.read("u16", animal + WEARS)   -- TopsData.ItemName: what he has on right now
            if wears ~= SHIRT then
                print("Marlo wears " .. wears .. ", back to " .. SHIRT)
                mem.write("u16", animal + WEARS, SHIRT)
            end
        end
    end
end)

return counter
