-- Which of the ten villagers is Marlo, read straight from the island's data.
-- Never with acnh.villagers() in something that runs by itself: the game locks the island while it loads a new day, then
-- waits for our hooks, while we would wait for the island: it hangs on the loading screen (seen 2026-12-13).
local acnh = require("@acnh")

local SPECIES, NUMBER = 1, 16 -- bea16: bears are the second species
local PLACES, NOBODY = 10, 0x23 -- a species number from here on: an empty place

local who = { SPECIES = SPECIES, NUMBER = NUMBER }

-- His place, nil while he does not live here, and how many villagers there are
function who.marlo()
    local land = acnh.land()
    if not land then
        return nil, 0
    end
    local all, size = land.Npc.NpcVillager._address, acnh.types.SaveAnimal.size
    local his, count = nil, 0
    for index = 0, PLACES - 1 do
        local species = mem.read("u8", all + index * size)
        if species < NOBODY then
            count += 1
            if species == SPECIES and mem.read("u8", all + index * size + 1) == NUMBER then
                his = index
            end
        end
    end
    return his, count
end

-- Whether this is the player's own island: what belongs to the island is never changed on a visit
function who.isHome()
    local land, me = acnh.land(), acnh.me()
    return land ~= nil and me ~= nil and me.save.PlayerId.LandId.Id == land.LandId.Id
end

return who
