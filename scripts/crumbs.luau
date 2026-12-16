-- The colour of the crumbs a thrown bait leaves in the water. The game has one effect for a river or a pond and one for the
-- sea, each with two colours between which the crumbs vary. They are the same for all crumbs on screen, so they are
-- set as a throw starts. Read in the program (3.0.3), CLAUDE.md has the details.
local crumbs = {}

local CHECK_FILE = 0x231f70 -- void(resource, file): the first thing done with each effect file that is loaded
local RES_FILE, RES_SETS, RES_LIST = 0x38, 0x44, 0x50 -- of the resource: its file, how many effects, the list of them
local SET, SET_EMITTERS, EMITTERS = 0x38, 0, 0x18 -- of an effect: its size, how many emitters it has, where they are
local DATA, BUFFER, OFFSET = 0x10, 0x20, 0x28 -- of an emitter: its place in the file, and its block for drawing
local MAPPED = 0x50 -- of a buffer
local FIRST, SECOND = 0x3c0, 0x4c0 -- the colours in that block, three floats each
local FILE_SIZE = 0x1c
local NAME, WORD = 0x5acaa4, 0x42647247 -- "GrdB", where Park_Static.szs has it: so it is that file
local EFFECTS = { 0x5acc00, 0x5ad900 } -- GrdBit_Throw, GrdBit_ThrowSea

local PLAIN = { { 0.595, 0.184, 0.057 }, { 0.373, 0.073, 0.041 } } -- the game's own

local resource, file -- of Park_Static
local blocks = nil -- where the colours are, once looked for

game.hook(game.base + CHECK_FILE, "v(pp)", function(original, res, data)
    original(res, data)
    if mem.read("u32", data + FILE_SIZE) > EFFECTS[2] and mem.read("u32", data + NAME) == WORD then
        resource, file, blocks = res, data, nil
    end
end)

local function isPlain(block)
    return math.abs(mem.read("f32", block + FIRST) - PLAIN[1][1]) < 0.01 and math.abs(mem.read("f32", block + SECOND) - PLAIN[2][1]) < 0.01
end

local function find()
    local found = {}
    local list = mem.read("u64", resource + RES_LIST)
    for index = 0, mem.read("u32", resource + RES_SETS) - 1 do
        local set = list + index * SET
        local emitter = if mem.read("u32", set + SET_EMITTERS) > 0 then mem.read("u64", set + EMITTERS) else 0
        if emitter ~= 0 and table.find(EFFECTS, mem.read("u64", emitter + DATA) - file) then
            local block = mem.read("u64", mem.read("u64", emitter + BUFFER) + MAPPED) + mem.read("u32", emitter + OFFSET)
            if isPlain(block) then -- else it is not what we think: leave it alone
                table.insert(found, block)
            end
        end
    end
    print(`crumbs: {#found} of {#EFFECTS} effects found`)
    return found
end

-- colors: the two, as PLAIN. nil for the game's own
function crumbs.paint(colors)
    if not resource or mem.read("u64", resource + RES_FILE) ~= file or mem.read("u32", file + NAME) ~= WORD then
        return
    end
    blocks = blocks or find()
    for _, block in blocks do
        for i, at in { FIRST, SECOND } do
            for part, value in (colors or PLAIN)[i] do
                mem.write("f32", block + at + (part - 1) * 4, value)
            end
        end
    end
end

return crumbs
