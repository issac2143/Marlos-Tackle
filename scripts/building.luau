-- Marlo's shop as a building of its own, borrowing Happy Home Paradise's slot 14 and its office room only while used on the main island
local acnh = require("@acnh")
local screen = require("@acnh/screen")
local who = require("./who")
local building = { hasRadio = function() return true end } -- main.luau puts its setting here
local function gameDay() -- the game's day starts at 5 AM
    local n = acnh.types.GameClock.instance().now
    local t = os.time({ year = n.year, month = n.month, day = n.day, hour = 12 })
    return t // 86400 - (if n.hour < 5 then 1 else 0)
end
local KIND, X, Z, ROW = 30, 160, 150, 39
local SLOTS, SLOT, SLOT_OWN = game.base + 0x5536e58, 14, 36 -- facility slot 14 belongs to HHP (row 36)
local LIST = 0x22f3f0 + 0x100200 -- SaveLand.MainField.MainFieldStructure.StructureList, 47 x 0x14

local function cstr(a) local t = {}; for i = 0, 60 do local c = mem.read("u8", a + i); if c == 0 then break end; t[#t + 1] = string.char(c) end return table.concat(t) end
local function cbuf(s) local b = mem.alloc(#s + 8); for i = 1, #s do mem.write("u8", b + i - 1, string.byte(s, i)) end; mem.write("u8", b + #s, 0); return b end

-- test placement: the building in the save's list (the real mod will choose a spot)
local listed = false
local function islandId(land) return mem.read("u32", land._address + 0x1e3828) end -- SaveLand.LandId.Id
local function write()
    local land = acnh.land(); if not land then return end
    local at = land._address + LIST
    if not listed then
        listed = true; local t, free = {}, 0
        for i = 0, 46 do
            local e = at + i * 0x14; local k = mem.read("u16", e)
            if k == 0 and mem.read("s16", e + 2) == 0 then free += 1 else t[#t + 1] = string.format("%d@%d,%d", k, mem.read("s16", e + 2), mem.read("s16", e + 4)) end
        end
    end
    local spot = game.data.shopSpot
    if spot and game.data.island and game.data.island ~= islandId(land) then
         game.data.shopSpot = nil; game.data.island = nil; game.data.siteDay = nil; game.data.kitOut = nil
        return
    end
    if not spot then return end -- no shop yet: Marlo's kit picks the place
    if game.data.spotDay and gameDay() <= game.data.spotDay then return end -- he sets up the morning after
    for i = 0, 46 do
        local e = at + i * 0x14
        local kind = mem.read("u16", e)
        if kind == KIND then
            if mem.read("s16", e + 2) ~= spot.x or mem.read("s16", e + 4) ~= spot.z then
                mem.write("s16", e + 2, spot.x); mem.write("s16", e + 4, spot.z); print("SHOP moved to", spot.x, spot.z)
            end
            return
        end
        if kind == 0 and mem.read("s16", e + 2) == 0 then
            for b = 0, 0x13 do mem.write("u8", e + b, 0) end
            mem.write("u16", e, KIND); mem.write("s16", e + 2, spot.x); mem.write("s16", e + 4, spot.z); print("SHOP written at", spot.x, spot.z); return
        end
    end
end

-- His shop stays in the save as it is: an island with it loads without the mod (kit40). Taking it out in SaveWriter.write:before
-- does NOT work: the game copies the island for saving before that (kit44).

-- KIND -> ROW in the game's sorted kind index (R+0x1e00, count R+0x1df8)
local patched = false
local function index()
    if patched then return end
    local R = mem.read("u64", mem.read("u64", game.base + 0x4ab5008))
    local n, arr = mem.read("u32", R + 0x1df8), mem.read("u64", R + 0x1e00)
    for k = 0, n - 1 do if mem.read("u16", arr + k * 8) == KIND then patched = true; return end end
    local new, j, put = mem.alloc((n + 1) * 8), 0, false
    for k = 0, n - 1 do
        if not put and mem.read("u16", arr + k * 8) > KIND then mem.write("u16", new + j * 8, KIND); mem.write("u32", new + j * 8 + 4, ROW); j += 1; put = true end
        mem.copy(new + j * 8, arr + k * 8, 8); j += 1
    end
    if not put then mem.write("u16", new + j * 8, KIND); mem.write("u32", new + j * 8 + 4, ROW) end
    mem.write("u64", R + 0x1e00, new); mem.write("u32", R + 0x1df8, n + 1)
    patched = true
end

-- SAFETY 1: slot 14 is ours only while the main island (or our room) is loading/used; HHP's own row everywhere else
local function slot(mine)
    local want = mine and ROW or SLOT_OWN
    local had = mem.read("u32", SLOTS + SLOT * 4)
    if had ~= want then mem.write("u32", SLOTS + SLOT * 4, want) end
    return had, want
end

-- SAFETY 2: the room swap and the people changes only after HIS door was used
local viaMarlo = false
game.hook(game.base + 0x2970c30, "p(p)", function(original, obj)
    local r = original(obj)
    
    if mem.read("u32", obj + 0x294) == ROW then r = game.base + 0x3fbc34d; viaMarlo = true; print("DOOR his door used") end -- System_Door_Tailor
    return r
end)

local previewKit -- true only while his kit is being placed, set below
local SWAPTO = cbuf("IdrMarlo")
local MODELTO = cbuf("IdrMarlo00")
-- The "Let me imagine it..." preview loads Model/StrcTailorA00.zs: while his kit is out that one path opens StrcMarlosP00,
-- our cabin with Able Sisters' names INSIDE (the game looks the model up by those; StrcMarlosA00 there crashes, kit24-26).
-- Only that path: the language file and every other name stay theirs.
local previewName, previewSeen = cbuf("StrcMarlosP00"), 0
local resetRoom
function building.entered() resetRoom() end
game.hook(game.base + 0x37d1270, "v(pppppp)", function(original, buf, fmt, a, b, c, d)
    if previewKit and previewKit() and a ~= 0 then
        local ok, f = pcall(cstr, fmt)
        if ok and f == "Model/%s%s.zs" and cstr(a) == "StrcTailorA00" then
            a = previewName
            if previewSeen < 10 then previewSeen += 1; print("KIT preview file -> StrcMarlosP00") end
        end
    end
    if fmt == game.base + 0x3f5f553 then
        local name = cstr(a)
        if viaMarlo and name == "IdrWherearenOffice00_0" then a = MODELTO; print("MODEL swapped to IdrMarlo00") end
        if viaMarlo and name == "IdrWherearenOffice00_0_pbc" then a = cbuf("IdrMarlo00_pbc"); print("PBC swapped") end
        if viaMarlo and string.sub(name, 1, 27) == "IdrWherearenOffice00_0_Tex_" then a = cbuf("IdrMarlo00" .. string.sub(name, 23)); print("TEX", cstr(a)) end
    end
    if fmt == game.base + 0x3fe5b20 then
        local name = cstr(a)
        local ours = viaMarlo and name == "WherearenOffice"
        if name ~= "WherearenOffice" then viaMarlo = false end
        local mine = ours or string.sub(name, 1, 9) ~= "Wherearen" -- HHP stages (all named Wherearen*) get their own row back
        local had, want = slot(mine)
        if ours then a = SWAPTO; building.entered() end
    end
    original(buf, fmt, a, b, c, d)
end)

local savedThis = nil
-- Marlo in his room: replay the game's own "make a character" call (0x1f30e80) with his name; Niko kept out of OUR room only
local saved, roomThis, made = nil, nil, false
local MARLO_NAME = cbuf("bea16/AIC:Indoor")
resetRoom = function() made, roomThis = false, nil end
game.hook(game.base + 0x1f30e80, "v(pp)", function(original, this, prm)
    local skip = false
    pcall(function()
        local name = cstr(mem.read("u64", prm + 0x38))
        if not saved and string.find(name, "AIC:Outdoor") then
            saved = mem.alloc(0x400); for i = 0, 0x3f8, 8 do mem.write("u64", saved + i, mem.read("u64", prm + i)) end
            savedThis = this; print("SAVED maker", string.format("%x", this))
        end
        if acnh.stage() == "WherearenOffice" then
            if viaMarlo then
                roomThis = this
                if string.sub(name, 1, 4) == "mnc/" then   -- the office's own character call becomes Marlo's (no outdoor villager needed)
                    local hex = {}; for i = 0, 0x44, 4 do hex[#hex + 1] = string.format("%08x", mem.read("u32", prm + i)) end
                    if not made then
                        made = true; mem.write("u64", prm + 0x38, MARLO_NAME); mem.write("u32", prm + 0x40, 0x80)
                        mem.write("f32", prm + 8, 165); mem.write("f32", prm + 12, 0); mem.write("f32", prm + 16, 145); print("NIKO becomes Marlo")
                    else skip = true end
                end
            end
        end
    end)
    if skip then print("SPAWN skipped Niko"); return end
    original(this, prm)
end)
local MARLO = cbuf("bea16/AIC:Indoor")
local function makeMarlo()
    if not roomThis and savedThis then roomThis = savedThis; print("MAKE with the outdoor maker", string.format("%x", savedThis)) end
    if made or not saved or not roomThis or not viaMarlo then print("MAKE skipped", made, saved ~= nil, roomThis ~= nil, viaMarlo); return end
    made = true
    mem.write("u64", saved + 0x38, MARLO); mem.write("u32", saved + 0x40, 0x80)
    mem.write("f32", saved + 8, 165); mem.write("f32", saved + 12, 0); mem.write("f32", saved + 16, 145)
    local ok, e = pcall(function() game.call(game.base + 0x1f30e80, "v(pp)", roomThis, saved) end)
end

local allFtr = acnh.watch("FtrActor", function(t) return t end)
local function radiosHere() local o = {}; for _, t in ipairs(allFtr()) do local a = mem.read("u64", t._address + 0xa88); if a ~= 0 and acnh.is(a, "FtrActionAudio") then o[#o + 1] = t end end; return o end

-- MUSIC: the game's BGM update (0x2910b00(bgm, input)) sets its global properties each frame; in Marlo's shop we set
-- MusicNumber 64 (Marine Song 2001) and Num_Retro 1 (one tape deck) after it, and FacilityMusicNumber 0 (no office song)
local function bgmIndexUnused(bgm, hash)
    local tab, size = mem.read("u64", bgm + 0x3c0), mem.read("u32", bgm + 0x3cc)
    if tab == 0 or size == 0 then return nil end
    local i = hash % size
    for _ = 1, size do
        local h = mem.read("u32", tab + i * 8)
        if h == hash then return mem.read("s32", tab + i * 8 + 4) end
        if h == 0 then return nil end
        i = (i + 1) % size
    end
    return nil
end
local MUSIC = { { 0xa3af6beb, 64, "MusicNumber" }, { 0x1c263eb9, 1, "Num_Retro" }, { 0xce7dd434, 0, "FacilityMusicNumber" } }
local hidden = nil   -- { {slot address, hash} }: entries hidden from the game's own per-frame writes while in the shop
local function bgmSlot(bgm, hash)
    local tab, size = mem.read("u64", bgm + 0x3c0), mem.read("u32", bgm + 0x3cc)
    if tab == 0 or size == 0 then return nil end
    local i = hash % size
    for _ = 1, size do
        local h = mem.read("u32", tab + i * 8)
        if h == hash then return tab + i * 8 end
        if h == 0 then return nil end
        i = (i + 1) % size
    end
    return nil
end
game.hook(game.base + 0x2910b00, "v(pp)", function(original, bgm, input)
    local inShop = viaMarlo and acnh.stage() == "WherearenOffice"
    if not inShop and hidden then
        for _, h in ipairs(hidden) do mem.write("u32", h[1], h[2]) end
        hidden = nil; print("BGM put back")
    end
    original(bgm, input)
    if inShop and not hidden then
        local vals, dirty = mem.read("u64", bgm + 0x3a8), mem.read("u64", bgm + 0x3a0)
        hidden = {}
        for _, m in ipairs(MUSIC) do
            local slot = bgmSlot(bgm, m[1])
            if slot and vals ~= 0 then
                local i = mem.read("s32", slot + 4)
                mem.write("s32", vals + i * 4, m[2]); mem.write("u8", dirty + i, 1)
                if m[3] ~= "FacilityMusicNumber" then hidden[#hidden + 1] = { slot, m[1] }; mem.write("u32", slot, bit32.bxor(m[1], 0x5a5a5a5a)) end
            else print("BGM", m[3], "not found") end
        end
    end
end)
-- ===== Marlo's kit: the player picks the spot =====
-- He hands over the game's own Able Sisters building kit (its outline and checks are the size of our building: same model).
-- The kit makes a new list entry, kind 24, where it is set down; while his kit is out, that entry becomes his shop (kind 30)
-- at once, and the spot is kept in game.data (written again at the title, should the island have lost it).
local KIT, TAILOR = 4411, 24
-- With Able Sisters on the island, every kit 4411 is Marlo's (theirs is used up; moving them is another kit, 5359).
local kitFrames = 0
local function hasAbleSisters()
    local land = acnh.land(); if not land then return false end
    local at = land._address + LIST
    for i = 0, 46 do if mem.read("u16", at + i * 0x14) == TAILOR then return true end end
    return false
end
-- asked from hooks that run while the game boots and loads, where the island must not be touched: looked up each frame
local ableNow = false
local function marlosKit() return ableNow end
-- The preview model swap is only for the minute after his kit is picked: the real Able Sisters loads the same file
-- (Model/StrcTailorA00), and with it built the swap showed his cabin in place of their shop.
local previewUntil = 0
previewKit = function() return kitFrames < previewUntil end

-- While his kit is out it says Marlo's shop, not the tailor shop: the kit's name is rewritten where the game makes item names,
-- and the reserve question (SYS_Player 908) is switched to our own line M08 (same length; added by a NookKit message patch)
local function writeWide(at, text, capacity)
    local n = math.min(#text, capacity - 1)
    for i = 1, n do mem.write("u16", at + (i - 1) * 2, string.byte(text, i)) end
    mem.write("u16", at + n * 2, 0)
end
local function readWide(at, limit)
    local t = {}
    for i = 0, limit - 1 do local c = mem.read("u16", at + i * 2); if c == 0 then break end; t[#t + 1] = if c < 128 then string.char(c) else "?" end
    return table.concat(t)
end
-- the kit's name is "<tag>tailors construction kit": the words after the tag are rewritten, in place
local OLD, NEW = "tailors construction kit", "Marlo's shop kit"
local function renameKit(name)
    if not marlosKit() then return end
    for _, form in { name.singular, name.plural } do
        local u, cap = form.text, form.capacity
        for at = 0, math.min(cap, 64) - #OLD do
            local same = true
            for k = 1, #OLD do
                local c = u[at + k - 1]
                if c ~= string.byte(OLD, k) and c ~= string.byte(string.upper(OLD), k) then same = false; break end
            end
            if same then
                for k = 1, #NEW do u[at + k - 1] = string.byte(NEW, k) end
                u[at + #NEW] = 0
                break
            end
        end
    end
end
for _, f in { "init", "make", "build" } do
    pcall(function() acnh.types.ItemNameText[f]:after(function(name) pcall(renameKit, name) end) end)
end
-- TalkMessage's updateReady (0x1af8800) copies the asked-for line into its own label (+0x24f0) and, in the same call,
-- looks the text up with 0x5f50a0(out, bank SafeString*, label SafeString*, 0). That lookup is hooked: the label's first
-- letter becomes M (our lines, added by NookKit message patches) just for the lookup, then is put back, so the label and
-- everything after it (the answers 908_a/b/c) stay the game's own.
--   SYS_Player 908 / 953_01 -> M08 / M53_01 while his kit is out (the reserve question and the line after)
--   OBJ_Sign 009 ("This spot reserved for Able Sisters.") -> M09 on the day his spot was set down (the site shows until then)
local function str8(p) if p == 0 then return "" end; local t = {}; for k = 0, 15 do local c = mem.read("u8", p + k); if c == 0 then break end; t[#t + 1] = if c >= 32 and c < 127 then string.char(c) else "?" end; return table.concat(t) end
local function siteToday() return false end
local OURS = {
    SYS_Player = { lines = { ["908"] = true, ["953_01"] = true }, when = marlosKit },
    OBJ_Sign = { lines = { ["009"] = true }, when = siteToday },
}
game.hook(game.base + 0x5f50a0, "p(pppp)", function(original, out, bank, label, flag)
    if bank == 0 or label == 0 then return original(out, bank, label, flag) end
    local lt = mem.read("u64", label + 8)
    if lt == 0 then return original(out, bank, label, flag) end
    local rule = OURS[str8(mem.read("u64", bank + 8))]
    if not rule then return original(out, bank, label, flag) end
    local was = str8(lt)
    if not rule.lines[was] then return original(out, bank, label, flag) end
    local ok, on = pcall(rule.when)
    if not (ok and on) then return original(out, bank, label, flag) end
    local first = mem.read("u8", lt)
    mem.write("u8", lt, string.byte("M"))
    local r = original(out, bank, label, flag)
    mem.write("u8", lt, first)
    return r
end)

-- His kit is the same item as the game's own Able Sisters kit, and with Able Sisters built the game takes it as MOVING them.
-- So his kit never reaches the game's build step: our Player_HousingKit.bfevfl asks "item 64999?" first (yes while his kit is
-- out) and then runs MarloKit: the same outline, checks and preview, no BuildStructure. WaitFrame 3 in it = the preview is
-- standing (we read where), WaitFrame 7 = the player said this is the spot. The shop itself is added by write() at the next
-- load or new day. He only hands the kit over once Able Sisters is on the island, so no real first kit can be on its way.
local function hasShop() -- his spot, and on this island (game.data can still be another island's until the next save)
    return game.data.shopSpot ~= nil and (game.data.island == nil or game.data.island == islandId(acnh.land()))
end
local structsBefore, previewAt, lastMark = {}, nil, -1000
acnh.queries.UIPocketMenuItemSelected.ask:replace(function(original, query, ...)
    if query:get("ItemUniqueID") == 64999 then
        if not (hasAbleSisters() and who.isHome()) then return 1 end
        previewUntil = kitFrames + 3600
        structsBefore = {}
        for _, st in acnh.actors() do structsBefore[`{st.profile} {st.spawnPosition}`] = true end
        return 0
    end
    return original(query, ...)
end)
local function mark(action)
    if not marlosKit() then return end
    local n = action:get("WaitFrame")
    if (n ~= 3 and n ~= 7) or kitFrames - lastMark < 3 then return end
    lastMark = kitFrames
    if n == 3 then
        previewAt = nil
        for _, st in acnh.actors() do
            local kind, at = st.profile, st.spawnPosition
            if (kind == 68 or kind == 59) and not structsBefore[`{kind} {at}`] then -- the two actors of a previewed building
                previewAt = { x = math.floor(at.x / 5 + 0.5), z = math.floor((at.z - 20) / 5 + 0.5) }
            end
        end
        if not previewAt then print("KIT no preview actor found") end
    elseif previewAt then
        previewUntil = 0
        game.data.shopSpot = previewAt
        game.data.island = islandId(acnh.land())
        game.data.spotDay = gameDay()
        for _, slot in acnh.me():pockets() do if slot.UniqueID == KIT then slot.UniqueID = 0xfffe; break end end
    end
end
-- The game's own HasObstacle says nothing about trees or things on the ground: its build step just clears them, and we
-- never build. So the ground under the preview must be empty. Item cells: SaveLand + 0x22f3f0, 8 bytes, column-major, 192 high.
local function inTheWay(spot)
    local base, n = acnh.land()._address + 0x22f3f0, 0
    for x = spot.x - 7, spot.x + 6 do
        for z = spot.z - 39, spot.z - 30 do
            if mem.read("u16", base + (x * 192 + z) * 8) ~= 0xfffe then n += 1 end
        end
    end
    return n
end
acnh.queries.HasObstacle.ask:replace(function(original, query, ...)
    local r = original(query, ...)
    if marlosKit() and previewAt then
        local n = inTheWay(previewAt)
        if n > 0 then return 0 end
    end
    return r
end)
acnh.actions.WaitFrame.run:before(function(a) pcall(mark, a) end)
acnh.actions.WaitFrame.start:before(function(a) pcall(mark, a) end)
building.KIT, building.gameDay, building.hasAbleSisters = KIT, gameDay, hasAbleSisters

-- Where his shop stands: x and z of its entry in the island's list, nil while there is none
function building.entry()
    local land = acnh.land(); if not land then return nil end
    local at = land._address + LIST
    for i = 0, 46 do
        local e = at + i * 0x14
        if mem.read("u16", e) == KIND then return mem.read("s16", e + 2), mem.read("s16", e + 4) end
    end
    return nil
end

-- He lived on the island with 1.1: once his shop stands he leaves his house, by the game's own moving out, and the
-- villager's place is free again
local function leaveHome()
    if not (who.isHome() and (building.entry() or game.data.kitLetter or game.data.leaveNow)) then return end
    local index = who.marlo(); if not index then return end
    local all = acnh.land().Npc.NpcVillager
    if all.MoveOutFixedFlag == 0 then
        all.MoveOutVillagerIndex, all.MoveOutFixedFlag = index, 1
        print("Marlo leaves his house: his shop is on its way")
    end
end

local inside = 0
game.onFrame(function()
    kitFrames += 1
    local now = acnh.stage()
    if kitFrames % 30 == 0 then ableNow = acnh.player() ~= nil and hasAbleSisters() end
    if not acnh.player() then
        if now == "Title" or now == "GrowUp" then index(); slot(true); pcall(write) end
        return
    end
    if now == "MainField" and kitFrames % 60 == 0 then leaveHome() end
    if not (viaMarlo and now == "WherearenOffice") then inside = 0; return end
    inside += 1
    if inside == 20 then makeMarlo() end
    if inside == 90 and building.hasRadio() then
        for _, t in ipairs(radiosHere()) do
            local action = mem.read("u64", t._address + 0xa88)
            game.call(mem.read("u64", mem.read("u64", action) + 0x1a8), "v(pb)", action, true)
        end
    end
end)

-- The camera of his shop: it stands 50% further back, so the whole room and the walk to the door are in the picture (a room of
-- this size is too big for the office's camera). 0x7a8414 turns the camera's goal position (+0x290) into the one it looks from
-- (+0x284); in his shop that goal is moved straight back from the point it looks at (+0x2a8).
local CAM_BACK = 1.5
game.hook(game.base + 0x7a8414, "p(pi)", function(original, cam, flag)
    if viaMarlo then
        pcall(function()
            local tx, ty, tz = mem.read("f32", cam + 0x2a8), mem.read("f32", cam + 0x2ac), mem.read("f32", cam + 0x2b0)
            local gx, gy, gz = mem.read("f32", cam + 0x290), mem.read("f32", cam + 0x294), mem.read("f32", cam + 0x298)
            if gz > tz + 20 then   -- really his room's camera: it stands in front of what it looks at
                local nx, ny, nz = tx + (gx - tx) * CAM_BACK, ty + (gy - ty) * CAM_BACK, tz + (gz - tz) * CAM_BACK
                for _, at in { 0x284, 0x290, 0x29c } do mem.write("f32", cam + at, nx); mem.write("f32", cam + at + 4, ny); mem.write("f32", cam + at + 8, nz) end
            end
        end)
    end
    return original(cam, flag)
end)

return building
