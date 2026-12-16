-- What Marlo says before he asks if you want to see the shop: by the fish you carry, what bites now, the weather, the
-- season, the time of day, how often you come, and the day. A line is at most three of 36 letters (tools/check_greetings.py).
local acnh = require("@acnh")
local tables = require("@acnh/tables")
local rods = require("./rods")
local ranks = require("./ranks")
local types = acnh.types

local LINES = {
    first = {
        "Well hey! Marlo's the name, bud. First time here? Lemme show ya around!",
    },

    -- what his things are good for
    hint = {
        "Night fish bite on glow bait, bud. Even at noon.",
        "Sick of tiny shadows? Worm bait keeps 'em off your hook, bud.",
        "Blathers missin' a fish? Museum bait's got a nose for those.",
        "Big shadow, big smile. Whopper bait brings 'em in, bud.",
        "Short on bells? Golden bait likes the pricey fish.",
    },
    rodHint = {
        "My shark rod reels 'em in twice as fast. Your arms'll thank ya.",
        "Koi rod by the river, moonlight rod after dark. Trust me, bud.",
        "Keep missin' the bite? My own rod gives ya a little more time.",
    },

    -- the day
    tourney = {
        "It's Tourney day, bud! You're gonna need bait. Lots of bait.",
        "Fishin' Tourney's today! I'd join, but then who'd be nappin' here?",
    },
    birthday = {
        "It's my birthday, bud! Best present's a fish story. You got one?",
        "Another year older, and the big one still got away. Happy birthday to me!",
    },
    newYear = {
        "Happy New Year, bud! First cast of the year's the lucky one.",
    },
    toyDay = {
        "Happy Toy Day! I asked for a bigger net. Need anythin' yourself?",
    },

    -- the dearest fish in your pockets
    carries = {
        "Whoa, is that a real {fish}? Bud, you gotta tell me how you did that!",
        "I can smell that {fish} from here. That's a compliment, bud.",
        "Look at you, haulin' a {fish} around! I'll pay fair for it, y'know.",
        "A {fish}! Took me three summers to land one of those. And a lotta naps.",
        "Careful with that {fish}, bud. It's worth more than my hat.",
    },
    carriesNew = {
        "Hold on, the museum's got no {fish} yet! Better show Blathers first, bud.",
        "That {fish} is new to this island! Blathers oughta see it 'fore I do.",
    },

    -- the fish he asks for today
    request = {
        "Psst, bud. I'm after a {fish} today. I'll make it worth your while.",
        "You're good with a rod. Could you find me a {fish} today?",
        "Been thinkin' 'bout a {fish} all day. Bring me one, will ya?",
    },
    requestHere = {
        "Hold it, bud! Is that a {fish}? That's just what I need today!",
        "My nose says {fish}. That's the one I'm after today, bud!",
    },

    -- a good one that bites at this hour
    bites = {
        "Word is there's {fish} out there right now. You didn't hear it from me.",
        "Good time for {fish}, bud. Bring bait, and patience. Mostly patience.",
        "I had a dream about a {fish} last night. They're out there now, y'know.",
        "If I didn't have a shop to mind, I'd be after a {fish} right now.",
        "Ever land a {fish}? Now's the time to try, bud.",
        "Saw a shadow earlier. Coulda been a {fish}. Coulda been my own hat.",
    },

    -- the weather
    rain = {
        "Rainy days are the best days, bud. The fish are already wet, so they don't mind.",
        "Hear that rain? That's the sound of nobody else at the good spots.",
        "Got a little rain in my boots. Feels like home, honestly.",
    },
    storm = {
        "It's really comin' down! You fish in this, you've got my respect, bud.",
        "Wild weather, huh? They say the old fish come up in rain like this.",
    },
    snow = {
        "Snow on the hat, hot cocoa in hand. That's good fishin' weather, bud.",
        "Brr! Keep that line movin', bud, or you'll be fishin' for ice cubes.",
        "Snow's so quiet you can hear a fish thinkin'. Mostly about snacks.",
    },
    cloudy = {
        "Cloudy's good. Fish can't see you comin', bud.",
        "Gray skies, calm water. Can't complain. Too much work, complainin'.",
    },
    sunny = {
        "Sun's out, hat's on. Could be a fishin' day. Could be a nappin' day.",
        "Not a cloud up there! Mind your shadow on the water, bud.",
    },

    -- the season
    spring = {
        "Spring's here! Everythin's wakin' up. 'Cept me, I'm gettin' there.",
        "Petals on the river, bud. The fish look all dressed up.",
    },
    summer = {
        "Summer means sharks, bud. Look for the fins, and hold on tight.",
        "Hot one, huh? Stick your feet in the river. Call it research.",
        "Long summer days. More time to fish, more time to nap 'tween fish.",
    },
    autumn = {
        "Leaves are turnin', salmon are runnin'. My kinda season, bud.",
        "Little chill in the air. That's vest weather. I've got the vest.",
    },
    winter = {
        "Winter fish fight slow, bud. Suits me fine. So do I.",
        "Cold out there! Good thing bait doesn't mind.",
    },

    -- the time of day
    morning = {
        "Mornin', bud! Early bird gets the worm. I sell worms, so, same thing.",
        "You're up early! I'm only up 'cause I never moved from this spot.",
        "Fresh mornin', fresh bait. Haven't had breakfast yet, so don't tempt me.",
    },
    day = {
        "Hey there, bud. Was just restin' my eyes. Anythin' from the shop?",
        "Lunch was a sandwich. Second lunch is also a sandwich. What can I get ya?",
        "Slow afternoon. Just how I like 'em. Wanna look around?",
    },
    evening = {
        "Evenin', bud. The water's gone all gold. Good hour for a cast or two.",
        "Sun's goin' down, fish are comin' up. Need anythin' 'fore dark?",
        "Long day, huh? Sit a while. Or buy some bait and sit by the river.",
    },
    night = {
        "Shh, it's late. The big ones come out 'bout now, bud.",
        "Can't sleep either, huh? Night fishin's cheaper than countin' sheep.",
        "Moon's on the water, bud. Nothin' better. 'Cept maybe a midnight snack.",
    },

    -- how often you come
    again = {
        "Back already? Either the fish are bitin', or you just like my face.",
        "You again! Careful, bud, I'll start chargin' you rent.",
        "Forget somethin'? It's always the bait. Happens to me every time.",
    },
    away = {
        "There you are! It's been {days} days, bud. The fish were askin' about you.",
        "{name}! Thought a big one had pulled you in. Good to see ya, bud.",
    },
    goodBud = { -- ranks.luau: ten fish brought
        "There's my good bud {name}! Your usual spot's waitin'.",
        "{name}! Folks ask me who my best helper is. I just point.",
        "Hey, good bud. Somethin' tells me the fish are bitin' for you today.",
    },
    bestBud = { -- twenty-five
        "My best bud {name}! Come on in, pal.",
        "{name}! Told the fish you were comin'. They're nervous.",
        "Best bud in the house! Grab a stool, {name}.",
    },
    regular = {
        "{name}, my favorite customer! Don't tell the others, bud.",
        "Hey, {name}. I was gonna save you a seat, but then I sat in it.",
        "I'd know those footsteps anywhere. What'll it be, {name}?",
    },

    special = {
        "Today's special is the {special}. Wanna see?",
        "Got a deal on the {special} today. Gone by mornin', bud.",
    },
    any = {
        "Hey there, bud. Anythin' from the shop while you're here?",
        "Say, the shop's open if you wanna look around.",
        "'Fore you go, need anythin' for the water?",
        "There's always a bigger fish, bud. And I've got the bait for it.",
        "One time I hooked a boot. Wore it home. Best catch all week.",
        "Know the secret to good fishin'? Sittin' down. Rest just kinda happens.",
    },
}

