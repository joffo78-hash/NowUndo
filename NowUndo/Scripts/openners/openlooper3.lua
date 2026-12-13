-- @description NowUndo Open Looper 3
-- @version 1.1
-- @author joffo78-hash
-- @changelog
--   1.1: la piste est trouvee par son nom (L3 / Looper 3) au lieu d'un numero fixe;
--        l'effet NowUndo est trouve par son nom. Ancien numero de piste conserve en secours.
--   1.0: Initial ReaPack release.

-- Script : ouvrir/fermer la fenetre flottante du looper 3.
-- Piste cherchee : nommee "L3", "L3 ..." ou "Looper 3" (comme le Virtual Launchpad).
-- Secours : ancienne position fixe (piste n° 13) si aucune piste nommee n'existe.

local LOOPER_NUM = 3
local FALLBACK_TRACK_INDEX = 12   -- 0 = piste 1
local FX_PATTERNS = { "nowundo", "noundo", "looper" }

local function toggle_fx_window(track, fx_index)
    local is_open = false
    if reaper.TrackFX_GetFloatingWindow(track, fx_index) then
        is_open = true
    elseif reaper.TrackFX_GetOpen(track, fx_index) then
        is_open = true
    end

    if is_open then
        -- Fermer : SetOpen, puis Show(2), puis l'astuce fermer+rouvrir+refermer
        reaper.TrackFX_SetOpen(track, fx_index, false)
        if reaper.TrackFX_GetFloatingWindow(track, fx_index) then
            reaper.TrackFX_Show(track, fx_index, 2)
        end
        if reaper.TrackFX_GetFloatingWindow(track, fx_index) then
            reaper.TrackFX_Show(track, fx_index, 2)
            reaper.TrackFX_Show(track, fx_index, 3)
            reaper.TrackFX_Show(track, fx_index, 2)
        end
    else
        reaper.TrackFX_Show(track, fx_index, 3)
    end

    reaper.TrackList_AdjustWindows(false)
    reaper.UpdateArrange()
end

local function find_fx(track, patterns)
    for fx = 0, reaper.TrackFX_GetCount(track) - 1 do
        local _, nm = reaper.TrackFX_GetFXName(track, fx, "")
        nm = (nm or ""):lower()
        for _, pat in ipairs(patterns) do
            if nm:find(pat, 1, true) then return fx end
        end
    end
end

local function track_looper_index(name)
    local n = (name or ""):lower()
    return tonumber(n:match("^l(%d+)$") or n:match("^l(%d+)[^%d]") or n:match("^looper%s*(%d+)"))
end

local function find_looper_track()
    for i = 0, reaper.CountTracks(0) - 1 do
        local tr = reaper.GetTrack(0, i)
        local _, nm = reaper.GetTrackName(tr)
        if track_looper_index(nm) == LOOPER_NUM then return tr end
    end
    return reaper.GetTrack(0, FALLBACK_TRACK_INDEX)
end

local track = find_looper_track()
if not track then
    reaper.ShowMessageBox("Piste du looper " .. LOOPER_NUM .. " introuvable.\nNommez-la \"L" .. LOOPER_NUM .. "\".", "NowUndo", 0)
    return
end

local fx_index = find_fx(track, FX_PATTERNS)
if not fx_index then
    reaper.ShowMessageBox("Aucun effet NowUndo sur la piste du looper " .. LOOPER_NUM .. ".", "NowUndo", 0)
    return
end

toggle_fx_window(track, fx_index)
