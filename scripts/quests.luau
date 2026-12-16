-- What Marlo asks for: a fish each day, for bells or a DIY recipe, and once five rare ones, for his lighthouse rod.
-- Who has done what is in game.data, by player; the island's save gets nothing but the rewards.
local acnh = require("@acnh")
local screen = require("@acnh/screen")
local tables = require("@acnh/tables")
local look = require("./look")
local rods = require("./rods")
local ranks = require("./ranks")
local sounds = require("./sounds")
local types = acnh.types

local quests = { today = function() return 0 end, counter = function() end } -- main.luau puts the shop's day and bell counter here

local PRIZE = rods.PRIZE
local FIVE = 5
local RARE = { 2241, 4189, 2275, 4204, 2284, 4193, 2251, 2280 } -- stringfish, sturgeon, blue marlin, barreleye, coelacanth, golden trout, dorado, great white shark
local COELACANTH = 2284 -- only in the rain, which its row does not say
local OFTEN = 3 -- the least chance of a fish he asks for on a day, as FishAppear*Param has it
local LEAST = 3000 -- bells for the day's fish. A dear one brings its ItemParam.Price: twice what he pays for it in the shop
local BELLS_PICTURE = "Layout_FtrIcon_10000Bell"
local RECIPES = { -- of the sea and the water, of those he can teach. Not the mermaid things: they are Pascal's
    1266, 4124, 665, 343, 7393, 7259, 13606, 3819, -- barrel, wooden fish, wave breaker, tiki torch, pond stone, palm-tree lamp, fish containers, bathtub
    3977, 3978, 3979, 3980, 3982, 3983, 3984, 5150, 4376, 6830, 7362, -- of shells
    5268, 5030, 5508, 4970, 7239, 13875, 13880, -- floors and walls
}
local MONTHS = { "Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec" }
local LONG_MONTHS = { "January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December" }
local HOURS = { -- by whether it bites in the morning and evening, by day, at night
    ["111"] = "any time", ["101"] = "4 PM to 9 AM", ["010"] = "9 AM to 4 PM", ["001"] = "9 PM to 4 AM", ["110"] = "4 AM to 9 PM",
    ["100"] = "mornings and evenings", ["011"] = "all day, not at dawn",
}

local BIG = { -- the Critterpedia's pictures that are not called as the item
    FishOtama = "FishOtamajakusi", FishShanghai = "FishSyanhaigani", FishDoctor = "FishDokutaafish", FishEndlicheri = "FishEndorikerii",
    FishHanahige = "FishHanahigeutubo", FishGT = "FishRouninaji", FishNokogiri = "FishNokogirizame", FishJinbee = "FishJinbeezame",
    FishRyugu = "FishRyuuguunotukai", FishKamitukigame = "FishKamitsukigame",
}

local ZOOM = { -- those pictures show all fish to scale: how much bigger a small one is drawn (tools/fish_sizes.py)
    FishAji = 2.2, FishAngelfish = 1.3, FishAntyobi = 2.5, FishArowana = 1.3, FishAyu = 1.5, FishBeta = 1.8, FishBlackbass = 1.5,
    FishBlueguill = 2.1, FishChouchinankou = 1.6, FishChouchouuo = 2.1, FishDemekin = 2.5, FishDemenigisu = 2.5, FishDojou = 2.4,
    FishDokutaafish = 2.5, FishDolado = 1.2, FishDonko = 1.8, FishEi = 1.3, FishEndorikerii = 1.4, FishFugu = 2.1, FishFuna = 2,
    FishGoldenTorauto = 1.5, FishGuppi = 2.5, FishHanahigeutubo = 1.1, FishHarisenbon = 2, FishHirame = 1.2, FishIka = 1.2,
    FishIshidai = 1.7, FishKaeru = 2.5, FishKarei = 1.8, FishKingyo = 2.5, FishKobanzame = 2.2, FishKoi = 1.2, FishKumanomi = 2.5,
    FishKurione = 2.2, FishMaguro = 1.1, FishMedaka = 2.5, FishMinokasago = 1.4, FishNamazu = 1.3, FishNanyouhagi = 2.4, FishNeontetora = 2.5,
    FishNishikigoi = 1.2, FishNokogirizame = 1.1, FishOikawa = 2.5, FishOoiwana = 1.2, FishOtamajakusi = 2.5, FishPirania = 2.4,
    FishRaigyo = 1.2, FishRainbowfish = 2.5, FishRanchu = 2.5, FishRouninaji = 1.6, FishSake = 1.2, FishShiira = 1.1, FishSirakansu = 1.2,
    FishSuzuki = 1.2, FishSyanhaigani = 1.8, FishTai = 1.5, FishTanago = 2.5, FishTatsunootoshigo = 1.9, FishThirapia = 1.7, FishUgui = 2.1,
    FishWakasagi = 2.5, FishYamame = 1.5, FishYellowparch = 2.1, FishZarigani = 1.2,
}

