-- Marlo does not move in: he takes no villager's place. He writes, you set his shop down with his kit (building.luau),
-- and he is in it. This is what the rest of the mod asks about it.
local ui = require("@acnh/ui")
local building = require("./building")

local movein = {}

-- Whether his shop stands
function movein.hasHouse()
    return building.entry() ~= nil
end

function movein.place()
    local x, z = building.entry()
    return x and vector.create(x * 5, 0, z * 5 + 20)
end

local frame, known, at = 0, -30, nil
game.onFrame(function()
    frame += 1
end)

ui.onMap(function(corner)
    if frame - known >= 30 then
        known, at = frame, movein.place()
    end
    return at and { { position = at, texture = ui.texture("Layout_MarloAppShop"), size = if corner then 28 else 44 } } or {}
end)

return movein
