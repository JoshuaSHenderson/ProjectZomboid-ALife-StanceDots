-- Self-check for the status resolution in ALifeStanceDots.lua.
-- Run with any Lua 5.x:
--   lua tests/stance_spec.lua
-- MODFILE may be preset by the harness; otherwise the default path is used.

MODFILE = MODFILE or
    "ALifeStanceDots/Contents/mods/ALifeStanceDots/42/media/lua/client/ALifeStanceDots/ALifeStanceDots.lua"

Events = {}
isClient = function() return false end

local player = { getPlayerNum = function() return 0 end }
function player:getUsername() return nil end
setmetatable(player, { __index = function() return function() return nil end end })

local Dots = dofile(MODFILE)

local friendlyFaction = { spawn = { peaceable = true } }
local raiders = { spawn = { peaceable = false } }
local militia = { spawn = { peaceable = true }, relations = { player = "suspicious" } }
local guard = { relations = { player = "allied" } }

local function reset()
    ProjectALife = { Catalog = { faction = function(id)
        return ({ ranger = friendlyFaction, raiders = raiders, militia = militia, guard = guard })[id]
    end } }
    ProjectALifeJimmy = nil
    Dots.cache = {}
end
reset()

local function status(record) return Dots.statusOf(record, player) end

-- faction default carries the stance (MP fallback, no Relations loaded)
assert(status({ factionId = "ranger" }) == "friendly")
assert(status({ factionId = "raiders" }) == "hostile")
assert(status({ factionId = "militia" }) == "careful")
assert(status({ factionId = "guard" }) == "allied")

