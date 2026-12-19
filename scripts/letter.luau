-- The morning Marlo's shop stands, each player finds a letter from him in the mailbox, with a few worm baits. Once each.
-- And one at each new rank (ranks.luau), with its bait.
-- The game's own function puts it there (3.0.3): it finds the free place, wraps the gift and numbers the letter.
local acnh = require("@acnh")
local movein = require("./movein")
local building = require("./building")
local who = require("./who")
local ranks = require("./ranks")
local types = acnh.types

local GIFT, COUNT = 6401, 5 -- worm bait
local PAPER, NO_TUNE = 427, 0xfffe -- MsgFish00, the fishing one
local WELCOME = {
    gift = GIFT, count = COUNT,
    header = "Hey, {name}!",
    body = "Marlo here, your new neighbor.\nMy tackle shop's open, bud! Bait,\nrods, and every day a fish I'd\nlike to see. Come on by!\n\nHere's some worm bait. On me.",
    footer = "Tight lines! Your bud, Marlo",
}
local UNITS = { TextHeader = 48, TextBody = 240, TextFooter = 48 } -- how long each may be
local SAVES, LOCAL_ID, MAILBOX, ADD = 0x5474040, 0x2482fe0, 0x25f43ec, 0x2727380 -- players' files, a player's file, its mailbox, a letter into it
local PLACES = 300
local FROM_VILLAGER, FROM_PLAYER = 1, 0 -- the two kinds of name a letter has here
local LAND_OF_VILLAGER, LAND_SIZE = 4, types.SaveLandId.size -- in a villager's name: species, number, and from here his island
local EVERY = 60

-- The mailbox of who plays, nil when it is not loaded or has no room (a full one would lose its oldest letter)
local function mailbox(me)
    local files = mem.read("u64", game.base + SAVES)
    if files == 0 then
        return nil
    end
    local number = mem.temp(1)
    mem.write("u8", number, me.index)
    local file = game.call(game.base + LOCAL_ID, "i(p)", number)
    local node = game.call(game.base + MAILBOX, "p(pi)", files, file)
    local box = node and types.SaveIoNode(node):payload("SavePostBox")
    if not box then
        return nil
    end
    for index = 0, PLACES - 1 do
        if mem.read("u8", box.MailList._address + index * types.SaveMail.size) == 0 then
            return box._address
        end
    end
    return nil
end

local function send(me, box, letter)
    local mail = types.SaveMailText.temp()
    local pack, land = mail.MailPackage, me.save.PlayerId
    local from = pack.FromName._address
    mem.write("u8", from, who.SPECIES)
    mem.write("u8", from + 1, who.NUMBER)
    mem.copy(from + LAND_OF_VILLAGER, acnh.land().LandId._address, LAND_SIZE)
    pack.FromName.Type = FROM_VILLAGER
    mem.copy(pack.ToName._address, land._address, types.SavePlayerId.size)
    pack.ToName.Type = FROM_PLAYER
    local now = types.GameClock.instance().now
    mem.write("u16", pack.Date._address, now.year)
    mem.write("u8", pack.Date._address + 2, now.month)
    mem.write("u8", pack.Date._address + 3, now.day)
    mem.copy(pack.Present._address, acnh.item(letter.gift, letter.count)._address, types.SaveItemName.size)
    for part, text in { TextHeader = letter.header, TextBody = letter.body, TextFooter = letter.footer } do
        mem.setutf16(mail[part]._address, UNITS[part], (string.gsub(text, "{name}", function() return me.name end)))
    end
    mail.TextUsed = true
    mail.CardDesignId = PAPER
    mail.MelodyId = NO_TUNE
    game.call(game.base + ADD, "p(pp)", box, mail._address)
end

local frame = 0

-- One-time tidy (2026-12-18): a bug sent the kit letter again and again. Keep the oldest kit letter that still has its kit,
-- delete the other kit letters, and take the loose kits out of the pockets. A mailbox is 300 SaveMails (0x3c8 each, status 0 =
-- free) and an index table of 300 numbers: the used places newest first, then the free ones.
local MAIL, MAIL_INDEX = types.SaveMail.size, 0x46e60
local MARK = "Name's"
local function isKitLetter(e)
    if mem.read("u8", e) == 0 or mem.read("u8", e + 4) ~= who.SPECIES or mem.read("u8", e + 5) ~= who.NUMBER then
        return false
    end
    for k = 1, #MARK do
        if mem.read("u16", e + 0x12e + (k - 1) * 2) ~= string.byte(MARK, k) then
            return false
        end
    end
    return true
