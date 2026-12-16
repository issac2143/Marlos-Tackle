-- Marlo never asks to move away. Each new day the game may choose a villager who thinks of leaving; they go only if you
-- agree. When it chose him we forget it at once, as the game itself does when you ask a villager to stay.
local acnh = require("@acnh")
local marlo = require("./who").marlo
local types = acnh.types

local CAMPER_WANTS = "CampRandomSelectMoveOutNpc" -- whose place a camper asks for on a full island: 0 nobody, else number + 1
local TRIES = 30

local stay = { isOn = function() return true end } -- main.luau puts its setting here

local function isMarlo(index)
    return marlo() == index
end

local function forget()
    local land = stay.isOn() and acnh.land()
    local all = land and land.Npc.NpcVillager
    -- MoveOutFixedFlag: you already agreed, the game takes nothing back then, nor do we
    if all and all.MoveOutVillagerIndex >= 0 and all.MoveOutFixedFlag == 0 and isMarlo(all.MoveOutVillagerIndex) then
        all.MoveOutVillagerIndex = -1
        print("Marlo thought of moving away: not today")
    end
end

types.DayChange.apply:after(forget)
game.onFrame(forget)

-- A camper asks for a villager's place: the game draws again until it is not his. If you pick him yourself from the
-- list, that is your choice and stays
acnh.actions.SelectMoveOutNpcRandom.run:replace(function(original, action, place)
    local before = acnh.flag(CAMPER_WANTS)
    original(action, place)
    if not stay.isOn() or before > 0 then
        return
    end
    for _ = 1, TRIES do
        local wanted = acnh.flag(CAMPER_WANTS)
        if wanted == 0 or not isMarlo(wanted - 1) then
            return
        end
        acnh.setFlag(CAMPER_WANTS, 0) -- it only draws when there is none
        original(action, place)
    end
end)

return stay
