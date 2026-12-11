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


local R = { "mlfo", "mlfo 1/4", "mlfo 2hz tri", "mside l3", "moff", "l2/l3 mclear", "mside zz", "all mlfo", "go tmod", "go tmode", "mlfo 1/4 sh", "go tmode", "mwin" }
local lines = { "NOWUNDO_MACROS 1" }
for n, t in ipairs(R) do lines[#lines + 1] = table.concat({ "M", n, 0, "R" .. n, t, 0, 0, 0 }, "\t") end
lines[11] = table.concat({ "M", 10, 0, "R10", "go tmode", 1, 0, 0 }, "\t")   -- 10 : en TOGGLE
EXT["NowUndo_Macros/set"] = table.concat(lines, "\n")
for i = 0, 7 do GM[100 + i] = 1; local b = 1000 + i * 600; GM[b + 42] = 1 end
dofile(arg_path)
local function run(n) for k = 1, n do CLOCK = CLOCK + 0.01; if LOOP then LOOP() end end end
run(5)
local function fire(n, st) EXT["NowUndo_Scn/mcr"] = (EXT["NowUndo_Scn/mcr"] or "") .. string.format("%d\t\t%.3f\t%s\n", n, CLOCK, st or "") end
local function q() local v = EXT["NowUndo_VLcmd/q"] or ""; EXT["NowUndo_VLcmd/q"] = ""; local o = {}; for n in v:gmatch("([%w_]+)\t") do o[#o + 1] = n end return table.concat(o, ",") end
local ok = true
local function chk(c, m) print((c and "OK   " or "ECHEC") .. " " .. m); if not c then ok = false end end
for n, want in ipairs({ "mod_lfo", "mod_lfo_beat_1x4", "mod_lfo_hz_2_shape_tri", "mod_side_l3", "mod_off", "mod_clr_l2,mod_clr_l3", "", "mod_lfo", "twpage_10", "twpage_10", "mod_lfo_beat_1x4_shape_sh", "twpage_back", "mod_win" }) do
  q(); fire(n == 12 and 10 or n, n == 12 and "off" or nil); run(30)
  local got = q()
  if n == 3 then chk(got == "mod_lfo_hz_2_shape_tri", "rush 3 (2hz tri) -> " .. got)
  elseif n == 7 then chk(got == "", "mside zz refuse (rien envoye) -> '" .. got .. "'")
  else chk(got == want, string.format("rush %d '%s' -> %s (attendu %s)", n, R[n] or "go tmod (2e appui toggle)", got, want)) end
end
print(ok and "TOUT OK" or "ECHECS")