-- How likely each kind of line is, of those that fit now
local WEIGHTS = {
    tourney = 12, birthday = 20, newYear = 12, toyDay = 12,
    request = 10, requestHere = 40, carries = 8, carriesNew = 10, bites = 6, rain = 4, storm = 5, snow = 4, cloudy = 2, sunny = 2,
    spring = 2, summer = 2, autumn = 2, winter = 2, morning = 3, day = 3, evening = 3, night = 3,
    hint = 7, rodHint = 4, again = 4, away = 20, regular = 2, goodBud = 3, bestBud = 4, special = 3, any = 3,
}

local MONTHS = { "Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec" }
local SEASONS = { "winter", "winter", "spring", "spring", "spring", "summer", "summer", "summer", "autumn", "autumn", "autumn", "winter" }
local SKIES = { sunny = "sunny", cloudy = "cloudy", rainClouds = "cloudy", rain = "rain", hardRain = "storm", snow = "snow", hardSnow = "snow" }
local FISH = { Fish = true, DiveFish = true }
local COELACANTH = 2284 -- only comes in the rain, which its row does not say
local DEAR = 20000 -- ItemParam's price: Nook's pays a quarter
local GOOD = 12000
local AWAY = 7 -- days
local REGULAR = 10 -- visits
local REMEMBERED = 12 -- lines he does not say again yet

local function nameOf(id)
    local item = acnh.item(id)
    local name = item and item:name()
    return if name and name ~= "" then name else nil
end

-- The dearest fish the player carries, and whether the museum has none
local function carried(me)
    local best, most
    for _, item in me:pockets() do
        if not item:isEmpty() and FISH[item:kind()] then
            local row = item:row()
            if row and row.Price >= (most or DEAR) then
                best, most = item, row.Price
            end
        end
    end
    if not best then
        return nil
    end
    local land = acnh.land()
    return best:name(), land ~= nil and not land.Museum:isDonated(best)
end

