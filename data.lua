-- Hidden foundation-tile variants used as cargo ballast.
--
-- The engine builds LuaSpacePlatform.weight from the tile prototypes under the
-- platform plus the hub prototype. Item weight is not part of that value. To
-- make cargo matter, we encode cargo kilograms as a binary number in 32
-- foundation tiles under the hub. Each bit tile weighs 200 + 2^i kg, so the
-- difference from the normal 200 kg foundation tile is exactly 2^i kg.

local BITS = 32
local foundation = data.raw["tile"]["space-platform-foundation"]
if not foundation then return end

for i = 0, BITS - 1 do
    local tile = util.table.deepcopy(foundation)
    tile.name = "cargo-mass-ballast-" .. i
    tile.localised_name = { "tile-name.space-platform-foundation" }
    tile.weight = 200 + 2 ^ i
    tile.hidden_in_factoriopedia = true
    tile.can_be_part_of_blueprint = false
    data:extend({ tile })
end