-- ---- fish ----------------------------------------------------------------------------------------------------------

local function half() -- of the world, as the fish's rows have it
    local env = types.Env.instance()
    return if env and env.hemisphere == "south" then 1 else 0
end

local function month()
    local clock = types.GameClock.instance()
    return if clock and clock.now then clock.now.month else 1
end

-- Every fish and how likely it is in a month: { [id] = { morning and evening, day, night } }
local known = {}
local function around(at)
    local side = half()
    local key = side * 12 + at
    if not known[key] then
        local found, order = {}, {}
        for _, water in { "FishAppearRiverParam", "FishAppearSeaParam" } do
            for _, row in tables[water] or {} do
                if row.AppearArea == side then
                    local id = row.ItemID
                    if not found[id] then
                        found[id] = { 0, 0, 0 }
                        table.insert(order, id)
                    end
                    for i, hours in { "MorningAndEvening", "Daytime", "Night" } do
                        found[id][i] += row[`Prob{MONTHS[at]}{hours}`]
                    end
                end
            end
        end
        known[key] = { fish = found, order = order }
    end
    return known[key]
end

local function most(chances)
    return if chances then math.max(chances[1], chances[2], chances[3]) else 0
end

local function typeOf(fish)
    local row = tables.FishStatusParam:find("ItemID", fish)
    return row and row.AppearType
end

local function placeOf(fish)
    local at = typeOf(fish)
    if not at then
        return "the water"
    end
    for name, place in { River = "the river", Pond = "a pond", Sea = "the sea" } do
        if at == acnh.hash(name) then
            return place
        end
    end
    for like, place in { [2242] = "the river mouth", [2241] = "a river up high", [2274] = "the pier" } do -- as the salmon, the stringfish, the tuna
        if at == typeOf(like) then
            return place
        end
    end
    return "the water"
end

local function hoursOf(chances)
    local key = ""
    for i = 1, 3 do
        key ..= if chances[i] > 0 then "1" else "0"
    end
    return HOURS[key] or "any time"
end

-- Where and when: "The sea, 9 PM to 4 AM", or when it is back
local function whereOf(fish)
    local now = month()
    for ahead = 0, 11 do
        local at = (now - 1 + ahead) % 12 + 1
        local chances = around(at).fish[fish]
        if most(chances) > 0 then
            if ahead > 0 then
                return `back in {LONG_MONTHS[at]}`, false
            end
            return `{placeOf(fish)}, {if fish == COELACANTH then "in the rain" else hoursOf(chances)}`, true
        end
    end
    return "who knows where", false
end

local names = {}
local function about(id)
    if names[id] == nil then
        local item = acnh.item(id)
        names[id] = if item then { name = item:name(), picture = item:picture(), row = item:row() } else false
    end
    return names[id] or { name = "", picture = "" }
end

local function pictureOf(fish) -- the Critterpedia's, twice as wide as tall, and how much bigger to draw it
    local row = about(fish).row
    local label = string.match(tostring(row and row.Label), "^Ftr(Fish.+)$")
    if not label then
        return nil, 1
    end
    local name = BIG[label] or label
    return `Layout_BookFishIcon_{name}`, ZOOM[name] or 1
