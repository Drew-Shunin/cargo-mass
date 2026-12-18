-- The engine builds LuaSpacePlatform.weight from the tile prototypes under the
-- platform plus the hub prototype. Item weight is not part of that value and is
-- read-only, so we encode cargo mass as hidden "ballast" foundation tiles under
-- the hub. Each bit tile weighs 200 + 2^bit kg; a normal foundation tile weighs
-- 200 kg, so the difference is exactly the encoded kilograms.

local BITS = 32
local MAX_MASS = 2 ^ BITS - 1
local BASE_TILE = "space-platform-foundation"
local BALLAST_PREFIX = "cargo-mass-ballast-"
local UPDATE_INTERVAL = 30

local GUI_NAME = "cargo-mass_panel"

local function is_ballast(name)
    return string.sub(name, 1, #BALLAST_PREFIX) == BALLAST_PREFIX
end

local function get_multiplier()
    local setting = settings.global["cargo-mass-multiplier"]
    return setting and setting.value or 1
end

local function cargo_kg(platform)
    local hub = platform.hub
    if not hub or not hub.valid then return 0 end
    local inventory = hub.get_inventory(defines.inventory.hub_main)
    if not inventory then return 0 end
    return inventory.weight / 1000 * get_multiplier()
end

local function mass_string(kg)
    if kg >= 1000 then
        return string.format("%.1f t", kg / 1000)
    end
    return string.format("%.1f kg", kg)
end

local function update_tooltip(hub, cargo)
    storage.tooltip_ids = storage.tooltip_ids or {}
    storage.tooltip_values = storage.tooltip_values or {}
    local key = hub.unit_number
    local id = storage.tooltip_ids[key]

    if id and not hub.get_tooltip_field(id) then
        id = nil
        storage.tooltip_ids[key] = nil
        storage.tooltip_values[key] = nil
    end

    if get_multiplier() <= 0 then
        if id then
            hub.clear_tooltip_field(id)
            storage.tooltip_ids[key] = nil
            storage.tooltip_values[key] = nil
        end
        return
    end

    local value = mass_string(cargo)
    if id and storage.tooltip_values[key] == value then
        return
    end

    local field = {
        name = { "mass.cargo-tooltip-name" },
        value = value,
        order = 10,
    }

    if id then
        field.id = id
        hub.set_tooltip_field(field)
    else
        storage.tooltip_ids[key] = hub.set_tooltip_field(field)
    end
    storage.tooltip_values[key] = value
end

local function update_platform(platform)
    if not platform or not platform.valid then return end

    local hub = platform.hub
    if not hub or not hub.valid then return end

    local surface = platform.surface
    if not surface or not surface.valid then return end

    local cargo = cargo_kg(platform)
    local mass = math.floor(cargo + 0.5)
    if mass < 0 then
        mass = 0
    elseif mass > MAX_MASS then
        mass = MAX_MASS
    end

    local box = hub.bounding_box
    local left = math.floor(box.left_top.x)
    local top = math.floor(box.left_top.y)
    local right = math.ceil(box.right_bottom.x) - 1
    local bottom = math.ceil(box.right_bottom.y) - 1

    local changes = {}
    local bit = 0
    for y = top, bottom do
        for x = left, right do
            if bit >= BITS then break end

            local name = surface.get_tile(x, y).name
            if name == BASE_TILE or is_ballast(name) then
                local wanted = BASE_TILE
                if math.floor(mass / 2 ^ bit) % 2 == 1 then
                    wanted = BALLAST_PREFIX .. bit
                end
                if wanted ~= name then
                    changes[#changes + 1] = { name = wanted, position = { x, y } }
                end
                bit = bit + 1
            end
        end
    end

    if #changes > 0 then
        surface.set_tiles(changes)
    end

    update_tooltip(hub, cargo)
end

local function update_all_platforms()
    for _, force in pairs(game.forces) do
        for _, platform in pairs(force.platforms) do
            update_platform(platform)
        end
    end
end

local function get_gui(player)
    return player.gui.relative[GUI_NAME]
end

local function destroy_gui(player)
    local gui = get_gui(player)
    if gui then
        gui.destroy()
    end
end

local function find_child(parent, name)
    for _, child in ipairs(parent.children) do
        if child.name == name then
            return child
        end
    end
end

local function platform_for_gui(gui)
    local tags = gui.tags
    local force = tags and tags.force_index and game.forces[tags.force_index]
    if not force then return end
    local platform = force.platforms[tags.platform_index]
    if platform and platform.valid then
        return platform
    end
end

local function refresh_gui(player)
    local gui = get_gui(player)
    if not gui then return end

    local platform = platform_for_gui(gui)
    if not platform then
        gui.destroy()
        return
    end

    local cargo = cargo_kg(platform)
    local total = platform.weight
    local foundation = total - cargo
    if foundation < 0 then
        foundation = 0
    end

    local cargo_label = find_child(gui, "cargo-mass-cargo")
    if cargo_label then
        cargo_label.caption = { "mass.cargo-mass-label", mass_string(cargo) }
    end

    local foundation_label = find_child(gui, "cargo-mass-foundation")
    if foundation_label then
        foundation_label.caption = { "mass.foundation-mass-label", mass_string(foundation) }
    end

    local total_label = find_child(gui, "cargo-mass-total")
    if total_label then
        total_label.caption = { "mass.total-mass-label", mass_string(total) }
    end

    local multiplier_label = find_child(gui, "cargo-mass-multiplier")
    if multiplier_label then
        multiplier_label.caption = {
            "mass.multiplier-label",
            string.format("%g", get_multiplier()),
        }
    end
end

local function create_gui(player, platform)
    destroy_gui(player)

    local frame = player.gui.relative.add {
        name = GUI_NAME,
        type = "frame",
        direction = "vertical",
        caption = { "mass.gui-title" },
        anchor = {
            gui = defines.relative_gui_type.space_platform_hub_gui,
            position = defines.relative_gui_position.right,
        },
    }
    frame.tags = {
        force_index = platform.force.index,
        platform_index = platform.index,
    }

    local cargo_label = frame.add {
        type = "label",
        name = "cargo-mass-cargo",
        caption = { "mass.cargo-mass-label", "" },
    }
    cargo_label.tooltip = { "mass.cargo-tooltip" }

    local foundation_label = frame.add {
        type = "label",
        name = "cargo-mass-foundation",
        caption = { "mass.foundation-mass-label", "" },
    }
    foundation_label.tooltip = { "mass.foundation-tooltip" }

    local total_label = frame.add {
        type = "label",
        name = "cargo-mass-total",
        caption = { "mass.total-mass-label", "" },
    }
    total_label.tooltip = { "mass.total-tooltip" }

    local multiplier_label = frame.add {
        type = "label",
        name = "cargo-mass-multiplier",
        style = "grey_label",
        caption = { "mass.multiplier-label", "" },
    }
    multiplier_label.tooltip = { "mass.multiplier-tooltip" }

    update_platform(platform)
    refresh_gui(player)
end

script.on_init(function()
    update_all_platforms()
end)

script.on_configuration_changed(function()
    for _, player in pairs(game.players) do
        destroy_gui(player)
    end
    update_all_platforms()
end)

script.on_nth_tick(UPDATE_INTERVAL, function()
    update_all_platforms()

    for _, player in pairs(game.players) do
        if get_gui(player) then
            refresh_gui(player)
        end
    end
end)

script.on_event(defines.events.on_gui_opened, function(event)
    if event.gui_type ~= defines.gui_type.entity then return end

    local entity = event.entity
    if not entity or not entity.valid or entity.name ~= "space-platform-hub" then
        return
    end

    local player = game.get_player(event.player_index)
    if not player then return end

    for _, platform in pairs(player.force.platforms) do
        if platform.valid and platform.hub == entity then
            create_gui(player, platform)
            return
        end
    end
end)

script.on_event(defines.events.on_gui_closed, function(event)
    if event.gui_type ~= defines.gui_type.entity then return end
    if not event.entity or event.entity.name ~= "space-platform-hub" then return end

    local player = game.get_player(event.player_index)
    if player then
        destroy_gui(player)
    end
end)
