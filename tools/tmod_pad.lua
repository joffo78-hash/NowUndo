-- Rushes de modulation (mlfo / mside / moff / mclear), 3 dec. Usage : python3 -c "import lupa.lua54 as L; l=L.LuaRuntime(); l.globals().arg_path=\"NowUndo/Scripts/V3.21/NowUndo_Scenario.lua\"; l.execute(open(\"tools/tstar.lua\").read())"
GM = {}; CLOCK = 100.0
local EXT = {}
local function gr(i) return GM[i] or 0 end
local LOOP
reaper = setmetatable({
  gmem_attach = function() end, gmem_read = function(i) return gr(i) end, gmem_write = function(i, v) GM[i] = v end,
  time_precise = function() return CLOCK end,
  GetExtState = function(s, k) return EXT[s .. "/" .. k] or "" end, SetExtState = function(s, k, v) EXT[s .. "/" .. k] = v end,
  HasExtState = function(s, k) return EXT[s .. "/" .. k] ~= nil end,
  GetResourcePath = function() return "/nonexistent" end, get_action_context = function() return false, "/nonexistent/x.lua" end,
  defer = function(f) LOOP = f end, atexit = function() end,
  JS_Window_Find = function() return nil end, GetOS = function() return "Win64" end, EnumerateFiles = function() return nil end, file_exists = function() return false end,
}, { __index = function() return function() return 0 end end })
gfx = setmetatable({ w = 800, h = 600, mouse_x = 0, mouse_y = 0, mouse_cap = 0 }, { __index = function() return function() return 0 end end })
gfx.getchar = function() return 0 end
gfx.measurestr = function(t) return 8 * #tostring(t), 12 end
gfx.texth = 12
for _, k in ipairs({ 'mouse_wheel', 'mouse_hwheel', 'x', 'y', 'r', 'g', 'b', 'a', 'a2', 'mode', 'clear', 'dest', 'ext_retina' }) do gfx[k] = 0 end


-- Pads toggle mlfo / mside (5 dec.) : le pad s'allume si le parametre vise est module, 2e appui = arret (mod_off)
local lines = { "NOWUNDO_MACROS 1" }
lines[#lines + 1] = table.concat({ "M", 1, 0, "LFO", "mlfo 1/4", 1, 0, 0 }, "\t")
lines[#lines + 1] = table.concat({ "M", 2, 0, "AMP", "mside l3", 1, 0, 0 }, "\t")
EXT["NowUndo_Macros/set"] = table.concat(lines, "\n")
for i = 0, 7 do GM[100 + i] = 1; local b = 1000 + i * 600; GM[b + 42] = 1 end
dofile(arg_path)
local function run(n) for k = 1, n do CLOCK = CLOCK + 0.01; if LOOP then LOOP() end end end
run(5)
local function fire(n) EXT["NowUndo_Scn/mcr"] = (EXT["NowUndo_Scn/mcr"] or "") .. string.format("%d\t\t%.3f\t\n", n, CLOCK) end
local function q() local v = EXT["NowUndo_VLcmd/q"] or ""; EXT["NowUndo_VLcmd/q"] = ""; local o = {}; for n in v:gmatch("([%w_]+)\t") do o[#o + 1] = n end return table.concat(o, ",") end
local ok = true
local function chk(c, m) print((c and "OK   " or "ECHEC") .. " " .. m); if not c then ok = false end end
local function on() return EXT["NowUndo_Macros/on"] or "" end
local function state(st) EXT["nowundo_vl/mod_state"] = st; run(30) end
state(""); chk(on() == "", "aucune modulation : pads eteints (" .. on() .. ")")
state("lfo"); chk(on():find("1", 1, true) and not on():find("2", 1, true), "LFO sur le parametre : pad LFO allume, pas AMP (" .. on() .. ")")
q(); fire(1); run(30); chk(q() == "mod_off", "appui pad LFO allume -> mod_off")
state("sh"); chk(on():find("1", 1, true) ~= nil, "S&H : pad LFO allume (" .. on() .. ")")
state("side"); chk(on():find("2", 1, true) and not on():find("1", 1, true), "side-chain : pad AMP allume, pas LFO (" .. on() .. ")")
q(); fire(2); run(30); chk(q() == "mod_off", "appui pad AMP allume -> mod_off")
state(""); q(); fire(1); run(30); chk(q() == "mod_lfo_beat_1x4", "pad eteint : appui -> pose le LFO (" .. q() .. ")")
state(""); q(); fire(2); run(30); chk(q() == "mod_side_l3", "pad AMP eteint : appui -> pose le side-chain")
print(ok and "TOUT OK" or "ECHECS")