-- A good fish that this month and hour have, in this half of the world
local function biting(now, isSouth, isWet)
    local hours = if now.hour >= 9 and now.hour < 16 then "Daytime" elseif now.hour >= 21 or now.hour < 4 then "Night" else "MorningAndEvening"
    local chance, found = `Prob{MONTHS[now.month]}{hours}`, {}
    for _, water in { "FishAppearRiverParam", "FishAppearSeaParam" } do
        for _, row in tables[water] or {} do
            local id = row.ItemID
            if row.AppearArea == (if isSouth then 1 else 0) and row[chance] > 0 and (id ~= COELACANTH or isWet) then
                local item = tables.ItemParam:find("UniqueID", id)
                if item and item.Price >= GOOD then
                    table.insert(found, id)
                end
            end
        end
    end
    return if #found > 0 then nameOf(found[math.random(#found)]) else nil
end

-- Counts this visit: how many there were before, and how many days since the last, nil at the first
local function visit(me, today)
    local data = game.data
    data.visits = data.visits or {}
    local key = tostring(me.index)
    local before = data.visits[key]
    data.visits[key] = { count = (if before then before.count else 0) + 1, day = today }
    if not before then
        return 0, nil
    end
    return before.count, today - before.day
end

local recent = {}

local function pick(today, special, wanted)
    local me, now, env = acnh.me(), types.GameClock.instance().now, types.Env.instance()
    if not me then
        return LINES.any[1]
    end
    local count, days = visit(me, today)
    if not days then
        return LINES.first[1], true
    end

    local words = { name = me.name, days = days, special = special }
    local fits = { any = true, hint = true, rodHint = rods.isOn(), special = special ~= nil }
    fits.again = days == 0
    fits.away = days >= AWAY
    local rank = ranks.of(me)
    fits.regular = count >= REGULAR or rank >= 1
    fits.goodBud = rank == 2
    fits.bestBud = rank >= 3

    local sky = env and env:weather()
    local isSouth = env ~= nil and env.hemisphere == "south"
    local isNight = now.hour >= 20 or now.hour < 5
    if SKIES[sky] and not (sky == "sunny" and isNight) then
        fits[SKIES[sky]] = true
    end
    fits[SEASONS[if isSouth then (now.month + 5) % 12 + 1 else now.month]] = true
    fits[if isNight then "night" elseif now.hour < 11 then "morning" elseif now.hour < 17 then "day" else "evening"] = true

    local weekday = os.date("!*t", os.time({ year = now.year, month = now.month, day = now.day, hour = 12 })).wday
    fits.tourney = now.month % 3 == 1 and weekday == 7 and now.day >= 8 and now.day <= 14 and now.hour >= 5 and now.hour < 18
    fits.birthday = now.month == 6 and now.day == 18
    fits.newYear = now.month == 1 and now.day == 1
    fits.toyDay = now.month == 12 and now.day == 24

    -- Two kinds of line have a fish, each its own
    local fish, isNew = carried(me)
    fits.carries = fish ~= nil and not isNew
    fits.carriesNew = fish ~= nil and isNew
    local bites = biting(now, isSouth, sky == "rain" or sky == "hardRain")
    fits.bites = bites ~= nil

    fits.request = wanted ~= nil and not wanted.isHere
    fits.requestHere = wanted ~= nil and wanted.isHere

    local total, pool = 0, {}
    for kind, lines in LINES do
        if fits[kind] then
            local fresh = {}
            for _, line in lines do
                if not table.find(recent, line) then
                    table.insert(fresh, line)
                end
            end
            if #fresh > 0 then
                total += WEIGHTS[kind]
                table.insert(pool, { kind = kind, lines = fresh, upTo = total })
            end
        end
    end
    if total == 0 then
        table.clear(recent)
        return LINES.any[1]
    end
    local at = math.random() * total
    local chosen = pool[#pool]
    for _, entry in pool do
        if at < entry.upTo then
            chosen = entry
            break
        end
    end
    local line = chosen.lines[math.random(#chosen.lines)]
    table.insert(recent, line)
    if #recent > REMEMBERED then
        table.remove(recent, 1)
    end
    words.fish = if chosen.kind == "bites" then bites elseif string.find(chosen.kind, "^request") then wanted.fish else fish
    if words.fish and string.find(words.fish, "^[aeiou]") then
        line = string.gsub(line, "([Aa]) {fish}", "%1n {fish}")
    end
    return (string.gsub(line, "{(%a+)}", function(word)
        return tostring(words[word])
    end))
end

-- today: the day's number, special: the name of the day's bargain or nil, wanted: quests.day()'s. Always a line: one he can't work out is the plain one
-- The second value: whether it is this player's first visit
return function(today, special, wanted)
    local good, line, isFirst = pcall(pick, today, special, wanted)
    if good then
        return line, isFirst == true
    end
    print(`greetings: {line}`)
    return LINES.any[1], false
end
