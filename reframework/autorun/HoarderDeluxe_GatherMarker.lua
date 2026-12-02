-- GatherMarker - part of the Hoarder Deluxe collection (Dragon's Dogma 2, REFramework Lua)
-- Marks unlooted corpses, chests, loose items, Seeker's Tokens and unharvested
-- gathering spots in the 3D world. Read-only: never writes to game objects.

local MOD = "GatherMarker"
local COLLECTION = "Hoarder Deluxe"
local VERSION = "1.1.0"
local CONFIG_FILE = "GatherMarker.json"
local TAG = "[GatherMarker] "

-- ===== Settings =====

local CATEGORY_ORDER = { "corpse", "token", "plant", "ore", "other", "item", "chest" }
local CATEGORY_LABEL = {
    corpse = "Enemy Corpses (unlooted)",
    token  = "Seeker's Tokens",
    plant = "Plants & Fruit",
    ore   = "Ore & Minerals",
    other = "Other Gatherables (bark, bones, debris, beetles...)",
    item  = "Loose Items (on tables, floors...)",
    chest = "Chests",
}

local defaults = {
    enabled = true,
    hide_in_menus = true,
    marker_range = 40.0,         -- meters from the player
    label_range = 15.0,          -- names/distances shown inside this range
    show_names = true,
    show_distance = true,
    marker_size = 10.0,          -- pixels while fully visible
    scale_with_distance = true,
    height_offset = 0.6,         -- meters above the object's origin
    scan_interval = 2.0,         -- seconds between full scene scans
    show_uninitialized = false,  -- show gather spots that are still loading (state unknown)
    config_version = 2,
    detailed_icons = true,       -- picture icons (skull, leaf, crystal...) instead of simple shapes
    image_icons = true,          -- themed image icons; needs the REFramework Direct2D plugin
    icon_style = "tinted",       -- image icons: "tinted" (category colour), "plain" (parchment), "framed" (dark plate)
    fade_distance = 15.0,        -- meters; closer than this, fading markers are solid
    fade_min = 0.0,              -- opacity left at the very edge of the range (0 = fades in from nothing)
    fade_curve = 4.0,            -- 1 = linear; higher keeps distant markers fainter for longer
    max_opacity = 0.85,          -- opacity of a fully visible marker
    categories = {
        corpse = { enabled = true, color = 0xFF00D7FF, fade = true }, -- ABGR: gold (same as CorpseLootMarker)
        token  = { enabled = true, color = 0xFFFF60D0, range = 100.0, fade = false }, -- ABGR: violet; own range
        plant = { enabled = true, color = 0xFF50D050, fade = true }, -- ABGR: green
        ore   = { enabled = true, color = 0xFF3C8CE6, fade = true }, -- ABGR: copper/orange
        other = { enabled = true, color = 0xFFD2C8B4, fade = true }, -- ABGR: pale blue-grey
        item  = { enabled = true, color = 0xFFFFE070, fade = true }, -- ABGR: light sky blue
        chest = { enabled = true, color = 0xFF2AB0FF, fade = true }, -- ABGR: amber gold
    },
}

local function deep_copy(t)
    if type(t) ~= "table" then return t end
    local out = {}
    for k, v in pairs(t) do out[k] = deep_copy(v) end
    return out
end

local function merge_defaults(target, source)
    for k, v in pairs(source) do
        if target[k] == nil then
            target[k] = deep_copy(v)
        elseif type(v) == "table" and type(target[k]) == "table" then
            merge_defaults(target[k], v)
        end
    end
end

local loaded = json.load_file(CONFIG_FILE)
local loaded_version = loaded and (loaded.config_version or 1) or nil -- read before defaults fill it in
local settings = loaded or {}
merge_defaults(settings, defaults)

local function save_settings() json.dump_file(CONFIG_FILE, settings) end

-- v2: harvest count is now always used, and loading spots are hidden by default.
if loaded_version and loaded_version < 2 then
    settings.show_uninitialized = false
    settings.use_gather_count = nil
    settings.config_version = 2
    save_settings()
end
if not loaded then save_settings() end -- create the file so later loads don't log a parse error

-- ===== Gimmick catalog (GimmickID -> category, name) =====
-- IDs taken from the GimmickID table used by _NickCore's GimmickSpawner.

local GATHER = {
    [135] = { "plant", "Plant" },          [136] = { "plant", "Greenwarish" },
    [137] = { "plant", "Grandpetal" },     [138] = { "plant", "Pitywort" },
    [139] = { "plant", "Morningtide" },    [140] = { "plant", "Syrupwort" },
    [141] = { "plant", "Goldthistle" },    [142] = { "plant", "Sunbloom" },
    [143] = { "plant", "Noonbloom" },      [144] = { "plant", "Moonglow" },
    [145] = { "plant", "Cranberry" },      [146] = { "plant", "Grapes" },
    [147] = { "plant", "Apple" },          [148] = { "plant", "Quince" },
    [149] = { "plant", "Fig" },            [153] = { "plant", "Harspud" },
    [570] = { "plant", "Moonglow" },       [680] = { "plant", "Plant" },
    [681] = { "plant", "Leaf" },

    [150] = { "ore", "Ore" },              [158] = { "ore", "Blue crystal" },
    [159] = { "ore", "Scalecinder" },      [162] = { "ore", "Glimmercoal" },
    [415] = { "ore", "Copper ore" },       [454] = { "ore", "Copperstone" },
    [455] = { "ore", "Southron iron" },    [456] = { "ore", "Fuligin ore" },
    [457] = { "ore", "Whitecobble" },      [458] = { "ore", "Sunstone" },
    [461] = { "ore", "Glymercole" },       [711] = { "ore", "Ore" },
    [712] = { "ore", "Ore" },              [713] = { "ore", "Ore" },
    [714] = { "ore", "Ore" },              [715] = { "ore", "Ore" },

    [151] = { "other", "Bones" },          [152] = { "other", "Debris" },
    [154] = { "other", "Tree bark" },      [155] = { "other", "Tree bark" },
    [156] = { "other", "Tree bark" },      [157] = { "other", "Tree bark" },
    [459] = { "other", "Tree bark" },      [160] = { "other", "Fish" },
    [161] = { "other", "Golden trove beetle" },
    [682] = { "other", "Bones" },  [683] = { "other", "Bones" },  [684] = { "other", "Bones" },
    [685] = { "other", "Bones" },  [686] = { "other", "Bones" },
    [687] = { "other", "Debris" }, [688] = { "other", "Debris" }, [689] = { "other", "Debris" },
    [690] = { "other", "Debris" }, [691] = { "other", "Debris" },
}
local IGNORED_GATHER = { [737] = true } -- gm82_008 "Empty"

-- Detailed icon per gatherable name (anything missing uses its category's icon).
local ICON_BY_NAME = {
    ["Sunbloom"] = "flower", ["Noonbloom"] = "flower", ["Moonglow"] = "flower",
    ["Grandpetal"] = "flower", ["Goldthistle"] = "flower", ["Morningtide"] = "flower",
    ["Cranberry"] = "fruit", ["Grapes"] = "fruit", ["Apple"] = "fruit", ["Quince"] = "fruit", ["Fig"] = "fruit",
    ["Harspud"] = "root",
    ["Tree bark"] = "bark", ["Bones"] = "bones", ["Debris"] = "debris", ["Fish"] = "fish",
    ["Golden trove beetle"] = "beetle",
}
local ICON_BY_CATEGORY = {
    corpse = "skull", plant = "leaf", ore = "crystal", other = "debris", item = "sack",
    token = "token", chest = "chest", -- image icons only; the built-in set draws these as simple shapes
}

-- Loose item pickups (gm82_000 family, class app.Gm82_000 with an ItemFallController).
-- NickCore labels these "Coin purse", but the game uses them for items lying around.
local LOOSE_ITEM_IDS = { [163] = true, [164] = true, [165] = true }
local LOOSE_ITEM_TYPE = "app.Gm82_000"

-- Seeker's Token: gm82_036, class app.Gm82_036 (as read by dd2_map).
local TOKEN_ID = 167
local TOKEN_TYPE = "app.Gm82_036"

local CHEST_NAMES = {
    [10] = "Chest", [692] = "Chest",
    [11] = "Fancy chest", [693] = "Fancy chest",
    [12] = "Ornate chest", [694] = "Ornate chest", [465] = "Ornate chest",
    [495] = "Frozen chest", [653] = "Sphinx chest",
}

-- ===== Safe SDK helpers =====

local function safe_call(object, method, ...)
    if not object then return nil end
    local args = { ... }
    local ok, value = pcall(function() return object:call(method, table.unpack(args)) end)
    if ok then return value end
    return nil
end

local function safe_field(object, name)
    if not object then return nil end
    local ok, value = pcall(function() return object:get_field(name) end)
    if ok then return value end
    return nil
end

local function is_live(object)
    if not object then return false end
    if sdk.is_managed_object then
        local ok, result = pcall(sdk.is_managed_object, object)
        if not ok or result ~= true then return false end
    end
    return true
end

local function object_position(component)
    local game_object = safe_call(component, "get_GameObject")
    if not game_object then return nil, nil end
    local transform = safe_call(game_object, "get_Transform")
    local position = transform and safe_call(transform, "get_Position")
    return position, game_object
end

local function get_player_position()
    local manager = sdk.get_managed_singleton("app.CharacterManager")
    local character = manager and safe_call(manager, "get_ManualPlayer")
    local game_object = character and safe_call(character, "get_GameObject")
    local transform = game_object and safe_call(game_object, "get_Transform")
    return transform and safe_call(transform, "get_Position")
end

local function get_camera_position(fallback)
    local camera = sdk.get_primary_camera and sdk.get_primary_camera()
    local go = camera and safe_call(camera, "get_GameObject")
    local tf = go and safe_call(go, "get_Transform")
    return (tf and safe_call(tf, "get_Position")) or fallback
end

local scene_manager_type = sdk.find_type_definition("via.SceneManager")

local function get_scene()
    local manager = sdk.get_native_singleton("via.SceneManager")
    if not manager or not scene_manager_type then return nil end
    local ok, scene = pcall(sdk.call_native_func, manager, scene_manager_type, "get_CurrentScene()")
    if ok then return scene end
    return nil
end

-- Every loaded component of a type, as a Lua array (empty on failure).
local function find_components(type_name)
    local scene = get_scene()
    if not scene then return {} end
    local ok_type, type_object = pcall(sdk.typeof, type_name)
    if not ok_type or not type_object then return {} end
    local array = safe_call(scene, "findComponents(System.Type)", type_object)
    if not array then return {} end
    local ok, elements = pcall(function() return array:get_elements() end)
    return (ok and elements) or {}
end

local function list_items(list)
    local out = {}
    local count = safe_call(list, "get_Count")
    if type(count) ~= "number" then return out end
    for i = 0, math.min(count, 4096) - 1 do
        local item = safe_call(list, "get_Item", i)
        if item then out[#out + 1] = item end
    end
    return out
end

-- Localised item name from an item ID, via the game's own GUI lookup (the same
-- static method dd2_map uses). Cached; nil when the ID has no name.
local item_name_method = nil
local item_name_cache = {}
local function item_name(id)
    if type(id) ~= "number" or id <= 0 or id > 0x7FFFFFFF then return nil end
    local cached = item_name_cache[id]
    if cached ~= nil then return cached or nil end
    if item_name_method == nil then
        local td = sdk.find_type_definition("app.GUIBase")
        item_name_method = (td and td:get_method("getItemName(System.Int32)")) or false
    end
    local name = nil
    if item_name_method then
        local ok, value = pcall(function() return item_name_method:call(nil, id) end)
        if ok and type(value) == "string" and value ~= "" and not value:find("^%s*$") then name = value end
    end
    item_name_cache[id] = name or false
    return name
end

-- Loose item (Gm82_000): ItemId holds what it gives, e.g. Lantern Oil or "1 G".
local function loose_item_name(item)
    local name = item_name(safe_field(item, "ItemId"))
    if name and name:match("^%d+%s*G$") then return "Gold" end -- coin pouches are named "1 G"
    return name or "Item"
end

local function dist_sq(a, b)
    local dx, dy, dz = a.x - b.x, a.y - b.y, a.z - b.z
    return dx * dx + dy * dy + dz * dz
end

-- ===== Availability checks =====

-- Gathering spot. Two signals, either one means "already harvested":
--   * GimmickBase.IsBroken: set for some spot types (beetles, cranberries...).
--   * GatherContext.Num: harvests left once IsInit is true. 0 = picked clean.
--     Harspud, bark and debris only report harvesting this way.
-- Before IsInit the spot is still loading; hide it by default so markers
-- don't flash on spots that turn out to be empty a moment later.
local function gather_state(gimmick)
    local detail = {}
    detail.broken = safe_call(gimmick, "get_IsBroken")
    local context = safe_field(gimmick, "GatherContext")
    if context then
        detail.init = safe_call(context, "get_IsInit")
        detail.num = safe_call(context, "get_Num")
    end

    if detail.broken == true then return false, "broken", detail end
    if detail.init == true and type(detail.num) == "number" then
        if detail.num > 0 then return true, "count > 0", detail end
        return false, "count 0", detail
    end
    return settings.show_uninitialized, "loading", detail
end

local function gather_available(gimmick)
    local available = gather_state(gimmick)
    return available
end

-- Chest: ItemContext.IsPick is set once the chest has been looted.
local function chest_available(chest)
    local context = safe_field(chest, "ItemContext")
    local picked = context and safe_call(context, "get_IsPick")
    if picked == true then return false end
    if picked == false then return true end
    -- Fallback used by GPO's ChestRespawn: state 3 = opened.
    return safe_call(chest, "get_NowState") ~= 3
end

-- Loose item: how Gm82_000 reports "picked up" isn't confirmed yet, so check
-- every plausible signal. Any one saying "taken" hides the marker.
local function item_state(item)
    local detail = {}
    local context = safe_field(item, "ItemContext")
    if context then detail.is_pick = safe_call(context, "get_IsPick") end
    detail.get_bit = safe_call(item, "get_IsGetFreeBit")
    detail.broken = safe_call(item, "get_IsBroken")
    local _, go = object_position(item)
    detail.draw_self = go and safe_call(go, "get_DrawSelf")

    if detail.is_pick == true then return false, "picked", detail end
    if detail.get_bit == true then return false, "get bit", detail end
    if detail.broken == true then return false, "broken", detail end
    if detail.draw_self == false then return false, "hidden", detail end
    return true, "present", detail
end

local function item_available(item)
    local available = item_state(item)
    return available
end

-- Seeker's Token: dd2_map treats Gm82_036.get_IsGetFreeBit() == true as collected.
local function token_state(token)
    local detail = {}
    detail.get_bit = safe_call(token, "get_IsGetFreeBit")
    detail.broken = safe_call(token, "get_IsBroken")
    local _, go = object_position(token)
    detail.draw_self = go and safe_call(go, "get_DrawSelf")
    if detail.get_bit == true then return false, "collected", detail end
    if detail.broken == true then return false, "broken", detail end
    if detail.draw_self == false then return false, "hidden", detail end
    return true, "present", detail
end

local function token_available(token)
    local available = token_state(token)
    return available
end

-- Enemy corpse (logic from CorpseLootMarker): the corpse's
-- SearchDeadBodyInteractController reports IsEnablePickup while it has loot.
local function corpse_available(controller)
    return safe_call(controller, "get_IsEnablePickup") == true
end

local function corpse_position(controller)
    local character = safe_field(controller, "Chara") or safe_call(controller, "get_Chara")
    local game_object = character and safe_call(character, "get_GameObject")
    game_object = game_object or safe_call(controller, "get_GameObject")
    local transform = game_object and safe_call(game_object, "get_Transform")
    if transform then
        local root = safe_call(transform, "getJointByName", "root")
        local position = (root and safe_call(root, "get_Position")) or safe_call(transform, "get_Position")
        if position then return position end
    end
    local interactive = safe_field(controller, "InteractiveObject")
    return interactive and safe_call(interactive, "getInteractPointPosition", 0) or nil
end

local function get_component(game_object, type_name)
    local ok, type_object = pcall(sdk.typeof, type_name)
    if not ok or not type_object then return nil end
    return safe_call(game_object, "getComponent(System.Type)", type_object)
        or safe_call(game_object, "getComponent", type_object)
end

-- From CorpseLootMarker: an enemy counts as dead when its HitController HP is 0.
local function enemy_is_alive(enemy, game_object)
    local character = safe_field(enemy, "_Chara") or get_component(game_object, "app.Character")
    local hit = get_component(game_object, "app.HitController")
    if not hit and character then hit = safe_field(character, "<Hit>k__BackingField") end
    if not hit then return true end
    local hp = safe_call(hit, "get_Hp")
    return type(hp) ~= "number" or hp > 0
end

local function is_type(object, name)
    local ok, td = pcall(function() return object:get_type_definition() end)
    if not ok or not td then return false end
    local ok2, result = pcall(function() return td:is_a(name) end)
    return ok2 and result == true
end

-- is_type, cached by the object's class name (one class lookup per object
-- instead of a full is_a check every scan).
local is_a_cache = {}
local function is_type_cached(object, name)
    local ok, td = pcall(function() return object:get_type_definition() end)
    if not ok or not td then return false end
    local ok_name, class_name = pcall(function() return td:get_full_name() end)
    if not ok_name then return false end
    local key = class_name .. "|" .. name
    local cached = is_a_cache[key]
    if cached == nil then
        local ok_is, result = pcall(function() return td:is_a(name) end)
        cached = ok_is and result == true
        is_a_cache[key] = cached
    end
    return cached
end

-- ===== Tracking =====

local tracked = {}      -- array of { object, kind, category, name, pos, available, checked_at }
local stats = { found = {}, available = {} } -- per-category counts for the menu summary
local corpse_watch = {} -- corpse controller -> os.clock() when the death hook saw it
local known_corpses = {} -- address -> { controller, since, was_lootable }, kept until looted/unloaded

-- Stable identity for a managed object (its address), so the same corpse seen
-- through different sources/wrappers is only tracked once.
local function object_key(object)
    local ok, address = pcall(function() return object:get_address() end)
    if ok and address then return address end
    return object
end
local next_scan_at = 0
local force_scan = false

local function reset_stats()
    for _, cat in ipairs(CATEGORY_ORDER) do stats.found[cat] = 0; stats.available[cat] = 0 end
end
reset_stats()

local function add_entry(list, object, kind, category, name, pos, available)
    list[#list + 1] = {
        object = object, kind = kind, category = category, name = name,
        icon = ICON_BY_NAME[name] or ICON_BY_CATEGORY[category],
        pos = pos, available = available, checked_at = os.clock(),
    }
    stats.found[category] = stats.found[category] + 1
    if available then stats.available[category] = stats.available[category] + 1 end
end

local function scan(player_pos)
    local list = {}
    reset_stats()

    local max_range = settings.marker_range or defaults.marker_range
    for _, key in ipairs(CATEGORY_ORDER) do
        local cat = settings.categories[key]
        if cat and cat.enabled and cat.range then max_range = math.max(max_range, cat.range) end
    end
    local scan_range = max_range + 25.0
    local scan_range_sq = scan_range * scan_range

    -- Gathering spots (plants, ore, bark, bones, debris, beetles...).
    -- Scan every gimmick and pick gatherables by GimmickID, because not every
    -- gatherable uses the Gm82_009 class. Fall back to Gm82_009 alone if the
    -- base-class search returns nothing.
    local gimmicks = find_components("app.GimmickBase")
    local fallback = #gimmicks == 0
    if fallback then gimmicks = find_components("app.Gm82_009") end

    for _, gimmick in ipairs(gimmicks) do
        local id = safe_field(gimmick, "GimmickId")
        if id == TOKEN_ID or (type(id) == "number" and not GATHER[id] and not LOOSE_ITEM_IDS[id] and is_type(gimmick, TOKEN_TYPE)) then
            local pos, go = object_position(gimmick)
            if pos and dist_sq(pos, player_pos) <= scan_range_sq and safe_call(go, "get_Active") ~= false then
                add_entry(list, gimmick, "token", "token", "Seeker's Token", pos, token_available(gimmick))
            end
        elseif type(id) == "number" and (LOOSE_ITEM_IDS[id] or (not GATHER[id] and is_type(gimmick, LOOSE_ITEM_TYPE))) then
            local pos, go = object_position(gimmick)
            if pos and dist_sq(pos, player_pos) <= scan_range_sq and safe_call(go, "get_Active") ~= false then
                add_entry(list, gimmick, "item", "item", loose_item_name(gimmick), pos, item_available(gimmick))
            end
        elseif type(id) == "number" and not IGNORED_GATHER[id] then
            local info = GATHER[id]
            if not info and fallback then info = { "other", "Gatherable" } end
            if info then
                local pos, go = object_position(gimmick)
                if pos and dist_sq(pos, player_pos) <= scan_range_sq and safe_call(go, "get_Active") ~= false then
                    add_entry(list, gimmick, "gather", info[1], info[2], pos, gather_available(gimmick))
                end
            end
        end
    end

    -- Enemy corpses, from three sources:
    --   * the game's enemy list: dead enemies' corpse controllers (CorpseLootMarker's method)
    --   * a scene search for corpse controllers
    --   * the death hook's watch list: corpses set up for looting but maybe not
    --     lootable yet, kept for up to 10s until they are
    local now = os.clock()
    local corpse_candidates = {}

    local enemy_manager = sdk.get_managed_singleton("app.EnemyManager")
    local enemy_list = enemy_manager and safe_field(enemy_manager, "_EnemyList")
    local enemies = enemy_list and safe_field(enemy_list, "_items")
    local ok_enemies, enemy_elements = pcall(function() return enemies and enemies:get_elements() end)
    if not ok_enemies or not enemy_elements then
        ok_enemies, enemy_elements = pcall(function()
            local out = {}
            for _, e in pairs(enemies) do out[#out + 1] = e end
            return out
        end)
    end
    for _, enemy in ipairs((ok_enemies and enemy_elements) or {}) do
        local game_object = safe_call(enemy, "get_GameObject")
        if game_object and safe_call(game_object, "get_Active") ~= false and not enemy_is_alive(enemy, game_object) then
            local controller = get_component(game_object, "app.SearchDeadBodyInteractController")
            if controller then corpse_candidates[#corpse_candidates + 1] = controller end
        end
    end
    for _, controller in ipairs(find_components("app.SearchDeadBodyInteractController")) do
        corpse_candidates[#corpse_candidates + 1] = controller
    end
    local fresh = {}
    for controller in pairs(corpse_watch) do
        corpse_candidates[#corpse_candidates + 1] = controller
        fresh[controller] = true
    end
    corpse_watch = {}

    -- Remember every corpse any source has seen. Dead enemies can drop off the
    -- enemy list and the scene search may miss them, so a corpse must not depend
    -- on being re-found every scan. Keyed by address so one corpse = one marker.
    -- Only fresh kills (from the death hook) get a grace period to become
    -- lootable; anything else that isn't lootable now (already looted) is skipped.
    for _, controller in ipairs(corpse_candidates) do
        if is_live(controller) then
            local key = object_key(controller)
            local known = known_corpses[key]
            if not known then
                if fresh[controller] or corpse_available(controller) then
                    known_corpses[key] = { controller = controller, since = now, was_lootable = false }
                end
            elseif fresh[controller] then
                known.since = now
            end
        end
    end

    local waiting = false
    for key, known in pairs(known_corpses) do
        local controller = known.controller
        local pickup = is_live(controller) and safe_call(controller, "get_IsEnablePickup") or nil
        if pickup == true then
            known.was_lootable = true
            local pos = corpse_position(controller)
            if pos and dist_sq(pos, player_pos) <= scan_range_sq then
                add_entry(list, controller, "corpse", "corpse", "Corpse", pos, true)
            end
        elseif not is_live(controller)
            or (known.was_lootable and pickup == false)   -- looted
            or now - known.since > 30.0 then              -- never became lootable
            known_corpses[key] = nil
        else
            waiting = true                                 -- fresh corpse, not lootable yet
        end
    end
    -- Keep rescanning quickly while a fresh corpse is waiting to become lootable.
    if waiting then next_scan_at = math.min(next_scan_at, now + 0.5) end

    -- Chests: the game's treasure-box list only covers some chests (dd2_map notes
    -- this too), so always merge it with every chest-type gimmick from the scene
    -- scan, removing duplicates by position.
    local chests = {}
    local manager = sdk.get_managed_singleton("app.GimmickManager")
    local box_list = manager and safe_call(manager, "get_TreasureBoxGimmicks")
    local from_list = box_list and list_items(box_list) or {}
    for _, chest in ipairs(from_list) do chests[#chests + 1] = chest end
    local from_scene = 0
    for _, gimmick in ipairs(gimmicks) do
        local id = safe_field(gimmick, "GimmickId")
        if (type(id) == "number" and CHEST_NAMES[id]) or is_type_cached(gimmick, "app.gm80_001") then
            chests[#chests + 1] = gimmick
            from_scene = from_scene + 1
        end
    end

    local seen_chest = {}
    for _, chest in ipairs(chests) do
        local pos, go = object_position(chest)
        if pos and dist_sq(pos, player_pos) <= scan_range_sq and safe_call(go, "get_Active") ~= false then
            local key = string.format("%.1f,%.1f,%.1f", pos.x, pos.y, pos.z)
            if not seen_chest[key] then
                seen_chest[key] = true
                local id = safe_field(chest, "GimmickId")
                local name = (type(id) == "number" and CHEST_NAMES[id]) or "Chest"
                add_entry(list, chest, "chest", "chest", name, pos, chest_available(chest))
            end
        end
    end
    tracked = list
end

-- Re-check a nearby entry so a harvested spot disappears right away.
local function refresh_entry(entry, now)
    if now - entry.checked_at < 0.3 then return end
    entry.checked_at = now
    if not is_live(entry.object) then entry.available = false; return end
    if entry.kind == "chest" then
        entry.available = chest_available(entry.object)
    elseif entry.kind == "corpse" then
        entry.available = corpse_available(entry.object)
        entry.pos = corpse_position(entry.object) or entry.pos -- ragdolls can slide
    elseif entry.kind == "item" then
        entry.available = item_available(entry.object)
    elseif entry.kind == "token" then
        entry.available = token_available(entry.object)
    else
        entry.available = gather_available(entry.object)
    end
end

-- ===== Drawing =====

local function menu_is_open()
    if not settings.hide_in_menus then return false end
    if reframework and reframework:is_drawing_ui() then return true end
    local gui_manager = sdk.get_managed_singleton("app.GuiManager")
    if not gui_manager then return false end
    if safe_call(gui_manager, "isPausedGUI") == true then return true end
    local photo_mode = safe_field(gui_manager, "<IsDispPhotoModeAll>k__BackingField")
    return photo_mode == true
end

local function with_alpha(color, alpha)
    alpha = math.min(255, math.max(0, math.floor(alpha)))
    return (alpha << 24) | (color & 0x00FFFFFF)
end

local function darken(color, factor)
    local a = (color >> 24) & 0xFF
    local b = math.floor(((color >> 16) & 0xFF) * factor)
    local g = math.floor(((color >> 8) & 0xFF) * factor)
    local r = math.floor((color & 0xFF) * factor)
    return (a << 24) | (b << 16) | (g << 8) | r
end

-- Distance fade. `fade` is set per marker in the draw loop and every shape's
-- alpha is scaled by it through fa(), so one marker fades as a whole.
local fade = 1.0

-- 0 while closer than Fully Visible Within, rising to 1 at the edge of the range.
-- Drives both the fade and the shrinking of distant markers.
local function far_amount(dist, range)
    local start = math.max(0.0, settings.fade_distance or defaults.fade_distance)
    if dist <= start or start >= range then return 0.0 end
    return math.min(1.0, (dist - start) / (range - start))
end

local function max_opacity()
    return math.min(1.0, math.max(0.05, settings.max_opacity or defaults.max_opacity))
end

-- Opacity eases in rather than rising linearly: a marker coming into range
-- stays faint at first, then strengthens as it nears Fully Visible Within.
local function fade_factor(dist, range)
    local floor = math.min(1.0, math.max(0.0, settings.fade_min or defaults.fade_min))
    local curve = math.max(0.1, settings.fade_curve or defaults.fade_curve)
    local visible = (1.0 - far_amount(dist, range)) ^ curve
    return max_opacity() * (floor + (1.0 - floor) * visible)
end

local function fa(color)
    if fade >= 1.0 then return color end
    return (math.floor(((color >> 24) & 0xFF) * fade) << 24) | (color & 0x00FFFFFF)
end

-- Optional image icons through the REFramework Direct2D plugin (reframework-d2d).
-- Without the plugin `d2d` is nil and everything is drawn with REFramework's own
-- draw.* as before. While R.pass is set we are inside the plugin's draw callback,
-- where draw.* shapes must not be used, so the helpers below switch to d2d.*.
local R = {
    available = d2d ~= nil and d2d.register ~= nil,
    ready = false,       -- init ran and loaded at least one image
    pass = false,        -- currently inside the d2d draw callback
    images = {},         -- icon name -> { { size, image }, ... } smallest first
    tints = {},          -- icon name -> layer key (o k r g b c m y w) -> same kind of list
    image_count = 0,
    font = nil,
}

-- The mod's colours are ABGR (REFramework draw.*); d2d wants ARGB.
local function argb(c)
    return (c & 0xFF00FF00) | ((c >> 16) & 0xFF) | ((c & 0xFF) << 16)
end

local function filled_quad(x1, y1, x2, y2, x3, y3, x4, y4, color)
    color = fa(color)
    if R.pass then pcall(d2d.fill_quad, x1, y1, x2, y2, x3, y3, x4, y4, argb(color)) return end
    if draw.filled_quad and pcall(draw.filled_quad, x1, y1, x2, y2, x3, y3, x4, y4, color) then return end
    if draw.filled_rect then
        local minx, maxx = math.min(x1, x2, x3, x4), math.max(x1, x2, x3, x4)
        local miny, maxy = math.min(y1, y2, y3, y4), math.max(y1, y2, y3, y4)
        pcall(draw.filled_rect, minx, miny, maxx - minx, maxy - miny, color)
    end
end

local function ln(x1, y1, x2, y2, c, thick)
    if R.pass then pcall(d2d.line, x1, y1, x2, y2, thick or 1, argb(fa(c))) return end
    pcall(draw.line, x1, y1, x2, y2, fa(c))
end

local function circ(x, y, r, c, segs)
    if R.pass then pcall(d2d.fill_circle, x, y, r, argb(fa(c))) return end
    if draw.filled_circle and pcall(draw.filled_circle, x, y, r, fa(c), segs or 14) then return end
    filled_quad(x, y - r, x + r, y, x, y + r, x - r, y, c)
end

local function ring(x, y, r, c, segs, thick)
    if R.pass then pcall(d2d.circle, x, y, r, thick or 1, argb(fa(c))) return end
    if draw.outline_circle then pcall(draw.outline_circle, x, y, r, fa(c), segs or 18) end
end

local function outline_quad(x1, y1, x2, y2, x3, y3, x4, y4, color, thick)
    ln(x1, y1, x2, y2, color, thick)
    ln(x2, y2, x3, y3, color, thick)
    ln(x3, y3, x4, y4, color, thick)
    ln(x4, y4, x1, y1, color, thick)
end

-- A distinct shape per category so markers read without relying on color alone:
-- corpse = framed diamond, token = four-point star, plant = circle, ore = diamond,
-- other = small diamond, item = ring, chest = square.
local function draw_marker(category, x, y, s, color)
    local edge = darken(color, 0.35)
    local shadow = with_alpha(0x00000000, 150)

    if category == "token" then
        local long, short = s * 1.7, s * 0.45
        -- shadow, then a tall and a wide thin diamond crossing to form a star
        filled_quad(x, y - long - 2, x + short + 2, y, x, y + long + 2, x - short - 2, y, shadow)
        filled_quad(x - long - 2, y, x, y - short - 2, x + long + 2, y, x, y + short + 2, shadow)
        filled_quad(x, y - long, x + short, y, x, y + long, x - short, y, color)
        filled_quad(x - long, y, x, y - short, x + long, y, x, y + short, color)
        outline_quad(x, y - long, x + short, y, x, y + long, x - short, y, edge)
        outline_quad(x - long, y, x, y - short, x + long, y, x, y + short, edge)
        if draw.filled_circle then circ(x, y, s * 0.35, with_alpha(0x00FFFFFF, 220), 10) end
        return
    end

    if category == "corpse" then
        -- Gold frame around a dark centre with a small gold gem, a lighter take
        -- on CorpseLootMarker's ornate frame.
        local r = s * 1.35
        filled_quad(x, y - r - 2, x + r + 2, y, x, y + r + 2, x - r - 2, y, shadow)
        filled_quad(x, y - r, x + r, y, x, y + r, x - r, y, color)
        local i = r * 0.62
        filled_quad(x, y - i, x + i, y, x, y + i, x - i, y, with_alpha(darken(color, 0.12), 235))
        local g = r * 0.3
        filled_quad(x, y - g, x + g, y, x, y + g, x - g, y, color)
        outline_quad(x, y - r, x + r, y, x, y + r, x - r, y, edge)
        return
    end

    if category == "item" and draw.filled_circle then
        circ(x, y, s * 1.15, shadow, 16)
        circ(x, y, s * 0.95, color, 16)
        circ(x, y, s * 0.5, with_alpha(darken(color, 0.25), 230), 12)
        ring(x, y, s * 0.95, edge, 16)
        return
    end

    if category == "plant" and draw.filled_circle then
        circ(x, y, s * 1.25, shadow, 16)
        circ(x, y, s, color, 16)
        ring(x, y, s, edge, 16)
        circ(x - s * 0.3, y - s * 0.3, s * 0.3, with_alpha(0x00FFFFFF, 120), 8)
        return
    end

    if category == "chest" then
        local h = s * 0.9
        filled_quad(x - h - 2, y - h - 2, x + h + 2, y - h - 2, x + h + 2, y + h + 2, x - h - 2, y + h + 2, shadow)
        filled_quad(x - h, y - h, x + h, y - h, x + h, y + h, x - h, y + h, color)
        outline_quad(x - h, y - h, x + h, y - h, x + h, y + h, x - h, y + h, edge)
        ln(x - h, y - h * 0.15, x + h, y - h * 0.15, edge) -- lid seam
        return
    end

    local r = (category == "other") and s * 0.85 or s * 1.2
    filled_quad(x, y - r - 2, x + r + 2, y, x, y + r + 2, x - r - 2, y, shadow)
    filled_quad(x, y - r, x + r, y, x, y + r, x - r, y, color)
    outline_quad(x, y - r, x + r, y, x, y + r, x - r, y, edge)
end

-- ===== Detailed icons =====
-- Each icon is built from REFramework's basic shapes, centred on (x, y), with
-- s as the unit size. They sit on a dark round badge so they read anywhere.

local function lighten(color, t)
    local a = (color >> 24) & 0xFF
    local b, g, r = (color >> 16) & 0xFF, (color >> 8) & 0xFF, color & 0xFF
    b = math.floor(b + (255 - b) * t); g = math.floor(g + (255 - g) * t); r = math.floor(r + (255 - r) * t)
    return (a << 24) | (b << 16) | (g << 8) | r
end

local function tri(x1, y1, x2, y2, x3, y3, c)
    filled_quad(x1, y1, x2, y2, x3, y3, x3, y3, c)
end

local function rect(x, y, w, h, c)
    filled_quad(x, y, x + w, y, x + w, y + h, x, y + h, c)
end

-- A thick line as a thin quad, for bones and stems.
local function bar(x1, y1, x2, y2, w, c)
    local dx, dy = x2 - x1, y2 - y1
    local len = math.sqrt(dx * dx + dy * dy)
    if len < 0.01 then return end
    local px, py = -dy / len * w * 0.5, dx / len * w * 0.5
    filled_quad(x1 + px, y1 + py, x2 + px, y2 + py, x2 - px, y2 - py, x1 - px, y1 - py, c)
end

local ICONS = {}

function ICONS.skull(x, y, s, c, dark)
    circ(x, y - 0.18 * s, 0.82 * s, c)
    rect(x - 0.48 * s, y + 0.3 * s, 0.96 * s, 0.55 * s, c)
    circ(x - 0.33 * s, y - 0.18 * s, 0.25 * s, dark)
    circ(x + 0.33 * s, y - 0.18 * s, 0.25 * s, dark)
    tri(x, y + 0.08 * s, x - 0.12 * s, y + 0.32 * s, x + 0.12 * s, y + 0.32 * s, dark)
    for _, tx in ipairs({ -0.24, 0.0, 0.24 }) do
        ln(x + tx * s, y + 0.5 * s, x + tx * s, y + 0.85 * s, dark)
    end
end

function ICONS.leaf(x, y, s, c, dark)
    local ax, ay, cx, cy, w = x - 0.8 * s, y + 0.8 * s, x + 0.85 * s, y - 0.85 * s, 0.5 * s
    filled_quad(ax, ay, x - w, y - w, cx, cy, x + w, y + w, c)
    ln(ax, ay, cx, cy, dark)                                   -- midrib
    ln(x - 0.2 * s, y + 0.2 * s, x - 0.45 * s, y - 0.2 * s, dark) -- veins
    ln(x + 0.2 * s, y - 0.2 * s, x + 0.45 * s, y + 0.2 * s, dark)
    bar(ax, ay, x - 1.1 * s, y + 1.1 * s, 0.14 * s, darken(c, 0.6)) -- stem
end

function ICONS.flower(x, y, s, c, dark)
    bar(x, y + 0.3 * s, x, y + 1.15 * s, 0.14 * s, darken(c, 0.55))
    for i = 0, 4 do
        local a = -math.pi / 2 + i * (2 * math.pi / 5)
        circ(x + math.cos(a) * 0.52 * s, y + math.sin(a) * 0.52 * s, 0.36 * s, c)
    end
    circ(x, y, 0.3 * s, 0xFF30D0FF) -- yellow-orange centre (ABGR)
    ring(x, y, 0.3 * s, dark)
end

function ICONS.fruit(x, y, s, c, dark)
    bar(x, y - 0.55 * s, x + 0.25 * s, y - 1.1 * s, 0.12 * s, darken(c, 0.5)) -- stem
    tri(x + 0.15 * s, y - 0.85 * s, x + 0.75 * s, y - 1.0 * s, x + 0.35 * s, y - 0.6 * s, darken(c, 0.75)) -- leaf
    local berry = lighten(c, 0.1)
    for _, p in ipairs({ { -0.38, 0.25 }, { 0.38, 0.25 }, { 0.0, -0.3 } }) do
        circ(x + p[1] * s, y + p[2] * s, 0.45 * s, berry)
        ring(x + p[1] * s, y + p[2] * s, 0.45 * s, dark)
        circ(x + (p[1] - 0.15) * s, y + (p[2] - 0.15) * s, 0.11 * s, with_alpha(0x00FFFFFF, 200))
    end
end

function ICONS.root(x, y, s, c, dark)
    local tuber = 0xFF4A7EB0 -- earthy brown (ABGR)
    circ(x - 0.15 * s, y + 0.25 * s, 0.62 * s, tuber)
    circ(x + 0.35 * s, y + 0.1 * s, 0.48 * s, tuber)
    circ(x - 0.3 * s, y + 0.1 * s, 0.08 * s, dark)
    circ(x + 0.25 * s, y + 0.35 * s, 0.08 * s, dark)
    for _, dx in ipairs({ -0.35, 0.0, 0.35 }) do                -- leafy top
        bar(x, y - 0.3 * s, x + dx * s * 1.6, y - 1.05 * s, 0.16 * s, c)
    end
end

local function crystal(x, y, s, c, dark)
    local T, B = { x, y - s }, { x, y + 0.9 * s }
    local UR, LR = { x + 0.42 * s, y - 0.45 * s }, { x + 0.42 * s, y + 0.55 * s }
    local UL, LL = { x - 0.42 * s, y - 0.45 * s }, { x - 0.42 * s, y + 0.55 * s }
    filled_quad(T[1], T[2], UR[1], UR[2], LR[1], LR[2], B[1], B[2], darken(c, 0.8))
    filled_quad(T[1], T[2], B[1], B[2], LL[1], LL[2], UL[1], UL[2], lighten(c, 0.25))
    outline_quad(T[1], T[2], UR[1], UR[2], LR[1], LR[2], B[1], B[2], dark)
    outline_quad(T[1], T[2], B[1], B[2], LL[1], LL[2], UL[1], UL[2], dark)
end

function ICONS.crystal(x, y, s, c, dark)
    crystal(x - 0.62 * s, y + 0.35 * s, 0.55 * s, darken(c, 0.85), dark)
    crystal(x + 0.62 * s, y + 0.42 * s, 0.45 * s, darken(c, 0.85), dark)
    crystal(x, y - 0.05 * s, 0.95 * s, c, dark)
end

function ICONS.bark(x, y, s, c, dark)
    local wood = 0xFF3A6A9A -- brown (ABGR)
    rect(x - 1.0 * s, y - 0.42 * s, 1.5 * s, 0.84 * s, wood)
    ln(x - 0.9 * s, y - 0.12 * s, x + 0.3 * s, y - 0.12 * s, dark)
    ln(x - 0.8 * s, y + 0.18 * s, x + 0.4 * s, y + 0.18 * s, dark)
    circ(x + 0.5 * s, y, 0.44 * s, lighten(wood, 0.45))
    ring(x + 0.5 * s, y, 0.44 * s, dark)
    ring(x + 0.5 * s, y, 0.22 * s, dark)
end

function ICONS.bones(x, y, s, c, dark)
    local bone = 0xFFD8EEF4 -- bone white (ABGR)
    local x1, y1, x2, y2 = x - 0.7 * s, y + 0.7 * s, x + 0.7 * s, y - 0.7 * s
    bar(x1, y1, x2, y2, 0.28 * s, bone)
    -- two knobs at each end, offset perpendicular to the (1, -1) bone direction
    local k = 0.17 * s
    for _, e in ipairs({ { x1, y1 }, { x2, y2 } }) do
        circ(e[1] - k, e[2] - k, 0.24 * s, bone)
        circ(e[1] + k, e[2] + k, 0.24 * s, bone)
    end
    ln(x1 + 0.2 * s, y1 - 0.2 * s, x2 - 0.2 * s, y2 + 0.2 * s, with_alpha(darken(bone, 0.6), 160))
end

function ICONS.debris(x, y, s, c, dark)
    local stones = { { -0.5, 0.35, 0.48 }, { 0.5, 0.4, 0.42 }, { 0.0, -0.3, 0.52 } }
    for i, st in ipairs(stones) do
        local cx, cy, r = x + st[1] * s, y + st[2] * s, st[3] * s
        local shade = (i == 3) and c or darken(c, 0.8)
        filled_quad(cx - r, cy - r * 0.3, cx - r * 0.2, cy - r, cx + r, cy - r * 0.4, cx + r * 0.6, cy + r * 0.8, shade)
        tri(cx - r, cy - r * 0.3, cx + r * 0.6, cy + r * 0.8, cx - r * 0.6, cy + r * 0.7, shade)
        outline_quad(cx - r, cy - r * 0.3, cx - r * 0.2, cy - r, cx + r, cy - r * 0.4, cx + r * 0.6, cy + r * 0.8, dark)
    end
end

function ICONS.fish(x, y, s, c, dark)
    tri(x + 0.3 * s, y, x + 1.05 * s, y - 0.6 * s, x + 1.05 * s, y + 0.6 * s, darken(c, 0.8)) -- tail
    tri(x - 0.2 * s, y - 0.45 * s, x + 0.25 * s, y - 0.75 * s, x + 0.35 * s, y - 0.3 * s, darken(c, 0.8)) -- fin
    circ(x - 0.1 * s, y, 0.55 * s, c)                                               -- body
    filled_quad(x - 1.0 * s, y, x - 0.35 * s, y - 0.5 * s, x - 0.1 * s, y, x - 0.35 * s, y + 0.5 * s, c) -- head
    circ(x - 0.62 * s, y - 0.1 * s, 0.1 * s, dark)                                  -- eye
    ln(x - 0.35 * s, y - 0.32 * s, x - 0.35 * s, y + 0.32 * s, dark)                -- gill
end

function ICONS.beetle(x, y, s, c, dark)
    local gold = 0xFF20C8FF -- trove-beetle gold (ABGR)
    for _, side in ipairs({ -1, 1 }) do
        for _, ly in ipairs({ -0.15, 0.2, 0.55 }) do
            ln(x, y + ly * s, x + side * 0.95 * s, y + (ly + 0.15) * s, dark)
        end
    end
    circ(x, y + 0.18 * s, 0.68 * s, gold)
    circ(x, y - 0.65 * s, 0.3 * s, darken(gold, 0.6))
    ln(x, y - 0.45 * s, x, y + 0.85 * s, dark)
    ring(x, y + 0.18 * s, 0.68 * s, dark)
    circ(x - 0.25 * s, y - 0.05 * s, 0.12 * s, with_alpha(0x00FFFFFF, 190))
end

function ICONS.sack(x, y, s, c, dark)
    circ(x, y + 0.28 * s, 0.72 * s, c)
    rect(x - 0.24 * s, y - 0.55 * s, 0.48 * s, 0.3 * s, c)
    tri(x - 0.5 * s, y - 0.9 * s, x + 0.5 * s, y - 0.9 * s, x, y - 0.5 * s, c)
    bar(x - 0.3 * s, y - 0.45 * s, x + 0.3 * s, y - 0.45 * s, 0.12 * s, dark) -- tie
    ring(x, y + 0.28 * s, 0.72 * s, dark)
    circ(x - 0.25 * s, y + 0.05 * s, 0.12 * s, with_alpha(0x00FFFFFF, 170))
end

local function draw_icon(icon, x, y, s, color)
    local fn = ICONS[icon]
    if not fn then return false end
    local badge = s * 1.6
    circ(x, y, badge + 1.5, with_alpha(0x00000000, 110))
    circ(x, y, badge, with_alpha(0x00201810, 190))
    ring(x, y, badge, with_alpha(color, 220))
    fn(x, y, s, color, with_alpha(0x00101010, 235))
    return true
end

-- ===== Image icons (Direct2D) =====
-- A parchment-gold glyph (PNG, see tools/) on a dark plate. The plate's rim is
-- drawn in the category's colour and its shape differs per category, so the
-- colour pickers still work and kinds stay distinguishable at a glance:
-- corpse = diamond, chest = square, item = rounded square, token = circle with
-- compass points, everything gathered = circle.

local PLATE = 0x000C1218    -- ABGR: warm near-black
local HAIRLINE = 0x004A7C9C -- ABGR: dim gold, inside the coloured rim
local FRAME_BY_CATEGORY = { corpse = "diamond", chest = "square", item = "rounded", token = "token" }

local function pick_image(set, px)
    for _, v in ipairs(set) do
        if v[1] >= px then return v[2] end
    end
    return set[#set][2]
end

-- Returns the distance from the marker's centre to its lower edge (for the
-- label), or false when this icon has no image so the caller can fall back.
local function draw_image_icon(entry, x, y, s, color)
    local set = R.images[entry.icon]
    if not set then return false end

    local frame = FRAME_BY_CATEGORY[entry.category]
    local r = s * 1.6                       -- same footprint as the built-in badge
    local rim = math.max(1.5, r * 0.11)
    local shadow = with_alpha(0x00000000, 120)
    local plate = with_alpha(PLATE, 215)
    local edge = with_alpha(color, 235)
    local hair = with_alpha(HAIRLINE, 150)
    local glyph, bottom = r * 0.74, r       -- glyph half-size; lower edge of the frame

    if frame == "diamond" then
        local d = r * 1.3
        bottom, glyph = d, r * 0.70
        filled_quad(x, y - d - 2, x + d + 2, y, x, y + d + 2, x - d - 2, y, shadow)
        filled_quad(x, y - d, x + d, y, x, y + d, x - d, y, plate)
        outline_quad(x, y - d, x + d, y, x, y + d, x - d, y, edge, rim)
        local i = d - rim * 1.6
        outline_quad(x, y - i, x + i, y, x, y + i, x - i, y, hair, 1)
    elseif frame == "square" or frame == "rounded" then
        local h = r * 0.94
        local corner = (frame == "rounded") and h * 0.38 or h * 0.08
        glyph = (frame == "rounded") and r * 0.68 or r * 0.74
        pcall(d2d.fill_rounded_rect, x - h - 1.5, y - h - 1.5, h * 2 + 3, h * 2 + 3, corner, corner, argb(fa(shadow)))
        pcall(d2d.fill_rounded_rect, x - h, y - h, h * 2, h * 2, corner, corner, argb(fa(plate)))
        pcall(d2d.rounded_rect, x - h, y - h, h * 2, h * 2, corner, corner, rim, argb(fa(edge)))
        local i = h - rim * 1.4
        local ic = math.max(0, corner - rim * 1.4)
        pcall(d2d.rounded_rect, x - i, y - i, i * 2, i * 2, ic, ic, 1, argb(fa(hair)))
    else
        if frame == "token" then
            -- Seeker's Tokens: larger, with compass points and a slow glow so
            -- they stand out from everything else.
            r = r * 1.2
            rim = math.max(2.0, r * 0.13)
            glyph, bottom = r * 0.74, r * 1.5
            local pulse = 0.5 + 0.5 * math.sin(os.clock() * 2.4)
            ring(x, y, r + rim * 1.6, with_alpha(color, 50 + 70 * pulse), nil, rim * 1.6)
            local tip, base, half = r * 1.5, r * 1.04, r * 0.2
            filled_quad(x, y - tip, x + half, y - base, x - half, y - base, x - half, y - base, edge)
            filled_quad(x, y + tip, x + half, y + base, x - half, y + base, x - half, y + base, edge)
            filled_quad(x - tip, y, x - base, y - half, x - base, y + half, x - base, y + half, edge)
            filled_quad(x + tip, y, x + base, y - half, x + base, y + half, x + base, y + half, edge)
        end
        circ(x, y, r + 1.5, shadow)
        circ(x, y, r, plate)
        ring(x, y, r - rim * 0.5, edge, nil, rim)
        ring(x, y, r - rim * 1.5, hair, nil, 1)
    end

    -- 6th argument (opacity) needs reframework-d2d 1.4.0+; older builds ignore it.
    pcall(d2d.image, pick_image(set, glyph * 2), x - glyph, y - glyph, glyph * 2, glyph * 2, fade + 0.0)
    return bottom
end

-- Frameless styles: just the glyph with a dark outline, no plate. d2d can only
-- change an image's opacity, not its colour, so "tinted" builds the category's
-- colour by layering flat fills in the 8 pure colours (black, white, and the
-- primaries and secondaries): any colour is a weighted mix of at most four.
local mix_cache = {}

local function tint_mix(color)
    local key = color & 0x00FFFFFF
    local mix = mix_cache[key]
    if mix then return mix end
    local ch = {
        { "r", (color & 0xFF) / 255 },
        { "g", ((color >> 8) & 0xFF) / 255 },
        { "b", ((color >> 16) & 0xFF) / 255 },
    }
    table.sort(ch, function(a, b) return a[2] > b[2] end)
    local SECONDARY = { rg = "y", gr = "y", rb = "m", br = "m", gb = "c", bg = "c" }
    local hi, mid, lo = ch[1][2], ch[2][2], ch[3][2]
    mix = {}
    for _, layer in ipairs({
        { "k", 1.0 - hi }, { "w", lo },
        { SECONDARY[ch[1][1] .. ch[2][1]], mid - lo }, { ch[1][1], hi - mid },
    }) do
        if layer[2] > 0.004 then mix[#mix + 1] = layer end
    end
    -- Biggest share last (on top): closest colour if a plugin build ignores opacity.
    table.sort(mix, function(a, b) return a[2] < b[2] end)
    mix_cache[key] = mix
    return mix
end

local function draw_frameless_icon(entry, x, y, s, color, tinted)
    local layers = R.tints[entry.icon]
    local base = R.images[entry.icon]
    if not layers or not layers.o then return false end
    if tinted then
        for _, layer in ipairs(tint_mix(color)) do
            if not layers[layer[1]] then return false end
        end
    elseif not base then
        return false
    end

    local token = entry.category == "token"
    local h = s * (token and 1.9 or 1.45)   -- glyph half-size
    local px = h * 2
    if token then
        -- Seeker's Tokens: larger, with a slow pulsing ring so they stand out.
        local pulse = 0.5 + 0.5 * math.sin(os.clock() * 2.4)
        ring(x, y, h * 1.02, with_alpha(color, 70 + 110 * pulse), nil, math.max(1.5, h * 0.09))
    end

    -- Opacity (6th argument) needs reframework-d2d 1.4.0+.
    pcall(d2d.image, pick_image(layers.o, px), x - h, y - h, px, px, fade + 0.0)
    if tinted then
        -- Layer opacities so the stack ends up as the wanted mix at `fade` overall.
        local mix = tint_mix(color)
        local through = 1.0
        local opacity = {}
        for i = #mix, 1, -1 do
            local o = math.min(1.0, fade * mix[i][2] / math.max(through, 0.001))
            opacity[i] = o
            through = through * (1.0 - o)
        end
        for i, layer in ipairs(mix) do
            pcall(d2d.image, pick_image(layers[layer[1]], px), x - h, y - h, px, px, opacity[i] + 0.0)
        end
    else
        pcall(d2d.image, pick_image(base, px), x - h, y - h, px, px, fade + 0.0)
    end
    return h * 0.92
end

-- cx is the horizontal centre of the text.
local function draw_label(text, cx, y, color)
    if R.pass then
        if not R.font then return end
        local w = #text * 6.4
        local ok, tw = pcall(R.font.measure, R.font, text)
        if ok and tw then w = tw end
        pcall(d2d.text, R.font, text, cx - w * 0.5 + 1, y + 1, 0xC0000000)
        pcall(d2d.text, R.font, text, cx - w * 0.5, y, argb(color))
        return
    end
    if not draw.text then return end
    local x = cx - #text * 3.2
    pcall(draw.text, text, x + 1, y + 1, 0xC0000000)
    pcall(draw.text, text, x, y, color)
end


-- True when markers are drawn by the Direct2D callback instead of re.on_frame.
local function images_active()
    return settings.image_icons and R.available and R.ready
end

local function update()
    if not settings.enabled then return nil end

    local player_pos = get_player_position()
    if not player_pos then return nil end

    local now = os.clock()
    if force_scan or now >= next_scan_at then
        force_scan = false
        next_scan_at = now + math.max(0.5, settings.scan_interval or defaults.scan_interval)
        scan(player_pos)
    end
    return player_pos
end

local function draw_markers(player_pos)
    if not settings.enabled or not player_pos then return end
    if menu_is_open() then return end
    local now = os.clock()

    local cam_pos = get_camera_position(player_pos)

    local range = math.max(1.0, settings.marker_range or defaults.marker_range)
    local range_sq = range * range
    local label_sq = (settings.label_range or 0) ^ 2

    for _, entry in ipairs(tracked) do
        local cat = settings.categories[entry.category]
        local d2 = dist_sq(entry.pos, player_pos)
        local cat_range_sq = (cat and cat.range) and (cat.range * cat.range) or range_sq
        if cat and cat.enabled and d2 <= cat_range_sq then
            refresh_entry(entry, now)
            if entry.available then
                local world = Vector3f.new(entry.pos.x, entry.pos.y + settings.height_offset, entry.pos.z)
                local ok, screen = pcall(draw.world_to_screen, world)
                if ok and screen then
                    local s = settings.marker_size
                    if settings.scale_with_distance then
                        local cam_dist = math.sqrt(dist_sq(entry.pos, cam_pos))
                        -- Full size out to Fully Visible Within, shrinking to 0.55x at the
                        -- edge of the range; a little bigger when very close.
                        local near = math.min(1.6, math.max(1.0, 10.0 / math.max(cam_dist, 0.1)))
                        s = s * near * (1.0 - 0.45 * far_amount(math.sqrt(d2), cat.range or range))
                    end
                    fade = cat.fade and fade_factor(math.sqrt(d2), cat.range or range) or max_opacity()
                    -- Image icons first (Direct2D pass only), then the built-in picture
                    -- icons, then simple shapes. Icons get a slightly larger unit than
                    -- simple shapes so their detail reads.
                    local bottom = false
                    if R.pass and entry.icon then
                        local style = settings.icon_style
                        if style ~= "framed" then
                            bottom = draw_frameless_icon(entry, screen.x, screen.y, s * 1.2, cat.color, style ~= "plain")
                        end
                        if not bottom then
                            bottom = draw_image_icon(entry, screen.x, screen.y, s * 1.2, cat.color)
                        end
                    end
                    if bottom then
                        s = bottom
                    else
                        local drawn = settings.detailed_icons and entry.icon
                            and draw_icon(entry.icon, screen.x, screen.y, s * 1.2, cat.color)
                        if not drawn then draw_marker(entry.category, screen.x, screen.y, s, cat.color) end
                        if drawn then s = s * 1.2 * 1.6 end -- push the label below the badge
                    end
                    fade = 1.0 -- labels stay solid

                    if d2 <= label_sq and (settings.show_names or settings.show_distance) then
                        local parts = {}
                        if settings.show_names then parts[#parts + 1] = entry.name end
                        if settings.show_distance then parts[#parts + 1] = string.format("%dm", math.floor(math.sqrt(d2) + 0.5)) end
                        local text = table.concat(parts, "  ")
                        draw_label(text, screen.x, screen.y + s + 4, 0xFFFFFFFF)
                    end
                end
            end
        end
    end
end

-- New corpses: track the moment the game sets one up for looting, then rescan
-- so its marker appears right away instead of on the next scan interval.
do
    local ok, err = pcall(function()
        local td = sdk.find_type_definition("app.SearchDeadBodyInteractController")
        local method = td and (td:get_method("setupInteractiveObject()") or td:get_method("setupInteractiveObject"))
        if not method then return end
        sdk.hook(method, function(args)
            local controller = sdk.to_managed_object(args[2])
            if controller then corpse_watch[controller] = os.clock(); force_scan = true end
        end, nil)
    end)
    if not ok then log.error(TAG .. "Corpse hook error: " .. tostring(err)) end
end

re.on_frame(function()
    local ok, err = pcall(function()
        local player_pos = update()
        if not images_active() then draw_markers(player_pos) end
    end)
    fade = 1.0
    if not ok then log.error(TAG .. tostring(err)) end
end)

-- Direct2D: load the icon images and take over drawing while they are in use.
-- init runs again after a device reset, so it rebuilds everything. An error
-- inside init would pop a message box, hence the pcalls.
local ICON_NAMES = { "skull", "token", "chest", "crystal", "sack", "debris", "leaf",
    "flower", "fruit", "root", "bark", "bones", "fish", "beetle" }
local ICON_SIZES = { 24, 48, 96 }
local TINT_LAYERS = { "o", "k", "r", "g", "b", "c", "m", "y", "w" }

if R.available then
    local ok, err = pcall(d2d.register, function()
        R.ready, R.images, R.tints, R.image_count, R.font = false, {}, {}, 0, nil
        local function load_set(pattern, ...)
            local set = {}
            for _, size in ipairs(ICON_SIZES) do
                local okl, img = pcall(d2d.Image.new, string.format(pattern, ...) .. "_" .. size .. ".png")
                if okl and img then
                    set[#set + 1] = { size, img }
                    R.image_count = R.image_count + 1
                end
            end
            return #set > 0 and set or nil
        end
        for _, name in ipairs(ICON_NAMES) do
            R.images[name] = load_set("GatherMarker/%s", name)
            local layers = {}
            for _, key in ipairs(TINT_LAYERS) do
                layers[key] = load_set("GatherMarker/tint/%s_%s", name, key)
            end
            R.tints[name] = layers
        end
        local okf, font = pcall(d2d.Font.new, "Segoe UI", 14, true)
        if okf then R.font = font end
        R.ready = R.image_count > 0
        pcall(log.info, TAG .. "Direct2D icons: " .. R.image_count .. " images loaded")
    end, function()
        if not images_active() then return end
        R.pass = true
        local okd, errd = pcall(draw_markers, get_player_position())
        R.pass = false
        fade = 1.0
        if not okd then log.error(TAG .. tostring(errd)) end
    end)
    if not ok then
        R.available = false
        log.error(TAG .. "Direct2D register failed: " .. tostring(err))
    end
end

-- ===== REFramework menu =====

-- Menu layout helpers. Every widget call goes through these so the sections
-- below read as a plain list of settings; `dirty` collects whether to save.
local dirty = false

local function tip(text)
    if not text or not imgui.is_item_hovered or not imgui.set_tooltip then return end
    local ok, hovered = pcall(imgui.is_item_hovered)
    if ok and hovered then pcall(imgui.set_tooltip, text) end
end

local function spacing()
    if imgui.spacing then pcall(imgui.spacing) end
end

local function check(label, tbl, key, tooltip)
    local c, v = imgui.checkbox(label, tbl[key])
    if c then tbl[key] = v; dirty = true end
    tip(tooltip)
    return c
end

local function slider(label, tbl, key, min, max, fmt_str, tooltip)
    local c, v = imgui.slider_float(label, tbl[key], min, max, fmt_str)
    if c then tbl[key] = v; dirty = true end
    tip(tooltip)
    return c
end

local function heading(text)
    if imgui.text_colored then
        if pcall(imgui.text_colored, text, 0xFF9CD8F0) then return end -- ABGR: soft gold
    end
    imgui.text(text)
end

local function indent(on)
    local fn = on and imgui.indent or imgui.unindent
    if fn then pcall(fn, 12) end
end

-- Open a section the first time the menu is shown (later the player's choice sticks).
local function section(label, open_by_default)
    if open_by_default and imgui.set_next_item_open then pcall(imgui.set_next_item_open, true, 2) end -- 2 = ImGuiCond_Once
    return imgui.tree_node(label)
end

local CATEGORY_TIPS = {
    corpse = "Enemy bodies you haven't searched yet.",
    chest  = "Unopened chests, including fancy, ornate, frozen and Sphinx chests.",
    item   = "Items lying on tables, shelves and floors, shown with their real name.",
    token  = "Seeker's Tokens you haven't collected. Uses its own, longer range.",
    plant  = "Herbs, flowers, fruit and Harspud with harvests left.",
    ore    = "Ore veins and crystals with harvests left.",
    other  = "Bark, bones, debris, fishing spots and golden trove beetles.",
}
local LOOT_GROUP = { "corpse", "chest", "item", "token" }
local ICON_STYLES = {
    { "tinted", "Tinted", "Just the picture, in the category's colour." },
    { "plain", "Plain", "Just the picture, in parchment gold. Category colours are not shown." },
    { "framed", "Framed", "Parchment picture on a dark plate, rimmed in the category's colour." },
}
local GATHER_GROUP = { "plant", "ore", "other" }

local function category_row(key)
    local cat = settings.categories[key]
    local c, color = imgui.color_edit("##color_" .. key, cat.color)
    if c then cat.color = color; dirty = true end
    tip("Marker colour")
    imgui.same_line()
    check(CATEGORY_LABEL[key] .. "##cat_" .. key, cat, "enabled", CATEGORY_TIPS[key])
    if cat.enabled then
        imgui.same_line()
        check("Fade##fade_" .. key, cat, "fade",
            "On: these markers grow fainter toward the edge of their range. Off: always fully solid.")
    end
end

local function summary_line()
    local total, parts = 0, {}
    for _, key in ipairs(CATEGORY_ORDER) do
        local n = stats.available[key] or 0
        if n > 0 and settings.categories[key].enabled then
            total = total + n
            parts[#parts + 1] = string.format("%d %s", n, key)
        end
    end
    if total == 0 then return "Nothing to mark nearby." end
    return string.format("Nearby: %s", table.concat(parts, ", "))
end

re.on_draw_ui(function()
    if not imgui.tree_node(COLLECTION .. ": " .. MOD .. " " .. VERSION) then return end
    dirty = false

    check("Enabled", settings, "enabled", "Turn all markers on or off.")
    if settings.enabled then
        imgui.same_line()
        imgui.text("  " .. summary_line())
    end

    -- 1. What to mark
    if section("What to Mark", true) then
        slider("Marker Range", settings, "marker_range", 5.0, 150.0, "%.0f m",
            "How far away things are marked. Seeker's Tokens use their own range.")
        for _, key in ipairs(CATEGORY_ORDER) do
            local cat = settings.categories[key]
            if cat.range then
                slider(CATEGORY_LABEL[key] .. " Range##range_" .. key, cat, "range", 5.0, 250.0, "%.0f m",
                    "These are marked out to this distance instead of Marker Range.")
            end
        end
        spacing()
        heading("Loot")
        for _, key in ipairs(LOOT_GROUP) do category_row(key) end
        spacing()
        heading("Gathering")
        for _, key in ipairs(GATHER_GROUP) do category_row(key) end
        spacing()
        if imgui.button("All On") then
            for _, cat in pairs(settings.categories) do cat.enabled = true end
            dirty = true
        end
        imgui.same_line()
        if imgui.button("All Off") then
            for _, cat in pairs(settings.categories) do cat.enabled = false end
            dirty = true
        end
        imgui.tree_pop()
    end

    -- 2. How markers look
    if section("Marker Appearance", false) then
        check("Image Icons", settings, "image_icons",
            "Themed icons on dark framed plates. Needs the REFramework Direct2D plugin (1.4.0 or newer).")
        if not R.available then
            imgui.text("  REFramework Direct2D not installed: using built-in icons.")
        elseif not R.ready then
            imgui.text("  Direct2D icons not loaded: using built-in icons.")
        elseif settings.image_icons then
            imgui.text(string.format("  Direct2D ready, %d images.", R.image_count))
            tip("If markers trail behind the camera, raise Max Update Rate under REFramework D2D in this menu.")
            indent(true)
            for i, style in ipairs(ICON_STYLES) do
                if i > 1 then imgui.same_line() end
                local c, v = imgui.checkbox(style[2] .. "##icon_style", settings.icon_style == style[1])
                if c and v then settings.icon_style = style[1]; dirty = true end
                tip(style[3])
            end
            indent(false)
        end
        check("Detailed Icons", settings, "detailed_icons",
            "Built-in picture icons (skull, leaf, crystal...), used when Image Icons is off or unavailable. "
            .. "Off = simple coloured shapes.")
        slider("Marker Size", settings, "marker_size", 2.0, 30.0, "%.1f px", "Icon size while fully visible.")
        check("Scale With Distance", settings, "scale_with_distance",
            "Full size within Fully Visible Within, shrinking toward Marker Range. A little bigger up close.")
        slider("Height Above Object", settings, "height_offset", 0.0, 3.0, "%.1f m",
            "Lift markers so they float above the thing they mark.")
        slider("Fully Visible Within", settings, "fade_distance", 0.0, 150.0, "%.0f m",
            "Markers closer than this are full size and solid. Beyond it they shrink (Scale With "
            .. "Distance) and, for categories with Fade ticked, fade toward Marker Range.")
        slider("Max Opacity", settings, "max_opacity", 0.05, 1.0, "%.2f",
            "How solid a fully visible marker is. Below 1 lets a little of the world show through.")
        slider("Faintest", settings, "fade_min", 0.0, 1.0, "%.2f",
            "How visible a fading marker still is at the very edge of Marker Range, as a share of "
            .. "Max Opacity. 0 = markers fade in from nothing instead of popping in.")
        slider("Fade Curve", settings, "fade_curve", 0.5, 4.0, "%.1f",
            "Shape of the fade. 1 = even. Higher = distant markers stay faint for longer and "
            .. "strengthen late, close to Fully Visible Within. Lower = they strengthen early.")
        imgui.tree_pop()
    end

    -- 3. Text labels
    if section("Labels", false) then
        check("Show Names", settings, "show_names", "e.g. Greenwarish, Lantern Oil, Seeker's Token.")
        imgui.same_line()
        check("Show Distance", settings, "show_distance", "e.g. 12m.")
        slider("Label Range", settings, "label_range", 0.0, 60.0, "%.0f m",
            "Labels only appear on markers closer than this, to keep the screen tidy.")
        imgui.tree_pop()
    end

    -- 4. Behaviour
    if section("Behaviour", false) then
        check("Hide While Menus Are Open", settings, "hide_in_menus",
            "Includes this REFramework menu: close it (Insert) to see markers.")
        check("Show Spots Still Loading", settings, "show_uninitialized",
            "Mark gathering spots before the game reports their harvests. Can briefly mark empty spots.")
        slider("Scan Interval", settings, "scan_interval", 0.5, 10.0, "%.1f s",
            "How often the world is searched. Lower finds things sooner; higher is lighter.")
        if imgui.button("Rescan Now") then force_scan = true end
        imgui.tree_pop()
    end

    imgui.separator()
    imgui.text("Version " .. VERSION)
    imgui.same_line()
    if imgui.button("Reset All Settings") then
        local version = settings.config_version
        for k, v in pairs(defaults) do settings[k] = deep_copy(v) end
        settings.config_version = version
        dirty = true
        force_scan = true
    end
    tip("Restore every setting and colour to its default.")

    if dirty then save_settings() end
    imgui.tree_pop()
end)

log.info(TAG .. "Loaded v" .. VERSION)