end

local function withA(name)
    return (if string.find(name, "^[aeiou]") then "an " else "a ") .. name
end

-- ---- what is kept --------------------------------------------------------------------------------------------------

local function mine() -- this player's part
    local me = acnh.me()
    if not me then
        return nil
    end
    local all = game.data.quests or {}
    game.data.quests = all
    local key = tostring(me.index)
    all[key] = all[key] or { fish = {}, taught = {} } -- also: day (the last one that is done), earned
    return all[key]
end

local function mix(state)
    for _ = 1, 3 do
        state = state * 48271 % 2147483647 -- days in a row start alike
    end
    return state
end

-- The fish of the day, the same for all players. It stays, also when the month ends at midnight
local function wanted()
    local day = quests.today()
    local kept = game.data.wanted
    if kept and kept.day == day then
        return kept.fish
    end
    local pool, list = {}, around(month())
    for _, id in list.order do
        local item = not table.find(RARE, id) and most(list.fish[id]) >= OFTEN and acnh.item(id)
        if item and item:kind() == "Fish" and not (kept and kept.fish == id) then -- not what the water has of boots and cans
            table.insert(pool, id)
        end
    end
    if #pool == 0 then
        return nil
    end
    game.data.wanted = { day = day, fish = pool[mix(day % 2147483646 + 1) % #pool + 1] }
    return game.data.wanted.fish
end

local function isDayDone()
    local data = mine()
    return data ~= nil and data.day == quests.today()
end

local function isGiven(id)
    local data = mine()
    return data ~= nil and table.find(data.fish, id) ~= nil
end

function quests.isEarned()
    local data = mine()
    return data ~= nil and data.earned == true
end

local function slotOf(id)
    local me = acnh.me()
    for _, slot in if me then me:pockets() else {} do
        if not slot:isEmpty() and slot:resolvedId() == id then
            return slot
        end
    end
    return nil
end

-- Whether he still asks this player for it
function quests.wants(id)
    if id == wanted() and not isDayDone() then
        return true
    end
    local data = mine()
    return data ~= nil and not data.earned and #data.fish < FIVE and table.find(RARE, id) ~= nil and not isGiven(id)
end

function quests.isRare(id)
    return table.find(RARE, id) ~= nil
end

-- For his greeting: the name of the day's fish and whether the player carries it, nil once it is done
function quests.day()
    local fish = not isDayDone() and wanted()
    if not fish then
        return nil
    end
    return { fish = about(fish).name, isHere = slotOf(fish) ~= nil }
end

-- ---- giving --------------------------------------------------------------------------------------------------------

function quests.empty(slot)
    local none = types.SaveItemName.temp()
    none.UniqueID = 0xfffe
    slot.UniqueID, slot.SystemParam, slot.AdditionalParam, slot.FreeParam =
        none.UniqueID, none.SystemParam, none.AdditionalParam, none.FreeParam
end

-- The day's reward: every other day a recipe, if there is one this player has not learned. Else bells
local rewardAt, reward
local function rewardOf()
    local me, day, data = acnh.me(), quests.today(), mine()
    local key = `{day} {me and me.index}`
    if rewardAt == key or not data then
        return reward or { bells = LEAST }
    end
    rewardAt, reward = key, nil
    if day % 2 == 0 then
        local from = mix(day % 2147483646 + 7)
        for i = 1, #RECIPES do
            local id = RECIPES[(from + i) % #RECIPES + 1]
            local card = not table.find(data.taught, id) and acnh.recipe(id)
            local recipe = card and card:recipe()
            if recipe and not me.other:hasLearned(recipe) then
                reward = { recipe = id, name = about(id).name, picture = card:picture() }
                break
            end
        end
    end
    if not reward then
        local fish = wanted()
        local row = fish and about(fish).row
        reward = { bells = math.max(LEAST, row and row.Price or 0) }
    end
    return reward
end

local says = ""

-- Counts the fish for the ranks; at a new one he says so, and his letter is on its way (letter.luau)
local function counted(data)
    local rank = ranks.add(data)
    if rank and not string.find(says, "^All five") then -- the rod's words come first; the letter says it anyway
        says = rank.says
    end
end

local function giveDay()
    local fish = wanted()
    local slot = fish and not isDayDone() and slotOf(fish)
    if not slot then
        return
    end
    local me, data, gets = acnh.me(), mine(), rewardOf()
    quests.empty(slot)
    sounds.play("coins")
    data.day = quests.today()
    if gets.recipe and me:give(acnh.recipe(gets.recipe), 1) == 1 then -- the fish's slot has room for it
        table.insert(data.taught, gets.recipe)
        says = `That's the one! Here, I wrote down how to make {withA(gets.name)}. Enjoy, bud.`
        counted(data)
        return
    end
    local bells = gets.bells or LEAST
    local paid = me:addBells(bells)
    if paid < bells then
        me:addSavings(bells - paid) -- full pockets: to the bank
    end
    says = `That's the one! {look.commas(bells)} bells, as promised. Come back tomorrow, bud.`
    counted(data)
end

local function givePrize()
    local me, data = acnh.me(), mine()
    if #data.fish < FIVE or data.earned then
        return
    end
    if me:give(PRIZE, 1) == 1 then
        data.earned = true
        says = "All five! Here, my lighthouse rod. It knows every trick I do. You earned it, bud."
    else
        says = "All five! I've got somethin' for you, but your pockets are stuffed. Make some room, bud."
    end
end

local function giveRare(id)
    local slot, data = slotOf(id), mine()
    if not slot or not quests.wants(id) then
        return
    end
    quests.empty(slot)
    sounds.play("put")
    table.insert(data.fish, id)
    if #data.fish >= FIVE then
        givePrize()
    else
        says = `Would you look at that {about(id).name}! {#data.fish} down, {FIVE - #data.fish} to go.`
    end
    counted(data)
end

-- ---- the screen ----------------------------------------------------------------------------------------------------

local ORANGE = { 232, 105, 44 }
local TABS = { "Fish of the day", "Marlo's five" }
local SIGNS = { "Layout_MarloSignFish", "Layout_MarloSignRod" }
local shown = TABS[1]

local function sayDay()
    local fish = wanted()
    if not fish then
        says = "Nothin' on my list today, bud. Enjoy the quiet."
    elseif isDayDone() then
        says = "That's all I need today, bud. I'll think of another one by mornin'."
    elseif slotOf(fish) then
        says = `Is that {withA(about(fish).name)} in your pocket? That's just what I'm after!`
    else
        says = `Could you catch me {withA(about(fish).name)} today, bud? I'll make it worth your while.`
    end
end

local function sayFive()
    local data = mine()
    if not data then
        return
    end
    if data.earned then
        says = "Still can't believe you landed all five. Best fisher I know, bud."
    elseif #data.fish >= FIVE then
        givePrize()
    elseif #data.fish == 0 then
        says = "I've dreamt 'bout these all my life. Bring me any five, and my lighthouse rod's yours."
    else
        says = `{#data.fish} down, {FIVE - #data.fish} to go. The lighthouse rod's waitin' for you, bud.`
    end
end

local function buildDay(root)
    local window = look.window(root, shown, nil, SIGNS, 1)
    look.sides(window, #TABS)
    look.barrel(root, {
        label = "Reward", count = function() return 0 end,
        total = function()
            local gets = rewardOf()
            return if isDayDone() then "Done!" elseif gets.recipe then "DIY recipe" else gets.bells
        end,
        picture = function(nth)
            return if nth ~= 3 or isDayDone() then nil else rewardOf().picture or BELLS_PICTURE
        end,
    })
    local fish = wanted()
    if not fish then
        return
    end
    local picture, zoom = pictureOf(fish)
    look.fish(window, picture, zoom, function() return isDayDone() end)
    local where = whereOf(fish)
    look.plate(window, function() return if isDayDone() then "Thanks, bud!" else (string.gsub(where, "^%l", string.upper)) end, -150)
    look.nameTag(window, function() return about(fish).name end)
    local button = window:button({ y = 40, width = 560, height = 270, onPress = function()
        if isDayDone() or not slotOf(fish) then
            if not isDayDone() then
                says = `No {about(fish).name} on you yet. Try {where}.`
            end
            return
        end
        screen.confirm({ text = `Give Marlo your {about(fish).name}?`, yes = "Here you go", no = "Not yet" }, function(yes)
            if yes then
                giveDay()
            end
        end)
    end })
    quests.screen:focus(button)
end

local function buildFive(root)
    local window = look.window(root, shown, nil, SIGNS, 2)
    look.sides(window, #TABS)
    local function given()
        local data = mine()
        return if data then data.fish else {}
    end
    look.barrel(root, {
        label = "Caught", count = function() return #given() end, total = function() return `{math.min(#given(), FIVE)} of {FIVE}` end,
        picture = function(nth) -- the rod waits in it, the last two fish lie in front
            if nth == 3 then
                return if quests.isEarned() then nil else about(PRIZE).picture
            end
            local fish = given()[#given() + 1 - nth]
            if not fish then
                return nil
            end
            return pictureOf(fish)
        end,
    })
    local list = look.list(window, {
        count = function() return #RARE end,
        zoom = function(index) return if RARE[index] then select(2, pictureOf(RARE[index])) else 1 end,
        picture = function(index) return RARE[index] and (pictureOf(RARE[index])) end,
        price = function(index)
            local id = RARE[index]
            return if not id then nil elseif isGiven(id) then "Got it!" elseif quests.wants(id) and slotOf(id) then "Give it" elseif quests.isEarned() then "No rush" else "Wanted"
        end,
        faded = function(index) return quests.isEarned() and not isGiven(RARE[index]) end,
        badge = function(index) return if RARE[index] and isGiven(RARE[index]) then 1 else nil end,
        onFocus = function(index)
            local id = RARE[index]
            if not id or not quests.wants(id) then
                return
            end
            local where, isHere = whereOf(id)
            says = if slotOf(id) then `Hold on. Is that a real {about(id).name}? Lemme see that, bud!`
                elseif isHere then `The {about(id).name}? Try {where}, bud.`
                else `The {about(id).name}'s gone for now. It'll be {where}.`
        end,
        onPress = function(index)
            local id = RARE[index]
            if #given() >= FIVE then
                sayFive()
            elseif id and quests.wants(id) and slotOf(id) then
                screen.confirm({ text = `Give Marlo your {about(id).name}?`, yes = "Here you go", no = "Not yet" }, function(yes)
                    if yes then
                        giveRare(id)
                    end
                end)
            end
        end,
    })
    look.nameOf(window, list, function(index) return RARE[index] and about(RARE[index]).name end, function() return #RARE end)
end

quests.screen = screen.new({
    color = ORANGE,
    sounds = "ShopBuy",
    onOpen = function()
        if shown == TABS[1] then sayDay() else sayFive() end
    end,
    build = function(root)
        look.talk(root, function() return look.lines(says, 36) end)
        quests.counter(root)
        if shown == TABS[1] then buildDay(root) else buildFive(root) end
        for key, by in { l = -1, r = 1 } do
            quests.screen:key(key, false, function()
                shown = if shown == TABS[1] then TABS[2] else TABS[1]
                sounds.play("tab")
                quests.screen:rebuild()
                if shown == TABS[1] then sayDay() else sayFive() end
            end, { sound = if sounds.isOn() then "none" elseif by < 0 then "TabCtrl_SelectPrev" else "TabCtrl_SelectNext" })
        end
    end,
})

sounds.follow(quests.screen)

-- over: the screen it lies on, nil at the counter
function quests.open(over)
    shown = TABS[1]
    quests.screen:open(over)
end

return quests
