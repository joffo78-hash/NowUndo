-- @description NowUndo Synchronizer
-- @version 1.1
-- @author joffo78-hash
-- @changelog
--   1.1: l'effet Master Sync est trouve par son nom sur n'importe quelle piste (master comprise);
--        ancienne position (piste 2, effet 1) conservee en secours.
--   1.0: Initial ReaPack release.

-- Script : ouvrir/fermer la fenetre flottante du module Master Sync (base de temps centrale).

local SYNC_PATTERNS = { "master sync", "master_synchro", "central timebase" }
local FALLBACK_TRACK_INDEX = 1   -- piste 2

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

local function find_sync()
    local master = reaper.GetMasterTrack(0)
    local tracks = { master }
    for i = 0, reaper.CountTracks(0) - 1 do tracks[#tracks + 1] = reaper.GetTrack(0, i) end
    for _, tr in ipairs(tracks) do
        local fx = find_fx(tr, SYNC_PATTERNS)
        if fx then return tr, fx end
    end
    local tr = reaper.GetTrack(0, FALLBACK_TRACK_INDEX)
    if tr and reaper.TrackFX_GetCount(tr) > 0 then return tr, 0 end
end

local track, fx_index = find_sync()
if not track then
    reaper.ShowMessageBox("Module Master Sync introuvable.\nAjoutez le JSFX \"Nowundo Master Sync\" sur une piste.", "NowUndo", 0)
    return
end

toggle_fx_window(track, fx_index)
