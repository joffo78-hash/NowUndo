-- 9 dec. : rangees « Knob N push tenu » (2e parametre) du MIDI Learn. arg_path = NowUndo/Scripts/V3.21/nowundo_midi_learn.lua
local EXT, LOOP = {}, nil
reaper = setmetatable({
  GetExtState = function(s, k) return EXT[s .. "/" .. k] or "" end, SetExtState = function(s, k, v) EXT[s .. "/" .. k] = v end,
  HasExtState = function() return false end, DeleteExtState = function() end,
  time_precise = function() return 100 end, GetResourcePath = function() return "/nonexistent" end,
  get_action_context = function() return false, "/nonexistent/x.lua" end,
  gmem_attach = function() end, gmem_read = function() return 0 end, gmem_write = function() end,
  defer = function(f) LOOP = f end, atexit = function() end, MIDI_GetRecentInputEvent = function() return 0 end,
  GetNumMIDIInputs = function() return 0 end, GetNumMIDIOutputs = function() return 0 end, JS_VKeys_GetState = function() return nil end,
}, { __index = function() return function() return 0 end end })
gfx = setmetatable({ w = 900, h = 700, mouse_x = 0, mouse_y = 0, mouse_cap = 0, texth = 12, mouse_wheel = 0, mouse_hwheel = 0, ext_retina = 1 },
  { __index = function() return function() return 0 end end })
gfx.getchar = function() return 0 end
gfx.measurestr = function(t) return 7 * #tostring(t), 12 end
local src = io.open(arg_path):read("*a"):gsub("\nlocal CUL = ", "\nCUL = "):gsub("\nlocal TARGETS = {}", "\nTARGETS = {}")
assert(load(src, "=learn"))()
local ok_all = true
local function chk(c, m) print((c and "OK  " or "ECHEC ") .. m); ok_all = ok_all and c end
local t2, n2
for _, t in ipairs(TARGETS) do if t.kind == "cu_knob2" then n2 = (n2 or 0) + 1; if t.id == "cu:knob2:3" then t2 = t end end end
chk(n2 == 64, "64 rangees push tenu (4 sous-pages x 16) : " .. tostring(n2))
chk(t2 and t2.tab == "Twister" and CUL.is(t2), "rangee dans l'onglet Twister")
chk(CUL.text(t2):find("pas de push tenu") ~= nil, "vide : « pas de push tenu »")
CUL.set(t2, "speed"); chk(EXT["NowUndo_MIDILearn/customs"] == "s3=speed", "ecrit customs : " .. tostring(EXT["NowUndo_MIDILearn/customs"]))
chk(CUL.get(t2) == "speed", "relu")
chk(EXT["NowUndo_MIDILearn/custom"] == nil or not EXT["NowUndo_MIDILearn/custom"]:find("speed"), "le knob principal n'est pas touche")
local t5; for _, t in ipairs(TARGETS) do if t.id == "cu2:knob2:5" then t5 = t end end
CUL.set(t5, "mod_depth"); chk(EXT["NowUndo_MIDILearn/custom2s"] == "s5=mod_depth", "sous-page 7b : custom2s")
CUL.set(t2, nil); chk(EXT["NowUndo_MIDILearn/customs"] == "", "(aucun) efface")
print(ok_all and "TOUT OK" or "ECHECS")
