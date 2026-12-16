-- How good a customer each player is: by the fish brought to him (the day's fish and the five rare ones), not sold.
-- Each rank brings a letter with a gift (letter.luau sends it). Kept in game.data.quests by player, as quests.luau keeps it.
local acnh = require("@acnh")

local ranks = {}

ranks.LIST = {
    {
        name = "Regular",
        at = 3, gift = 6402, count = 5, -- glow bait
        says = "That's three fish you've brought me, bud. You're a regular now! Check your mail.", -- in his bubble when it happens
        header = "Hey, {name}!",
        body = "Three fish brought in! That makes\nyou a regular 'round here, bud.\n\nHere's some glow bait. Try it\nafter dark, you'll see why.",
        footer = "Tight lines! Marlo",
    },
    {
        name = "Good bud",
        at = 10, gift = 6403, count = 5, -- whopper bait
        says = "That's ten fish you've brought me! You're a good bud, no doubt. Check your mail.", -- in his bubble when it happens
        header = "Hey, {name}!",
        body = "Ten fish now! You're a good bud,\nno two ways about it.\n\nHere's some whopper bait. The big\nones can't say no to it.",
        footer = "Your good bud, Marlo",
    },
    {
        name = "Best bud",
        at = 25, gift = 6405, count = 5, -- golden bait
        says = "Twenty-five fish! You're my best bud, plain and simple. Check your mail.", -- in his bubble when it happens
        header = "Dear {name},",
        body = "Twenty-five fish! Nobody's ever\nhelped me like you, bud. Best\nbud there is, plain and simple.\n\nMy golden bait. I don't give it\nto just anybody. Don't tell 'em.",
        footer = "Your best bud, Marlo",
    },
    { -- the same rank, a second letter: his big-catch photo (item 6406, tools/make_best.py), from nowhere else
        name = "Best bud", at = 25, gift = 6406, count = 1,
        header = "Hey, bud!",
        body = "Found this one in a drawer. Best\nfish I ever caught. Figured it\noughta hang at your place.\n\nDon't tell anyone I was smilin'.",
        footer = "Your best bud, Marlo",
    },
}

local function mine(me)
    local all = game.data.quests
    return all and all[tostring(me.index)]
end

-- How many fish this player has brought him
function ranks.brought(me)
    me = me or acnh.me()
    local data = me and mine(me)
    return if data then data.brought or 0 else 0
end

-- The player's rank: 0 for a new face, else the place in LIST
function ranks.of(me)
    local brought, rank = ranks.brought(me), 0
    for index, each in ranks.LIST do
        if brought >= each.at then
            rank = index
        end
    end
    return rank
end

-- One more fish brought (quests.luau calls it with the player's part). The new rank when it went up, else nil
function ranks.add(data)
    local before = data.brought or 0
    data.brought = before + 1
    for _, each in ranks.LIST do
        if before < each.at and data.brought >= each.at then
            return each
        end
    end
    return nil
end

return ranks
