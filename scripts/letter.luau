-- The morning Marlo's shop stands, each player finds a letter from him in the mailbox, with a few worm baits. Once each.
-- And one at each new rank (ranks.luau), with its bait.
-- The game's own function puts it there (3.0.3): it finds the free place, wraps the gift and numbers the letter.
local acnh = require("@acnh")
local movein = require("./movein")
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
game.onFrame(function()
    frame += 1
    if frame % EVERY ~= 0 or acnh.stage() ~= "MainField" or not acnh.player() then
        return
    end
    local me = acnh.me()
    local key = me and tostring(me.index)
    local sent = game.data.letters or {}
    if not key or not who.isHome() or not movein.hasHouse() then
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
