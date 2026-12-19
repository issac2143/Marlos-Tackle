-- Marlo's Tackle: talk to Marlo to see his fishing shop. Buys your fish, sells bait, rods, nets and fishy furniture. The decor changes every day at 5 AM.
local acnh = require("@acnh")
local screen = require("@acnh/screen")
local bait = require("./bait")
local greetingFor = require("./greetings")
local hours = require("./hours")
local counter = require("./counter")
local look = require("./look")
local movein = require("./movein")
local building = require("./building")
local rods = require("./rods")
local quests = require("./quests")
local reminder = require("./reminder")
local sounds = require("./sounds")
local stay = require("./stay")
require("./letter")
local types = acnh.types

local settings = game.settings({
    { "prices", 1, min = 0.75, max = 3, step = 0.25, name = "Marlo's prices", info = "1 is the game's own price" },
    { "pays", 2, min = 1, max = 3, step = 0.25, name = "What Marlo pays for fish", info = "1 is what Nook's pays, 1.5 is C.J.'s" },
    { "bank", true, name = "Marlo takes your bank card", info = "Your savings at the ABD pay first, then the bells you carry" },
    { "perks", true, name = "Marlo's rods have perks", info = "Off: they only look nice" },
    { "reminds", true, name = "Marlo tells you when you catch his fish", info = "A short message for the fish of the day and his five rare ones" },
    { "stays", true, name = "Marlo never moves away", info = "Off: he may ask to leave, as any villager" },
    { "shopHours", true, name = "Marlo minds the shop until 10 PM", info = "Off: he goes out all day, from the next day on" },
    { "atCounter", true, name = "Marlo stays behind his counter", info = "Off: at home he walks around and talks as any villager" },
    { "shopSounds", true, name = "The shop sounds like water", info = "Drips, plops and splashes in Marlo's menus" },
    { "music", true, name = "Radio in Marlo's shop", info = "Plays a song of the sea. Off: it is gone the next time you come in" },
})

rods.isOn = function()
    return settings.perks
end
reminder.isOn = function()
    return settings.reminds
end
hours.isOn = function()
    return settings.shopHours
end
counter.isOn = function()
    return settings.atCounter
end
sounds.isOn = function()
    return settings.shopSounds
end
counter.hasRadio = function()
    return settings.music
end
sounds.isShop = counter.isMinded
building.hasRadio = function()
    return settings.music
end
stay.isOn = function()
    return settings.stays
end

-- ---- stock: UniqueIDs of ItemParam (tools/find_items.py lists them) ------------------------------------------------

local BAIT = 4549
local GEAR = {
    BAIT,
    8623, 8622, 8617, -- fishing vests: avocado, green, blue
    7478, -- fishing bag
    5479, -- rubber boots
    5265, -- sailor's hat
    8768, -- fish umbrella
    12981, 12986, -- wet suits
}
local RODS = {
    3084, 2377, 8471, 8472, 8473, -- rods: flimsy, plain, fish, colorful, outdoorsy
    2376, 5784, 8176, 8177, 8178, -- nets: flimsy, plain, star, colorful, outdoorsy
}
local DECOR = { -- some of these each day
    3064, 7838, -- cooler boxes
    3699, 12040, 12985, 12486, -- fish print, posters, wall decoration
    11127, 11128, 11182, -- mounted bass, marlin, butterfly fish
    683, 7238, 7868, 2335, -- ship in a bottle, anchor, surfboard, lighthouse
    13513, 13606, 3581, 12709, -- containers of fish, dried fish, carp on a board
    11283, 2592, 880, -- brine shrimp tank, buckets
    1432, 1430, 4081, 1620, -- lantern, campfire, camp bed, hammock
    4764, 4879, 5024, 5268, 5508, 7361, -- door plate, wallpapers, floors, rug
}
local DECOR_A_DAY = 8
local OFF = 0.8 -- of the day's special, the first of them
local OWN_PRICE = { [BAIT] = 400 } -- the game sells none

local BUYS = { Fish = true, DiveFish = true, ShellFish = true, ShellDrift = true } -- ItemKinds

local LINES = {
    "Fresh bait this mornin'. The trout won't know what hit 'em, bud.",
    "Take your time. Fish ain't goin' nowhere.",
    "I'd be out on the pier, but somebody's gotta mind the shop.",
    "Big shadow off the pier today. Just sayin'.",
    "Rainy days are the best days, bud.",
}

-- ---- items ---------------------------------------------------------------------------------------------------------