-- checkpoint factions and outpost guards (A-Life's server-only Checkpoints, mirrored)
local cordon = { general = { checkpoint = true }, spawn = { natural = false, peaceable = true } }
local lookup = ProjectALife.Catalog.faction
ProjectALife.Catalog.faction = function(id) if id == "cordon" then return cordon end return lookup(id) end
assert(status({ factionId = "cordon" }) == "hostile")
assert(status({ factionId = "cordon", memory = { hostileOverride = false } }) == "friendly")
assert(status({ factionId = "ranger", memory = { outpostId = 7 } }) == "hostile")
-- ...unless the faction itself names you a friend (A-Life's Fairness)
ProjectALife.RelationLayers = { towardPlayer = function(faction)
    if faction == friendlyFaction then return "friendly", "faction" end
    return "hostile", "faction"
end }
assert(status({ factionId = "ranger", memory = { outpostId = 7 } }) == "friendly")
assert(status({ factionId = "raiders", memory = { outpostId = 7 } }) == "hostile")
ProjectALife.RelationLayers = nil
SandboxVars = { ALife = { Outposts_BridgeHostile = false } }
assert(status({ factionId = "cordon" }) == "careful")
assert(status({ factionId = "ranger", memory = { outpostId = 7 } }) == "friendly")
SandboxVars = nil
reset()

-- authored spawn stance beats the faction default
assert(status({ factionId = "raiders", memory = { spawnStance = "neutral" } }) == "neutral")

-- per-actor overrides
assert(status({ factionId = "ranger", memory = { hostileOverride = true } }) == "hostile")
assert(status({ factionId = "raiders", memory = { hostileOverride = false } }) == "friendly")
assert(status({ factionId = "ranger", memory = { hostileToPlayerKeys = { ["sp:0"] = true } } }) == "hostile")

-- earned reputation: hostile beats even a forced friend, others shift the stance
ProjectALife.StatusStore = { reputation = { relations = {
    { factionId = "ranger", status = "hostile", cause = "attack" },
    { factionId = "raiders", status = "neutral" },
} } }
assert(status({ factionId = "ranger" }) == "hostile")
assert(status({ factionId = "ranger", memory = { hostileOverride = false } }) == "hostile")
assert(status({ factionId = "raiders" }) == "neutral")
ProjectALife.StatusStore = nil

-- careful/neutral NPCs that are fighting you or hunting you go red
assert(status({ factionId = "militia", activity = "combat",
    memory = { combatTargetKind = "player", combatTargetPlayerKey = "sp:0" } }) == "hostile")
assert(status({ factionId = "militia", activity = "combat",
    memory = { combatTargetKind = "player", combatTargetPlayerKey = "bob" } }) == "careful")
assert(status({ factionId = "ranger", memory = { targetUsername = "sp:0" } }) == "hostile")

-- companions: walking with you (until it runs out), Jeem ally following you
assert(status({ factionId = "ranger", memory = { walkWith = { key = "sp:0", untilHours = 1e9 } } }) == "companion")
assert(status({ factionId = "ranger", memory = { walkWith = { key = "bob", untilHours = 1e9 } } }) == "friendly")
assert(status({ factionId = "ranger", memory = { admin = { jimmy = { jimmyOrder = { ally = true, player = "sp:0" } } } } })
    == "companion")
-- a companion who turns on you is hostile
assert(status({ factionId = "ranger", memory = { hostileOverride = true,
    walkWith = { key = "sp:0", untilHours = 1e9 } } }) == "hostile")

-- A-Life's own Relations wins when loaded (singleplayer), incl. fairness' "careful"
ProjectALife.Relations = {
    playerStance = function() return "careful" end,
    hostileToPlayer = function() return false end,
}
assert(status({ factionId = "raiders" }) == "careful")
ProjectALife.Relations.hostileToPlayer = function() return true end
assert(status({ factionId = "raiders" }) == "hostile")
ProjectALife.Relations = { playerStance = function() return "friendly" end }
ProjectALife.Party = { friendly = function(record) return record.uid == "pal" end }
assert(status({ uid = "pal", factionId = "ranger" }) == "companion")
assert(status({ uid = "other", factionId = "ranger" }) == "friendly")
-- A-Life 1.5 companions: owned by you shows blue, owned by someone else does not
ProjectALife.Companions = { playerStance = function(record)
    return record.memory and record.memory.companion and record.memory.companion.owner == "sp:0" and "friendly" or nil
end }
assert(status({ uid = "c1", factionId = "ranger", memory = { companion = { owner = "sp:0" } } }) == "companion")
assert(status({ uid = "c2", factionId = "ranger", memory = { companion = { owner = "bob" } } }) == "friendly")
reset()

-- Jeem: residents of your base, allies, and attackers from friendly factions
ProjectALifeJimmy = { NpcSafety = {
    yourResident = function(record) return record.uid == "home" end,
    yourAlly = function(record) return record.uid == "crew" end,
    attacking = function(record) return record.uid == "raid" end,
} }
assert(status({ uid = "home", factionId = "ranger" }) == "resident")
assert(status({ uid = "crew", factionId = "ranger" }) == "allied")
assert(status({ uid = "raid", factionId = "ranger" }) == "hostile")
reset()

-- unknown faction with no record data is neutral, as in Relations.basePlayerStance
assert(status({ factionId = "ghosts" }) == "neutral")
assert(status(nil) == nil)

-- every status has an icon and a dot
for name in pairs(Dots.STATUSES) do
    for _, file in ipairs({ name, "dot_" .. name }) do
        local path = MODFILE:gsub("lua/client/ALifeStanceDots/ALifeStanceDots%.lua$", "ui/ALifeStanceDots/" .. file .. ".png")
        assert(io.open(path, "rb"), "missing texture " .. path):close()
    end
end

-- sandbox options override the built-in settings
SandboxVars = nil
local icons, height = Dots.options()
assert(icons == true and height == 1.15)
SandboxVars = { ALifeStanceDots = { Style = 1, HeadHeight = 2.0 } }
icons, height = Dots.options()
assert(icons == false and height == 2.0)
SandboxVars = nil

-- icons over heads off: render draws nothing (map icons are separate)
Dots.settings.overhead = false
getSpecificPlayer = function() error("render should not run") end
Dots.render()
Dots.settings.overhead = true
getSpecificPlayer = nil

-- Viewpoint add-on: 3D projection only while Viewpoint's 3D view is on
local VPFILE = MODFILE:gsub("mods/ALifeStanceDots/42/media/lua/client/ALifeStanceDots/ALifeStanceDots%.lua$",
    "mods/ALifeStanceDotsViewpoint/42/media/lua/client/ALifeStanceDotsViewpoint.lua")
local isometric = function() return 1, 2 end
Dots.project = isometric
package.loaded["ALifeStanceDots/ALifeStanceDots"] = Dots
dofile(VPFILE)
local nextView, front = "first", true
Viewpoint = { View = { next = function() return nextView end } }
ALifeStanceDotsViewpoint = {
    pixel = function() return front end,
    pixelX = function() return 30 end,
    pixelY = function() return 40 end,
}
local sx, sy = Dots.project(0, 0, 0, 1)
assert(sx == 1 and sy == 2)                 -- isometric view
nextView = "third"                          -- first person on
sx, sy = Dots.project(0, 0, 0, 1)
assert(sx == 30 and sy == 40)
front = false                               -- behind the camera
assert(Dots.project(0, 0, 0, 1) == nil)
ALifeStanceDotsViewpoint = nil              -- 3D without the bridge: hide, never iso maths
front = true
assert(Dots.project(0, 0, 0, 1) == nil)
Viewpoint = nil

-- map markers: range, line of sight, status filter, residents at any distance
local MAPFILE = MODFILE:gsub("ALifeStanceDots%.lua$", "ALifeStanceDotsMap.lua")
local function shellAt(uid, x, y, seen)
    return { isDead = function() return false end, getX = function() return x end, getY = function() return y end,
        getModData = function() return { ProjectALifeUID = uid } end,
        getSquare = function() return { isCanSee = function() return seen end } end }
end
local loaded = { shellAt("near", 10, 0, true), shellAt("hidden", 5, 0, false) }
getCell = function() return { getZombieList = function()
    return { size = function() return #loaded end, get = function(_, i) return loaded[i + 1] end } end } end
reset()
local records = {
    { uid = "near", factionId = "raiders" },
    { uid = "hidden", factionId = "ranger" },
    { uid = "far", factionId = "ranger", worldPosition = { x = 500, y = 0 } },
    { uid = "home", factionId = "ranger", worldPosition = { x = 900, y = 0 }, memory = { jimmyResident = {} } },
    { uid = "gone", factionId = "ranger", lifecycle = "dead", worldPosition = { x = 1, y = 0 } },
}
ProjectALife.ActorRegistry = { each = function(visit) for _, r in ipairs(records) do visit(r) end end }
ProjectALifeJimmy = { NpcSafety = { yourResident = function(record) return record.memory ~= nil end } }
local me = { getX = function() return 0 end, getY = function() return 0 end }
setmetatable(me, getmetatable(player))
local Map = dofile(MAPFILE)
local clock = 0
local function shown(settings)
    local out = {}
    clock = clock + 1000
    local shells = {}
    for _, shell in ipairs(loaded) do shells[shell.getModData().ProjectALifeUID] = shell end
    Map.spot(shells, clock)
    for _, row in ipairs(Map.collect(me, settings, clock, shells)) do out[#out + 1] = row.status .. "@" .. row.x end
    table.sort(out)
    return table.concat(out, " ")
end
local function with(changes)
    local s = {}
    for k, v in pairs(Map.settings) do s[k] = v end
    s.show = {}
    for k, v in pairs(Map.settings.show) do s.show[k] = v end
    for k, v in pairs(changes) do s[k] = v end
    return s
end
assert(shown(with({})) == "friendly@5 hostile@10 resident@900")
assert(shown(with({ lineOfSight = true })) == "hostile@10 resident@900")
-- out of sight: stays where last seen until the memory runs out
loaded[1] = shellAt("near", 20, 0, false)
assert(shown(with({ lineOfSight = true, memory = 5 })) == "hostile@10 resident@900")
clock = clock + 5000
assert(shown(with({ lineOfSight = true, memory = 5 })) == "resident@900")
loaded[1] = shellAt("near", 10, 0, true)
assert(shown(with({ residentsAnywhere = false })) == "friendly@5 hostile@10")
assert(shown(with({ show = { hostile = true } })) == "hostile@10")
assert(shown(with({ range = 1000 })) == "friendly@5 friendly@500 hostile@10 resident@900")
assert(shown(with({ enabled = false })) == "")
-- a resident the MP mirror dropped stays at the last known spot
local function track() Map.track(me, clock, {}) end
track()
local home = table.remove(records, 4)
track()
assert(shown(with({})) == "friendly@5 hostile@10 resident@900")
assert(shown(with({ residentsAnywhere = false })) == "friendly@5 hostile@10")
-- ...and a grey X where they die, for deathMinutes
home.lifecycle = "dead"
home.worldPosition = { x = 950, y = 0 }
records[#records + 1] = home
track()
assert(shown(with({})) == "dead@950 friendly@5 hostile@10")
assert(shown(with({ deathMinutes = 0 })) == "friendly@5 hostile@10")
clock = clock + 6 * 60 * 1000
assert(shown(with({})) == "friendly@5 hostile@10")
table.remove(records)
records[#records + 1] = { uid = "home", factionId = "ranger", worldPosition = { x = 900, y = 0 },
    memory = { jimmyResident = {} } }
Map.deaths = {}
-- sandbox dropdowns: 1 On (Enforced), 2 Off (Enforced), 3 Not Enforced
SandboxVars = { ALifeStanceDots = { Overhead = 3, Map = 3, MapSeenOnly = 3, MapResidentsFar = 3 } }
local mine = Map.limit(with({ overhead = false, lineOfSight = true, residentsAnywhere = false }))
assert(mine.overhead == false and mine.enabled and mine.lineOfSight and not mine.residentsAnywhere)
SandboxVars.ALifeStanceDots = { Overhead = 2, Map = 2, MapSeenOnly = 1, MapResidentsFar = 2 }
local off = Map.limit(with({ overhead = true }))
assert(off.overhead == false and off.enabled == false and off.lineOfSight and not off.residentsAnywhere)
assert(Map.read().overhead == false and Dots.overheadOn() == false)
SandboxVars.ALifeStanceDots = { Overhead = 1, MapSeenOnly = 2 }
local on = Map.limit(with({ overhead = false, lineOfSight = true }))
assert(on.overhead == true and on.lineOfSight == false)
-- statuses: forced either way, otherwise the player's tick
SandboxVars.ALifeStanceDots = { MapHostile = 2, MapFriendly = 1, MapNeutral = 3 }
local statuses = Map.limit(with({ show = { hostile = true, friendly = false, neutral = false } }))
assert(statuses.show.hostile == false and statuses.show.friendly == true and statuses.show.neutral == false)
-- numbers: the server's only with the override tick; the range is always capped
SandboxVars.ALifeStanceDots = { MapMaxRange = 50, MapSize = 2, MapSize_Override = true, MapMemory = 60 }
local numbers = Map.limit(with({ range = 100, size = 1, memory = 5 }))
assert(numbers.range == 50 and numbers.size == 2 and numbers.memory == 5)
SandboxVars.ALifeStanceDots = { MapMaxRange = 50, MapMaxRange_Override = true }
assert(Map.limit(with({ range = 10 })).range == 50)
-- what the player's Options > Mods greys out
SandboxVars.ALifeStanceDots = { Overhead = 2, Map = 3, MapSize_Override = true, MapMemory_Override = false }
assert(Map.forced("Overhead") and not Map.forced("Map") and Map.forced("MapSize") and not Map.forced("MapMemory"))
-- a save made before these options existed: the player's settings stand
SandboxVars.ALifeStanceDots = {}
assert(Map.limit(with({ overhead = false, range = 80 })).overhead == false)
assert(Map.limit(with({ range = 80 })).range == 80)
SandboxVars = nil
assert(not Map.forced("Overhead"))
assert(Map.read().range == 100)
-- section headings are added to every copy of the sandbox settings table
local pages = Map.addHeadings({ { settings = { { name = "ALifeStanceDots.Overhead" }, { name = "ALifeStanceDots.Style" },
    { name = "ALifeStanceDots.MapMaxRange" }, { name = "ALifeStanceDots.MapMaxRange_Override" }, { name = "Other.Map" } } } })
local list = pages[1].settings
assert(list[1].title == "ALifeStanceDots_Overhead" and list[2].title == nil)
assert(list[3].title == "ALifeStanceDots_MapMaxRange" and list[4].title == nil and list[5].title == nil)
-- a number that happens to equal a mode value is not forced without its tick
SandboxVars = { ALifeStanceDots = { MapSize = 1.0, MapDeathMinutes = 2, MapSize_Override = false } }
assert(not Map.forced("MapSize") and not Map.forced("MapDeathMinutes"))
SandboxVars.ALifeStanceDots.MapSize_Override = true
assert(Map.forced("MapSize"))
SandboxVars = nil

-- shipped defaults: the server decides everything (dropdowns On (Enforced), overrides ticked),
-- except "only NPCs players have seen", Off (Enforced) to keep every NPC in range on the map
local OPTFILE = MODFILE:gsub("lua/client/ALifeStanceDots/ALifeStanceDots%.lua$", "sandbox-options.txt")
local optfile = assert(io.open(OPTFILE, "r")):read("*a")
for name, body in optfile:gmatch("option ALifeStanceDots%.([%w_]+) = (%b{})") do
    local default = body:match("default = ([^,\n]+)")
    if body:find("ALifeStanceDots.Mode") then
        assert(default == (name == "MapSeenOnly" and "2" or "1"), name .. " default " .. tostring(default))
    elseif name:find("_Override$") then
        assert(default == "true", name .. " default " .. tostring(default))
    end
end
assert(optfile:find("MapMaxRange = {%s*type = integer, min = 10, max = 250, default = 100"))

-- admin panel: headings go in and everything under them moves down
local function element(y)
    local e = { y = y, x = 100, w = 40 }
    function e:getY() return self.y end
    function e:setY(v) self.y = v end
    function e:getX() return self.x end
    function e:setX(v) self.x = v end
    function e:getWidth() return self.w end
    function e:initialise() end
    return e
end
UIFont = { Large = "large" }
getTextManager = function() return { getFontHeight = function() return 20 end } end
getText = function(key) return key end
ISLabel = { new = function(_, x, y, h, text) local e = element(y); e.text = text; return e end }
local added, scroll = {}, 300
local adminPanel = { settingNames = { "ALifeStanceDots.Overhead", "ALifeStanceDots.Style", "ALifeStanceDots.MapMaxRange" },
    labels = { ["ALifeStanceDots.Overhead"] = element(10), ["ALifeStanceDots.Style"] = element(40),
        ["ALifeStanceDots.MapMaxRange"] = element(70) },
    controls = { ["ALifeStanceDots.Overhead"] = element(10), ["ALifeStanceDots.Style"] = element(40),
        ["ALifeStanceDots.MapMaxRange"] = element(70) },
    addChild = function(_, child) added[#added + 1] = child end,
    getScrollHeight = function() return scroll end, setScrollHeight = function(_, h) scroll = h end }
Map.headAdminPanel(adminPanel)
assert(#added == 2 and added[1].text == "Sandbox_Title_ALifeStanceDots_Overhead" and added[1].y == 18)
assert(adminPanel.labels["ALifeStanceDots.Overhead"].y == 46 and adminPanel.controls["ALifeStanceDots.Style"].y == 76)
assert(added[2].y == 70 + 36 + 8 and adminPanel.labels["ALifeStanceDots.MapMaxRange"].y == 70 + 72)
assert(scroll == 372)
added = {}
Map.headAdminPanel({ settingNames = { "Other.Thing" } })   -- other pages untouched
assert(#added == 0)
UIFont, getTextManager, getText, ISLabel = nil, nil, nil, nil
reset()

print("stance_spec: ok")