end
local function tidy(me, box)
    local list = box + 0x110
    local keep, keepId, drop = nil, nil, {}
    for i = 0, PLACES - 1 do
        local e = list + i * MAIL
        if isKitLetter(e) then
            local id = mem.read("u32", e + 0x374)
            if mem.read("u16", e + 0xc0) == building.KIT and (not keepId or id < keepId) then
                keep, keepId = i, id
            end
            drop[#drop + 1] = i
        end
    end
    local doomed, gone = {}, 0
    for _, i in drop do
        if i ~= keep then doomed[i] = true; gone += 1 end
    end
    -- the new index table is worked out first and checked, so nothing is written if it is not whole
    local used, free, seen = {}, {}, {}
    local function place(i)
        if i < 0 or i >= PLACES or seen[i] then return end
        seen[i] = true
        if mem.read("u8", list + i * MAIL) ~= 0 and not doomed[i] then used[#used + 1] = i else free[#free + 1] = i end
    end
    for k = 0, PLACES - 1 do place(mem.read("s32", list + MAIL_INDEX + k * 4)) end
    for i = 0, PLACES - 1 do place(i) end
    local order = used
    for _, i in free do order[#order + 1] = i end
    if #order ~= PLACES then
        print("Marlo tidy: index table not whole, left as it is")
        return
    end
    for i in doomed do
        local e = list + i * MAIL
        for b = 0, MAIL - 1 do mem.write("u8", e + b, 0) end
    end
    for k = 1, PLACES do mem.write("s32", list + MAIL_INDEX + (k - 1) * 4, order[k]) end
    local kits = 0
    for _, slot in me:pockets() do
        if slot.UniqueID == building.KIT then slot.UniqueID = NO_TUNE; kits += 1 end
    end
    print(`Marlo tidy: kept letter {keep}, deleted {gone}, kits out of the pockets {kits}`)
end
-- Before there is a shop: the morning after Able Sisters is on the island he writes, with the kit. One letter, ever.
local ASK = {
    gift = building.KIT, count = 1,
    header = "Howdy, {name}!",
    body = "Name's Marlo. I sell tackle, and I\nhear your island's got fish worth\nlyin' about. I'd love to open a\nlittle shop there.\nPick me a spot with a good view\nand I'll handle the rest.",
    footer = "Tight lines! Marlo",
}
local AGAIN = 7
local function hasKit(me)
    for _, slot in me:pockets() do
        if slot.UniqueID == building.KIT then
            return true
        end
    end
    return false
end
local askedDay = nil -- the day of the last kit letter, kept here too: game.data alone let a letter out every few seconds (2026-12-18)
local function askForASpot(me)
    if game.data.shopSpot or movein.hasHouse() or not building.hasAbleSisters() then
        return
    end
    local day = building.gameDay()
    askedDay = askedDay or game.data.kitLetter
    if askedDay then -- one letter, ever
        return
    end
    if not game.data.ableDay or game.data.ableDay > day then
        game.data.ableDay = day
    end
    if day <= game.data.ableDay then
        return
    end
    local box = mailbox(me)
    if box then
        game.data.kitLetter, askedDay = day, day
        send(me, box, ASK)
        print("Marlo's kit letter is in the mailbox")
    end
end

game.onFrame(function()
    frame += 1
    if frame % EVERY ~= 0 or acnh.stage() ~= "MainField" or not acnh.player() then
        return
    end
    local me = acnh.me()
    local key = me and tostring(me.index)
    local sent = game.data.letters or {}
    if not key or not who.isHome() then
        return
    end
    if not game.data.mailTidy and game.data.kitLetter then
        local box = mailbox(me)
        if box then
            game.data.mailTidy = true
            tidy(me, box)
            if game.data.mailTest then send(me, box, ASK); print("TEST letter sent after tidy") end
        end
    end
    askForASpot(me)
    if not movein.hasHouse() then
        return
    end
    local rank, ranked = ranks.of(me), game.data.rankLetters or {}
    if sent[key] and (ranked[key] or 0) >= rank then
        return
    end
    local box = mailbox(me)
    if not box then
        return
    elseif not sent[key] then
        sent[key] = true -- first: one try, never a letter every second
        game.data.letters = sent
        send(me, box, WELCOME)
        print(`Marlo's letter is in the mailbox of player {key}`)
    else
        local step = (ranked[key] or 0) + 1 -- one at a time
        ranked[key] = step
        game.data.rankLetters = ranked
        send(me, box, ranks.LIST[step])
        print(`Marlo's {ranks.LIST[step].name} letter is in the mailbox of player {key}`)
    end
end)