local frame = 0
game.onFrame(function()
    frame += 1
end)

-- Asked once a frame: texts and pictures ask each frame
local function perFrame(f)
    local at, value = -1, nil
    return function()
        if at ~= frame then
            at, value = frame, f()
        end
        return value
    end
end

local known = {} -- by UniqueID: { name, picture, price, kind, stacks }, false for none

local function about(id)
    if known[id] == nil then
        local item = acnh.item(id)
        local row = item and item:row()
        if row then
            local picture = item:picture()
            known[id] = {
                name = item:name(), picture = if picture ~= "" then picture else item:icon(), price = row.Price,
                kind = item:kind(), stacks = item:accessor():isStackable(),
                info = rods.info[id] or bait.about(id) and bait.about(id).info,
            }
        else
            print(`no item {id}`)
            known[id] = false
        end
    end
    return known[id] or nil
end

-- Which day it is, a new one from 5 AM
local function today()
    local clock = types.GameClock.instance()
    return if clock then (clock.time - 5 * 3600) // 86400 else 0
end

quests.today = today

local function decorOf(day)
    local pool, state = table.clone(DECOR), day % 2147483646 + 1
    for _ = 1, 3 do
        state = state * 48271 % 2147483647 -- days in a row start alike
    end
    for i = 1, DECOR_A_DAY do
        state = state * 48271 % 2147483647
        local j = i + state % (#pool - i + 1)
        pool[i], pool[j] = pool[j], pool[i]
    end
    return table.move(pool, 1, DECOR_A_DAY, 1, {})
end

local day, decor = nil, {}
local barrel = {} -- the fishing barrel: what is picked, until it is paid for. { id, count } each, in the order they went in

local function restock()
    if day ~= today() then
        day = today()
        decor = decorOf(day)
        table.clear(barrel) -- yesterday's picks may not be here today
    end
end

local function special()
    return decor[1]
end

local function priceOf(id)
    local item = about(id)
    if bait.about(id) then
        return math.ceil(bait.about(id).price * settings.prices / 10) * 10
    end
    local price = (OWN_PRICE[id] or item.price) * settings.prices * (if id == special() then OFF else 1)
    -- Nook's pays a quarter, and twice that for its hot item: never less, or buying here to sell there makes money
    return math.ceil(math.max(price, item.price / 2) / 10) * 10
end

-- ---- buying and selling --------------------------------------------------------------------------------------------

local says = LINES[1]
local me = perFrame(acnh.me)

local commas = look.commas

-- What there is to pay with: the bank counts too, as with the shopping card of the mod "QoL Enhancements"
local function funds(player)
    return player:bells() + if settings.bank then player:savings() else 0
end

local function pay(player, bells)
    local saved = if settings.bank then math.min(bells, player:savings()) else 0
    if saved > 0 then
        player:addSavings(-saved)
    end
    if bells > saved then
        player:addBells(saved - bells)
    end
end

local MOST = 99 -- of one thing

local function inBarrel(id)
    for at, line in barrel do
        if line.id == id then
            return line, at
        end
    end
    return nil
end

local function total()
    local sum = 0
    for _, line in barrel do
        sum += priceOf(line.id) * line.count
    end
    return sum
end

local function things()
    local count = 0
    for _, line in barrel do
        count += line.count
    end
    return count
end

local function putIn(id, count)
    local item = id and about(id)
    if not item then
        return
    end
    local line = inBarrel(id)
    if not line then
        line = { id = id, count = 0 }
        table.insert(barrel, line)
    end
    if line.count >= MOST then
        says = "That's plenty of those, bud. Leave some for the next fella."
        return
    end
    line.count = math.min(line.count + count, MOST)
    sounds.play("put")
    says = if line.count > 1 then `That's {line.count} of those in the barrel.` else "Into the barrel it goes. Anythin' else, bud?"
end

local function takeOut(at)
    local line = barrel[at]
    if not line then
        return
    end
    line.count -= 1
    sounds.play("take")
    if line.count == 0 then
        table.remove(barrel, at)
    end
    says = if #barrel == 0 then "Empty barrel. Have another look around, bud." else "Back on the shelf with it. No harm done."
end

-- Gives as many as fit and charges for those. How many
local function hand(player, id, count)
    local given = 0
    if about(id).stacks then
        given = player:give(id, count)
    else
        while given < count and player:give(id, 1) == 1 do
            given += 1
        end
    end
    if given > 0 then
        pay(player, priceOf(id) * given)
    end
    return given
end

-- Buys what is in the barrel. What does not fit in the pockets stays in it, unpaid
local function checkOut()
    local player = acnh.me()
    if not player or #barrel == 0 then
        return
    end
    if funds(player) < total() then
        says = "You're a little short on bells. Take somethin' back out, no rush."
        return
    end
    local left, bought = {}, 0
    for _, line in barrel do
        local given = hand(player, line.id, line.count)
        bought += given
        if given < line.count then
            table.insert(left, { id = line.id, count = line.count - given })
        end
    end
    barrel = left
    if bought > 0 then
        sounds.play("pay")
    end
    says = if bought == 0 then "Your pockets are stuffed, bud. Make some room first."
        elseif #left > 0 then "That's all that fits in your pockets. The rest is still in the barrel, not paid for."
        else "Good pick. Tight lines, bud."
end

-- The pockets' slots he buys
local catch = perFrame(function()
    local player, found = acnh.me(), {}
    for _, slot in if player then player:pockets() else {} do
        if not slot:isEmpty() then
            local item = about(slot:resolvedId())
            if item and BUYS[item.kind] then
                table.insert(found, slot)
            end
        end
    end
    return found
end)

local function worth(slot)
    local item, accessor = about(slot:resolvedId()), slot:accessor()
    return math.floor(item.price / 4 * settings.pays) * (if accessor:isStackable() then accessor:quantity() else 1)
end

-- What he paid, nil when there is no room for the bells
local function sell(slot)
    local player, price = acnh.me(), worth(slot)
    local paid = player:addBells(price)
    local over = price - paid -- what does not fit in the pockets goes to the bank
    local saved = if over > 0 and settings.bank then player:addSavings(over) else 0
    if saved < over then
        player:addBells(-paid)
        if saved > 0 then
            player:addSavings(-saved)
        end
        return nil
    end
    quests.empty(slot)
    return price
end

-- All but one of each he asks for in his quests
local function spare()
    local out, kept = {}, {}
    for _, slot in catch() do
        local id = slot:resolvedId()
        if quests.wants(id) and not kept[id] then
            kept[id] = true
        else
            table.insert(out, slot)
        end
    end
    return out, next(kept) ~= nil
end

local function sellAll(slots)
    local total = 0
    for _, slot in slots do
        local paid = sell(slot)
        if not paid then
            says = if total > 0 then `Here's {commas(total)} bells. You can't carry any more!` else "You can't carry any more bells, bud."
            return
        end
        total += paid
        sounds.play("coins")
    end
    if total > 0 then
        says = `Nice catch! Here's {commas(total)} bells.`
    end
end

-- ---- the screen ----------------------------------------------------------------------------------------------------

local ORANGE = { 232, 105, 44 }
local SELL = "Sell"
local TABS = { "Bait & gear", "Special bait", "Rods & nets", "Fishy decor", SELL }
local SIGNS = { "Layout_MarloSignFish", "Layout_MarloSignBag", "Layout_MarloSignRod", "Layout_MarloSignAnchor", "Layout_MarloSignSell" }

local shown = TABS[1]
local isInBarrel = false -- the list shows what is in it
local shop

-- His own rods first, then the game's. Without his, should the game not know them. The prize only for who has earned it
local rack = perFrame(function()
    local out = {}
    for _, id in rods.ids do
        if about(id) and (id ~= rods.PRIZE or quests.isEarned()) then
            table.insert(out, id)
        end
    end
    return table.move(RODS, 1, #RODS, #out + 1, out)
end)

local specials = perFrame(bait.ids)

local function stock()
    return if shown == TABS[1] then GEAR elseif shown == TABS[2] then specials() elseif shown == TABS[3] then rack() else decor
end

local function turn(by)
    return TABS[(table.find(TABS, shown) - 1 + by) % #TABS + 1]
end

local counting -- "How many?": { id, count, most } while Y's counter is up

local function lookAround() -- from the barrel back to the goods
    isInBarrel = false
    sounds.play("tab")
    says = LINES[math.random(#LINES)]
    shop:rebuild()
end

local function counterOf(root) -- what there is to pay with
    look.bells(root, function()
        local player = me()
        return if player then funds(player) else 0
    end)
    if settings.bank then
        look.card(root)
    end
end
quests.counter = counterOf

local function build(root)
    local isSelling, isAbout = shown == SELL and not isInBarrel, false -- isAbout: what he says is of the item with the cursor
    local function idAt(index)
        if isSelling then
            local slot = catch()[index]
            return slot and slot:resolvedId()
        elseif isInBarrel then
            return barrel[index] and barrel[index].id
        end
        return stock()[index]
    end
    local function itemAt(index)
        local id = idAt(index)
        return id and about(id)
    end

    look.talk(root, function() return look.lines(says, 36) end)
    counterOf(root)
    look.barrel(root, {
        total = total, count = things,
        picture = function(nth)
            local line = barrel[#barrel + 1 - nth]
            local item = line and about(line.id)
            return item and item.picture
        end,
    })
    local window = if isInBarrel then look.window(root, "In the barrel", "Layout_MarloSignBarrel")
        else look.window(root, shown, nil, SIGNS, table.find(TABS, shown))
    local list = look.list(window, {
        count = function() return if isSelling then #catch() elseif isInBarrel then #barrel else #stock() end,
        picture = function(index)
            local item = itemAt(index)
            return item and item.picture
        end,
        price = function(index)
            if not itemAt(index) then
                return nil
            end
            return if isSelling then worth(catch()[index]) else priceOf(idAt(index)) * (if isInBarrel then barrel[index].count else 1)
        end,
        badge = function(index)
            local line = not isSelling and inBarrel(idAt(index))
            return if line then line.count else nil
        end,
        onPress = function(index)
            if isInBarrel then
                takeOut(index)
            elseif not isSelling then
                putIn(idAt(index), 1)
            elseif catch()[index] then
                sellAll({ catch()[index] })
            end
        end,
        onFocus = function(index) -- he says what is special about it
            local item = itemAt(index)
            if isInBarrel then
                return
            elseif not isSelling and idAt(index) == special() then
                says = "That's today's special, bud. 20% off 'til closin'."
            elseif item and item.info then
                says = item.info
            elseif isAbout then
                says = LINES[math.random(#LINES)]
                isAbout = false
                return
            else
                return
            end
            isAbout = true
        end,
    })
    if not isInBarrel then
        look.sides(window)
    end
    look.nameOf(window, list, function(index)
        local item = itemAt(index)
        return item and item.name
    end, list.props.count)

    if counting then -- Y's counter over the goods: left and right one, L and R ten, A into the barrel, B back
        local function by(step)
            if not counting then
                return
            end
            local was = counting.count
            counting.count = math.clamp(counting.count + step, 1, counting.most)
            if counting.count ~= was then
                sounds.play("move")
            end
        end
        local item = about(counting.id)
        list:set({ visible = false })
        look.nameTag(window, function() return item.name end)
        local button = look.counter(window, {
            picture = item.picture,
            count = function() return counting.count end,
            price = function() return priceOf(counting.id) * counting.count end,
            onLeft = function() by(-1) end,
            onRight = function() by(1) end,
            onPress = function()
                local id, count = counting.id, counting.count
                counting = nil
                putIn(id, count)
                shop:rebuild()
            end,
        })
        shop:key("l", "-10", function() by(-10) end, { repeats = true, sound = "none" })
        shop:key("r", "+10", function() by(10) end, { repeats = true, sound = "none" })
        shop:focus(button)
        return
    end

    shop:key("plus", "Purchase", function()
        if #barrel == 0 then
            says = "Barrel's empty, bud. Pick somethin' out first."
            return
        end
        screen.confirm({ text = `Everything in the barrel comes to {commas(total())} bells.`, yes = "I'll take it", no = "Not yet" }, function(yes)
            if yes then
                checkOut()
            end
        end)
    end)
    if isInBarrel then
        shop:key("x", "Back to the shop", lookAround)
        shop:key("y", "Empty it", function()
            table.clear(barrel)
            sounds.play("take")
            says = "All back on the shelves. Start over, take your time."
        end)
        return
    end
    for key, by in { l = -1, r = 1 } do
        shop:key(key, false, function()
            shown = turn(by)
            sounds.play("tab")
            says = if shown ~= SELL then LINES[math.random(#LINES)] elseif #catch() == 0 then "Nothin' to sell yet. Go catch somethin', bud!"
                else "Let's see what you hauled in, bud."
            shop:rebuild()
        end, { sound = if settings.shopSounds then "none" elseif by < 0 then "TabCtrl_SelectPrev" else "TabCtrl_SelectNext" })
    end
    if isSelling then
        shop:key("x", "Sell everything", function()
            local slots, isKept = spare()
            if #slots == 0 then
                says = if isKept then "Hang on to those, bud. I need 'em for somethin' else. Ask me 'bout it." else says
                return
            end
            local total = 0
            for _, slot in slots do
                total += worth(slot)
            end
            screen.confirm({ text = `Sell everything here for {commas(total)} bells?`, yes = "Sell it", no = "Not yet" }, function(yes)
                if yes then
                    sellAll((spare()))
                    says ..= if isKept then " I left the ones I'm lookin' for." else ""
                end
            end)
        end)
    else
        local function focused()
            local cell = list.owner.focused
            return if cell and cell.of == list then cell.index else nil
        end
        shop:key("x", "Barrel", function()
            isInBarrel = true
            sounds.play("tab")
            says = if #barrel == 0 then "Barrel's empty, bud. Pick somethin' out first." else "Here's what you picked. Press one to put it back."
            shop:rebuild()
        end)
        shop:key("y", "How many?", function() -- a counter in the pond's look, as the Nook's Cranny cabinet asks
            local id = focused() and idAt(focused())
            if not id or not about(id) then
                return
            end
            local line = inBarrel(id)
            local room = MOST - (if line then line.count else 0)
            if room <= 0 then
                putIn(id, 1) -- he says it is plenty
                return
            end
            counting = { id = id, count = 1, most = room }
            says = `How many of those, bud?`
            shop:rebuild()
        end)
        shop:key("minus", "Fish wanted", function()
            quests.open(shop)
        end)
    end
end

shop = screen.new({
    color = ORANGE,
    sounds = "ShopBuy",
    onBack = function()
        if counting then
            counting = nil
            says = LINES[math.random(#LINES)]
            shop:rebuild()
        elseif isInBarrel then
            lookAround()
        else
            shop:close()
        end
    end,
    onOpen = function()
        isInBarrel, counting = false, nil
        says = if shown == SELL and #catch() == 0 then "Nothin' to sell yet. Go catch somethin', bud!" else LINES[math.random(#LINES)]
    end,
    build = function(root)
        restock()
        build(root:group({ width = 1920, height = 1080, visible = function() return not quests.screen.isOpen end }))
    end,
})

sounds.follow(shop)

-- ---- talking to Marlo ----------------------------------------------------------------------------------------------

local MARLO = "bea16"
local PAUSE = 12 -- frames the player has to be free: a talk has short gaps

-- What all of it is for, a bubble each
local TOUR = {
    "Best part first: bait. Every bag calls somethin' different. Throw it in, then wait.",
    "Worm bait keeps the tiny ones off. Glow bait brings night fish, even at noon.",
    "Whopper's for big shadows, museum's for what Blathers needs, golden's for bells.",
    "My rods know a trick or two. Just hold one, bud. The shop tells ya which does what.",
    "Every day there's one fish I'm after. Bring it and I'll make it worth your while.",
    "And I buy whatever you catch, right here. That's it! Phew. I need a nap.",
}
local greet, tour

-- While he talks there is no cursor and nothing to answer yet; B hurries him as A does
local function talking(speech, of)
    return function(seconds)
        if of().isReady ~= false then -- the kit's: whether it is on the screen
            speech.update(seconds)
        end
        local menus = not speech.isReady and types.MenuSequences and types.MenuSequences.instance()
        if menus then
            menus.cursor.hides = true
        end
    end
end

local step, isBack = 1, false -- isBack: he has just shown you around
local gotIt
local touring = look.speech(function() return look.lines(TOUR[step], 36) end, function()
    tour:focus(gotIt)
end)
tour = screen.new({
    color = ORANGE, guides = false, fade = 0,
    onOpen = function()
        step = 1
        touring.start()
    end,
    onUpdate = talking(touring, function() return tour end),
    onBack = function()
        touring.press(function()
            touring.leave(function() tour:close() end)
        end)
    end,
    build = function(root)
        look.talk(root, nil, touring)
        gotIt = look.answers(root, { { text = "Got it!", onPress = function()
            if step < #TOUR then
                step += 1
            else
                touring.leave(function() tour:close() end)
            end
        end } }, touring)[1]
    end,
    onClose = function()
        isBack = true
        greet:open()
    end,
})

local ASKS, TELLS, MOVES = "asks", "tells", "moves"
local told -- what he says when he opens again after an answer -- his quests, what all of it is for
local picked, greeting, isFirst -- the tab to open once he is done (or ASKS or TELLS), what he says, whether you never were here
local buttons, holder
local isChat = false -- "Just talking": his balloon stays, he says a new line and the answers are the other ones
local greeted = look.speech(function() return look.lines(greeting or "", 36) end, function()
    greet:focus(buttons[if isFirst and not isChat then 3 else 1])
end)

greet = screen.new({
    color = ORANGE, guides = false, fade = 0,
    onUpdate = talking(greeted, function() return greet end),
    onBack = function()
        if isChat then -- one step back, in the same balloon
            greeted.press(function() greet.showMain() end)
            return
        end
        greeted.press(function()
            greeted.leave(function() greet:close() end)
        end)
    end,
    onOpen = function()
        restock()
        isChat = false
        if holder then greet.showAnswers() end
        if told then
            greeting, isFirst, told = told, false, nil
        elseif isBack then
            greeting, isFirst, isBack = "So, what'll it be?", false, false
        else
            local bargain = special() and about(special())
            greeting, isFirst = greetingFor(today(), bargain and bargain.name, quests.day())
        end
        greeted.start()
    end,
    build = function(root)
        -- As the game's talks: what he says at the bottom, the answers above it at the right
        look.talk(root, nil, greeted)
        holder = root:group({ width = 1920, height = 1080 })
        greet.showAnswers()
    end,
    onClose = function()
        if picked == ASKS then
            picked = nil
            quests.open()
        elseif picked == MOVES then
            picked = nil
            local me = acnh.me()
            told = if me and me:give(building.KIT, 1) > 0
                then "Here's a kit. Set it down where you want me, and I'll be moved in by mornin'."
                else "I'd hand you a kit, but your pockets are full. Make some room and ask again."
            greet:open()
        elseif picked == TELLS then
            picked = nil
            tour:open()
        elseif picked then
            shown, picked = picked, nil
            shop:open()
        end
    end,
})

-- The answers of the first question, or of "Just talking": the balloon is the same, so nothing closes and opens
function greet.showAnswers()
    holder:clear()
    local function answer(text, tab)
        return { text = text, onPress = function()
            picked = tab
            greeted.leave(function() greet:close() end)
        end }
    end
    local all
    if isChat then
        all = { answer("Need any fish?", ASKS), answer("How's it all work?", TELLS) }
        if movein.hasHouse() then
            table.insert(all, answer("I wanna move your shop.", MOVES))
        end
        table.insert(all, { text = "Never mind.", onPress = function() greet.showMain() end })
    else
        all = {
            answer("Let's shop!", TABS[1]), answer("I've got fish to sell.", SELL),
            { text = "Just talking.", onPress = function()
                isChat, greeting = true, "Sure thing. What's on your mind?"
                greet.showAnswers()
                greeted.start()
            end },
        }
    end
    buttons = look.answers(holder, all, greeted)
end

function greet.showMain()
    isChat, greeting = false, "So, what'll it be?"
    greet.showAnswers()
    greeted.start()
end

-- Way out: a screen that opens but never gets on the screen (seen in his shop, 2026-12-18: invisible, B did nothing) closes itself
local stuck = 0
game.onFrame(function()
    local isOpen = greet.isOpen or tour.isOpen
    if isOpen and not (greeted.isReady or touring.isReady) then
        stuck += 1
        if stuck == 240 then
            print("GREET stuck: closing it, greet.isReady=" .. tostring(greet.isReady))
            if greet.isOpen then greet:close() end
            if tour.isOpen then tour:close() end
        end
    else
        stuck = 0
    end
end)

local heard, free = false, 0 -- whether he spoke in the talk that is on, for how many frames it seems over

types.TalkMessage.enterIn:after(function(message)
    local context = message.context
    if not context or context.window ~= "talk" then
        return -- a balloon: villagers with one another
    end
    local speaker = message:speakerActor()
    local id = speaker and string.match(speaker.name:text(), "^[^/]+")
    if id == MARLO then
        heard, free = true, 0
    end
end)

-- He asks once the game's own talk is over and the player can walk again
game.onFrame(function()
    if not heard then
        return
    end
    local player = acnh.player()
    if not player then
        heard = false -- another place
        return
    end
    local state = string.lower(tostring(player:state())) -- demoTalk, demoSitSpeak, pickupGetDemo...
    local isBusy = string.find(state, "demo") or string.find(state, "talk") or string.find(state, "mutter")
    free = if isBusy then 0 else free + 1
    if free >= PAUSE then
        heard = false
        greet:open()
    end
end)

-- A at his counter: no talk of the game's first
counter.onAsk = function()
    greet:open()
end
