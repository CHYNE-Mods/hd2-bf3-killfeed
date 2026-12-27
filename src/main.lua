-- HD2-Addon: mods/local/bf3_killfeed
-- BF3-style blue-glow right-to-left score feed + separate pure-text bottom kill banner + blue mosaic/scanline ribbons + fade-in/out stratagem ready + crosshair hit/killmarker + MS-ADPCM SFX + HELLLOG Exporter (v0.3.0).
-- Modular entry point: lifecycle, lazy SFX bank upload/release, adaptive IPC scheduling, dirty-flag step loop.

local floor = math.floor
local min = math.min
local max = math.max
local abs = math.abs
local s_lower = string.lower
local s_find = string.find
local s_sub = string.sub
local type = type
local tostring = tostring
local tonumber = tonumber
local pcall = pcall
local select = select
local rawget = rawget

local _state = require('mods/local/bf3_killfeed/core/state')
local M = _state.M
local CFG = _state.CFG
local ST = _state.ST
local PAT = _state.PAT
local UI = _state.UI
local UTIL = _state.UTIL
local get_audio = UTIL.get_audio
local log_audio = UTIL.log_audio
local get_lang = UTIL.get_lang
local clamp = UTIL.clamp

require('mods/local/bf3_killfeed/data/catalog')
require('mods/local/bf3_killfeed/sim/telemetry')
require('mods/local/bf3_killfeed/sim/attribution')
require('mods/local/bf3_killfeed/ui/renderer')
require('mods/local/bf3_killfeed/ui/options')

local SFX_MOD_NAME = 'mods/local/bf3_killfeed/audio/sfx_bank'

local function load_sfx_bank()
    return require(SFX_MOD_NAME)
end

local function release_sfx_bank()
    package.loaded[SFX_MOD_NAME] = nil
end

local function get_hub()
    local h = rawget(_G, 'HD2Data')
    if type(h) == 'table' and type(h.ready) == 'function' then
        local ok, r = pcall(h.ready)
        if ok and r then return h end
    end
    return nil
end

local function safe_mission(D)
    local m_ok, mission = pcall(D.mission)
    return m_ok and type(mission) == 'table' and mission.in_mission == true
end

local function safe_aim(D)
    local ok_a, aim = pcall(D.aim)
    if ok_a and type(aim) == 'table' then return aim end
    return nil
end

local function safe_show_cursor()
    local E = rawget(_G, 'stingray') or rawget(_G, 's3d')
    if type(E) == 'table' and type(E.Window) == 'table' and type(E.Window.show_cursor) == 'function' then
        local c_ok, showing = pcall(E.Window.show_cursor)
        return c_ok and showing == true
    end
    return false
end

function UTIL.drive_audio()
    if not CFG.sfx_enabled and not CFG.ribbon_sfx_enabled and not CFG.strat_ready_enabled then return end
    local A = get_audio()
    if not A then return end
    if ST.audio_reg == A and ST.audio_stage == 2 and ST.audio_all_ready then
        if ST.audio_check_acc < 1.0 then return end
        ST.audio_check_acc = 0
    end
    local ns = 'bf3_killfeed'

    if ST.audio_reg ~= A then
        if ST.clock < ST.audio_retry_at then return end
        if type(A.define_format) ~= 'function' or type(A.pool) ~= 'function' or type(A.upload) ~= 'function' then
            return
        end
        local SFX_DATA = load_sfx_bank()
        local ok_fmt, fmt_res, fmt_err = pcall(A.define_format, ns, SFX_DATA.format)
        if not (ok_fmt and fmt_res) then
            local msg = tostring(fmt_err or fmt_res)
            ST.audio_err = 'fmt:' .. msg
            log_audio('register fmt failed: ' .. msg, true)
            if s_find(s_lower(msg), 'release', 1, true) and type(A.release) == 'function' then
                pcall(A.release, ns)
            end
            ST.audio_retry_at = ST.clock + 2.0
            return
        end
        local ok_pool, pool_res, pool_err = pcall(A.pool, ns, { kill = 6, hit = 3, ribbon = 2, strat = 2 })
        if not (ok_pool and pool_res) then
            local msg = tostring(pool_err or pool_res)
            ST.audio_err = 'pool:' .. msg
            log_audio('register pool failed: ' .. msg, true)
            if s_find(s_lower(msg), 'release', 1, true) and type(A.release) == 'function' then
                pcall(A.release, ns)
            end
            ST.audio_retry_at = ST.clock + 2.0
            return
        end
        ST.sfx_body_count = #SFX_DATA.kill_body
        ST.sfx_head_count = #SFX_DATA.kill_head
        local uploaded = 0
        local first_err = nil
        local function do_up(key, payload)
            if type(payload) ~= 'string' then return end
            local ok_u, u_res, u_err = pcall(A.upload, ns, key, payload)
            if ok_u and u_res then
                uploaded = uploaded + 1
            elseif not first_err then
                first_err = key .. ':' .. tostring(u_err or u_res)
            end
        end
        do_up('hit:1', SFX_DATA.hit[1])
        do_up('kill_body:1', SFX_DATA.kill_body[1])
        do_up('kill_head:1', SFX_DATA.kill_head[1])
        if uploaded == 0 then
            ST.audio_err = 'upload:' .. tostring(first_err or 'none')
            log_audio('register stage1 upload failed: ' .. tostring(ST.audio_err), true)
            ST.audio_retry_at = ST.clock + 2.0
            return
        end
        ST.audio_err = first_err and ('upload_partial:' .. first_err) or nil
        if first_err then log_audio(ST.audio_err, true) end
        ST.audio_reg = A
        ST.audio_stage = 1
        ST.audio_all_ready = false
        ST.audio_total = uploaded
        return
    end

    local ast = type(A.status) == 'function' and select(2, pcall(A.status, ns)) or nil
    if ST.audio_stage == 2 then
        if type(A.ready) == 'function' and ST.clock >= ST.audio_retry_at then
            local ok_r, rdy, rdy_err = pcall(A.ready, ns, 'kill_body:1')
            if ok_r and rdy == false and type(rdy_err) == 'string' then
                local low_err = s_lower(rdy_err)
                if s_find(low_err, 'restart', 1, true) or s_find(low_err, 'upload', 1, true) then
                    ST.audio_all_ready = false
                    ST.audio_retry_at = ST.clock + 2.0
                    local SFX_DATA = load_sfx_bank()
                    local reup = 0
                    local function do_reup(key, payload)
                        if type(payload) ~= 'string' then return end
                        local ok_u, u_res = pcall(A.upload, ns, key, payload)
                        if ok_u and u_res then reup = reup + 1 end
                    end
                    do_reup('hit:1', SFX_DATA.hit[1])
                    for idx = 1, #SFX_DATA.kill_body do
                        do_reup('kill_body:' .. tostring(idx), SFX_DATA.kill_body[idx])
                    end
                    for idx = 1, #SFX_DATA.kill_head do
                        do_reup('kill_head:' .. tostring(idx), SFX_DATA.kill_head[idx])
                    end
                    if SFX_DATA.ribbon and SFX_DATA.ribbon[1] then
                        do_reup('ribbon:1', SFX_DATA.ribbon[1])
                    end
                    if SFX_DATA.strat_cd and SFX_DATA.strat_cd[1] then
                        do_reup('strat_cd:1', SFX_DATA.strat_cd[1])
                    end
                    if SFX_DATA.strat_ready and SFX_DATA.strat_ready[1] then
                        do_reup('strat_ready:1', SFX_DATA.strat_ready[1])
                    end
                    release_sfx_bank()
                    if reup > 0 then
                        ST.audio_total = reup
                    end
                    log_audio('audio host restarted; re-uploaded clips=' .. tostring(reup), true)
                    return
                end
            end
        end
        if type(ast) == 'table' and ST.audio_total > 0 and (tonumber(ast.ready) or 0) >= ST.audio_total then
            ST.audio_all_ready = true
        end
        return
    end

    if ST.audio_stage == 1 then
        local core_ready = false
        if type(A.ready) == 'function' then
            local ok_r, r = pcall(A.ready, ns, 'kill_body:1')
            core_ready = ok_r and r == true
        end
        if not core_ready and type(ast) == 'table' and (tonumber(ast.ready) or 0) >= 3 then
            core_ready = true
        end
        if core_ready then
            local SFX_DATA = load_sfx_bank()
            local uploaded = ST.audio_total
            local first_err = nil
            local function do_up2(key, payload)
                if type(payload) ~= 'string' then return end
                local ok_u, u_res, u_err = pcall(A.upload, ns, key, payload)
                if ok_u and u_res then
                    uploaded = uploaded + 1
                elseif not first_err then
                    first_err = key .. ':' .. tostring(u_err or u_res)
                end
            end
            for idx = 2, #SFX_DATA.kill_body do
                do_up2('kill_body:' .. tostring(idx), SFX_DATA.kill_body[idx])
            end
            for idx = 2, #SFX_DATA.kill_head do
                do_up2('kill_head:' .. tostring(idx), SFX_DATA.kill_head[idx])
            end
            if SFX_DATA.ribbon and SFX_DATA.ribbon[1] then
                do_up2('ribbon:1', SFX_DATA.ribbon[1])
            end
            if SFX_DATA.strat_cd and SFX_DATA.strat_cd[1] then
                do_up2('strat_cd:1', SFX_DATA.strat_cd[1])
            end
            if SFX_DATA.strat_ready and SFX_DATA.strat_ready[1] then
                do_up2('strat_ready:1', SFX_DATA.strat_ready[1])
            end
            release_sfx_bank()
            ST.audio_stage = 2
            ST.audio_total = uploaded
            if first_err then
                ST.audio_err = 'stage2:' .. first_err
                log_audio(ST.audio_err, true)
            end
        end
    end
end

function UTIL.play_sfx(key, role, vol_scale)
    if CFG.sfx_volume <= 0 then return false end
    if role == 'ribbon' then
        if not CFG.ribbon_sfx_enabled then return false end
    elseif role == 'strat' then
        if not CFG.strat_ready_enabled then return false end
    else
        if not CFG.sfx_enabled then return false end
    end
    UTIL.drive_audio()
    local A = ST.audio_reg
    if not A then
        ST.audio_play_fails = ST.audio_play_fails + 1
        return false
    end
    local play_key = key
    if type(A.ready) == 'function' then
        local ok_r, rdy = pcall(A.ready, 'bf3_killfeed', play_key)
        if not (ok_r and rdy == true) then
            if s_sub(play_key, 1, 10) == 'kill_body:' then
                play_key = 'kill_body:1'
            elseif s_sub(play_key, 1, 10) == 'kill_head:' then
                play_key = 'kill_head:1'
            end
        end
    end
    local vol = floor(clamp(CFG.sfx_volume * (vol_scale or 1.0), 0, 100) + 0.5)
    if vol <= 0 then return false end
    local ok, played = pcall(A.play, 'bf3_killfeed', play_key, { role = role or 'kill', volume = vol })
    if ST.audio_log_plays < 5 then
        ST.audio_log_plays = ST.audio_log_plays + 1
        log_audio('play #' .. tostring(ST.audio_log_plays) .. ' key=' .. tostring(play_key) .. ' vol=' .. tostring(vol) .. ' ok=' .. tostring(ok) .. ' played=' .. tostring(played))
    end
    if ok and played and played ~= false then
        ST.audio_plays = ST.audio_plays + 1
        return true
    end
    ST.audio_play_fails = ST.audio_play_fails + 1
    ST.audio_err = 'play:' .. tostring(play_key) .. '=' .. tostring(played)
    return false
end

function M.on_enable(context)
    M.last_error = nil
    M.last_draw_error = nil
    ST.enabled = true
    ST.mission_poll_acc = 999
    ST.last_hub_ref = nil
    ST.strat_poll_acc = 999
    ST.strat_poll_interval = 0.10
    ST.feed_dirty = true
    ST.feed_struct_dirty = true
    ST.kf_dirty = true
    ST.ribbon_dirty = true
    ST.strat_dirty = true
    ST.hit_dirty = true
    UTIL.register_options(context)
    UTIL.sync_options(context)
    UTIL.drive_audio()
    local D = get_hub()
    if D and type(D.mission) == 'function' then
        ST.last_mission_val = safe_mission(D)
        ST.mission_poll_acc = 0
        ST.last_hub_ref = D
        if ST.last_mission_val then
            ST.in_mission = true
            if CFG.enabled then
                UTIL.ensure_subscriptions(D)
            end
        end
    end
end

function UTIL.step_update(D, dt)
    ST.cursor_clock = ST.cursor_clock + dt
    if ST.streak_timer > 0 then
        ST.streak_timer = max(0, ST.streak_timer - dt)
        if ST.streak_timer == 0 then
            ST.streak = 0
        end
    end
    if ST.last_credit_source_ttl > 0 then
        ST.last_credit_source_ttl = max(0, ST.last_credit_source_ttl - dt)
        if ST.last_credit_source_ttl == 0 then
            ST.last_credit_source = nil
        end
    end
    if ST.last_strike_ttl > 0 then
        ST.last_strike_ttl = max(0, ST.last_strike_ttl - dt)
        if ST.last_strike_ttl == 0 then
            ST.last_strike = nil
        end
    end

    -- Adaptive entity poll: 0.20s during combat or mounted, 0.50s when idle
    ST.entity_poll_acc = ST.entity_poll_acc + dt
    local ent_interval = ((ST.clock - ST.last_combat_at) <= 1.5 or ST.mounted_vehicle_key ~= nil) and 0.20 or 0.50
    if ST.entity_poll_acc >= ent_interval then
        ST.entity_poll_acc = 0
        UTIL.poll_live_enemies(D)
    end

    ST.player_poll_acc = ST.player_poll_acc + dt
    if ST.player_poll_acc >= 0.50 then
        ST.player_poll_acc = 0
        UTIL.poll_local_player_life(D)
    end

    -- Adaptive stratagem poll: 0.10s near ready, 1.0s on long cd, 2.0s all ready
    ST.strat_poll_acc = ST.strat_poll_acc + dt
    if ST.strat_poll_acc >= (ST.strat_poll_interval or 0.10) then
        ST.strat_poll_acc = 0
        UTIL.poll_stratagems(D)
    end

    if CFG.crosshair_enabled and CFG.follow_aim and ST.in_mission and not ST.test_preview and UI.cv_hit and D and type(D.aim) == 'function' then
        ST.aim_cal_acc = ST.aim_cal_acc + dt
        local cal_interval = (ST.aim_cal_samples < 6) and 0.25 or 1.0
        if ST.aim_cal_acc >= cal_interval then
            ST.aim_cal_acc = 0
            local aim = safe_aim(D)
            if aim then
                local s = UI.cv_hit:screen()
                UTIL.update_aim_scale(aim, (s and s.pixel_w) or (s and s.w) or 1920, (s and s.pixel_h) or (s and s.h) or 1080)
            end
        end
    end

    for i = #ST.recent_zones, 1, -1 do
        if ST.recent_zones[i].expires <= ST.clock then
            table.remove(ST.recent_zones, i)
        end
    end
    while #ST.pending_credits > 0 and ST.pending_credits[1].expires <= ST.clock do
        local expired = table.remove(ST.pending_credits, 1)
        ST.ckills = ST.ckills + 1
        local pev, pweapon = UTIL.resolve_credit_enemy(expired.ev, expired.weapon)
        UTIL.emit_kill(pev, D, pweapon)
    end

    if ST.hit_debounce > 0 then
        ST.hit_debounce = max(0, ST.hit_debounce - dt)
    end
    if ST.hit_timer > 0 then
        ST.hit_timer = max(0, ST.hit_timer - dt)
        ST.hit_dirty = true
        if ST.hit_timer == 0 then
            ST.hit_is_kill = false
        end
    end
    if ST.score_pulse > 0 then
        local prev_pq = floor(ST.score_pulse * 15)
        ST.score_pulse = max(0, ST.score_pulse - dt)
        if floor(ST.score_pulse * 15) ~= prev_pq then
            ST.feed_dirty = true
        end
    end

    if #ST.queue > 0 then
        local base_interval = (#ST.queue > CFG.max_lines) and 0.08 or CFG.queue_interval
        local interval = base_interval / CFG.anim_mult
        if #ST.lines == 0 then
            ST.queue_timer = 0
            UTIL.pop_next_queued()
        else
            ST.queue_timer = ST.queue_timer + dt
            if ST.queue_timer >= interval then
                ST.queue_timer = ST.queue_timer - interval
                UTIL.pop_next_queued()
            end
        end
    else
        ST.queue_timer = 0
    end

    local base_y = ST.last_sh * CFG.feed_y_frac
    local lerp_k = min(1, dt * CFG.scroll_speed * CFG.anim_mult)
    local exit_dur = 0.18 / max(0.25, CFG.exit_mult)
    local cur_target_y = base_y
    local sc = CFG.feed_scale
    local lines = ST.lines
    local nlines = #lines
    local any_active_line = false

    for i = 1, nlines do
        local ln = lines[i]
        local prev_yq = ln.y_cur and floor(ln.y_cur) or -99999
        local prev_eq = floor((ln.exit_p or 0) * 32)
        local prev_rev = ln.revealed
        local prev_exit = ln.exiting
        local row_h = (ln.is_bonus and 22 or 29) * sc
        if ln.y_cur == nil then
            ln.y_cur = cur_target_y - row_h * 0.45
        else
            ln.y_cur = ln.y_cur + (cur_target_y - ln.y_cur) * lerp_k
            if abs(cur_target_y - ln.y_cur) < 0.35 then
                ln.y_cur = cur_target_y
            end
        end
        if not ln.exiting then
            any_active_line = true
            cur_target_y = cur_target_y + row_h
            local speed = (ln.is_bonus and (CFG.type_speed * 1.2) or CFG.type_speed) * CFG.anim_mult
            if ln.revealed < ln.total_chars then
                ln.type_acc = ln.type_acc + dt * speed
                local add = floor(ln.type_acc)
                if add > 0 then
                    ln.type_acc = ln.type_acc - add
                    ln.revealed = min(ln.total_chars, ln.revealed + add)
                end
            else
                ln.hold_left = (ln.hold_left or 0) - dt
                if ln.hold_left <= 0 then
                    ln.exiting = true
                    ln.exit_p = 0.0
                end
            end
        else
            ln.exit_p = min(1.0, (ln.exit_p or 0) + dt / exit_dur)
            if ln.exit_p < 0.35 then
                cur_target_y = cur_target_y + row_h
            end
        end
        if ln.revealed ~= prev_rev or ln.exiting ~= prev_exit then
            ST.feed_struct_dirty = true
            ST.feed_dirty = true
        elseif floor(ln.y_cur or 0) ~= prev_yq or floor((ln.exit_p or 0) * 32) ~= prev_eq then
            ST.feed_dirty = true
        end
    end

    for i = #lines, 1, -1 do
        local ln = lines[i]
        if ln.exiting and (ln.exit_p or 0) >= 1.0 then
            table.remove(lines, i)
            ST.feed_struct_dirty = true
            ST.feed_dirty = true
        end
    end
    if #lines == 0 and #ST.queue == 0 then
        ST.score_total = 0
    end
    if not any_active_line then
        ST.glow_has_target = false
    end

    -- Track blinking cursor on topmost line
    if #lines > 0 and (lines[1].revealed >= lines[1].total_chars or lines[1].exiting) then
        local bbit = (floor(ST.cursor_clock * 5) % 2)
        if bbit ~= ST.last_feed_blink_bit then
            ST.last_feed_blink_bit = bbit
            ST.feed_struct_dirty = true
            ST.feed_dirty = true
        end
    end

    -- Smooth elliptical blue glow state update
    local prev_ga_q = floor(ST.glow_alpha * 0.25)
    local prev_gy_q = floor(ST.glow_cy)
    local prev_grx_q = floor(ST.glow_rx)
    local prev_gry_q = floor(ST.glow_ry)
    if CFG.glow_enabled and ST.glow_has_target then
        local g_lerp = min(1.0, dt * 4.8 * (CFG.exit_mult or 1.0))
        ST.glow_cx = ST.glow_cx + (ST.glow_target_cx - ST.glow_cx) * g_lerp
        ST.glow_cy = ST.glow_cy + (ST.glow_target_cy - ST.glow_cy) * g_lerp
        ST.glow_rx = ST.glow_rx + (ST.glow_target_rx - ST.glow_rx) * g_lerp
        ST.glow_ry = ST.glow_ry + (ST.glow_target_ry - ST.glow_ry) * g_lerp
        ST.glow_alpha = min(255, ST.glow_alpha + dt * 1100)
    else
        ST.glow_alpha = max(0, ST.glow_alpha - dt * 520 * (CFG.exit_mult or 1.0))
        if ST.glow_alpha <= 2 then
            ST.glow_alpha = 0
            ST.glow_active = false
        end
    end
    if floor(ST.glow_alpha * 0.25) ~= prev_ga_q
       or floor(ST.glow_cy) ~= prev_gy_q
       or floor(ST.glow_rx) ~= prev_grx_q
       or floor(ST.glow_ry) ~= prev_gry_q then
        ST.feed_dirty = true
    end

    UTIL.update_killfeed(dt)
    UTIL.update_ribbon(dt)
    UTIL.update_strat_ready(dt)
    UTIL.hl_flush(false)

    ST.gc_acc = ST.gc_acc + dt
    if ST.gc_acc >= 2.0 and (ST.clock - ST.last_any_hit_at) > 0.50 then
        ST.gc_acc = 0
        collectgarbage('step', 4)
    end
end

function UTIL.step_draw(D)
    UTIL.draw_feed()
    UTIL.draw_killfeed()
    UTIL.draw_ribbon()
    UTIL.draw_strat_ready()
    UTIL.draw_hitmarker(D)
end

function M.on_update(context, dt)
    if not ST.enabled then return end
    dt = (type(dt) == 'number' and dt > 0) and min(dt, 0.25) or (1 / 60)
    ST.clock = ST.clock + dt
    ST.audio_check_acc = ST.audio_check_acc + dt
    ST.canvas_check_acc = ST.canvas_check_acc + dt
    ST.ui_check_acc = ST.ui_check_acc + dt
    ST.mission_poll_acc = ST.mission_poll_acc + dt
    if ST.hit_sfx_cd > 0 then
        ST.hit_sfx_cd = max(0, ST.hit_sfx_cd - dt)
    end
    UTIL.drive_audio()

    ST.opt_sync_acc = ST.opt_sync_acc + dt
    if ST.opt_sync_acc >= 0.4 then
        ST.opt_sync_acc = 0
        UTIL.register_options(context)
        UTIL.sync_options(context)
    end

    local D = get_hub()
    local in_mission = ST.last_mission_val
    if D and type(D.mission) == 'function' then
        if D ~= ST.last_hub_ref or ST.mission_poll_acc >= 0.50 then
            ST.mission_poll_acc = 0
            ST.last_hub_ref = D
            in_mission = safe_mission(D)
            ST.last_mission_val = in_mission
        end
    else
        in_mission = false
        ST.last_mission_val = false
        ST.last_hub_ref = nil
    end

    -- [idle-guard]
    if not in_mission then
        if ST.in_mission then
            ST.in_mission = false
            pcall(UTIL.hl_end_session, 'mission_end')
            UTIL.unsubscribe_all()
            UTIL.reset_runtime()
        elseif ST.subscribed then
            UTIL.unsubscribe_all()
        end
        if not ST.test_preview or not CFG.enabled then
            UTIL.clear_canvases()
            return
        end
    else
        local was_in_mission = ST.in_mission
        ST.in_mission = true
        if not CFG.enabled then
            UTIL.unsubscribe_all()
            UTIL.clear_canvases()
            return
        end
        if not ST.test_preview then
            local ui_interval = ST.ui_open and 0.25 or 0.10
            if ST.ui_check_acc >= ui_interval then
                ST.ui_check_acc = 0
                ST.ui_open = safe_show_cursor()
            end
            if ST.ui_open then
                UTIL.clear_canvases()
                return
            end
        end
        UTIL.ensure_subscriptions(D)
        if not was_in_mission then
            pcall(UTIL.hl_start_session, D)
        end
    end

    if not UTIL.ensure_canvases() then
        return
    end

    if ST.test_preview then
        ST.preview_timer = ST.preview_timer - dt
        if ST.preview_timer <= 0 then
            ST.preview_timer = 4.8
            UTIL.emit_kill({ display_name = 'Scavenger', weapon_name = 'AR-23 Liberator' }, D)
            UTIL.emit_kill({ display_name = 'Heavy Devastator', weapon_name = 'AR-23 Liberator' }, D)
            UTIL.emit_kill({ display_name = 'Bile Titan', weapon_name = 'EAT-17 Expendable Anti-Tank' }, D)
            if not ST.ribbon_active and #ST.ribbon_queue == 0 then
                UTIL.award_ribbon('orbital')
                UTIL.award_ribbon('anti_tank')
            end
            if not ST.strat_active and #ST.strat_queue == 0 then
                UTIL.push_strat_ready(UTIL.lookup_weapon_name('Eagle 500kg Bomb') or 'Eagle 500kg Bomb', PAT.col_strat_offensive)
            end
        end
    end

    local u_ok, u_err = pcall(UTIL.step_update, D, dt)
    if not u_ok then
        M.last_error = tostring(u_err)
    end

    local d_ok, d_err = pcall(UTIL.step_draw, D)
    if not d_ok then
        M.last_draw_error = tostring(d_err)
    end
end

function M.on_disable()
    ST.enabled = false
    ST.in_mission = false
    pcall(UTIL.hl_end_session, 'disable')
    UTIL.unsubscribe_all()
    UTIL.reset_runtime()
    UTIL.drop_canvases()
    local A = ST.audio_reg
    if A and type(A.release) == 'function' then
        pcall(A.release, 'bf3_killfeed')
    end
    ST.audio_reg = nil
    ST.audio_stage = 0
    ST.audio_all_ready = false
end

function M.diagnostics()
    local active_count = 0
    for i = 1, #ST.lines do
        if not ST.lines[i].exiting then
            active_count = active_count + 1
        end
    end
    return {
        version = '0.3.0',
        enabled = ST.enabled,
        cfg_enabled = CFG.enabled,
        cfg_ver = ST.cfg_ver,
        lang = get_lang(),
        font_scale = CFG.feed_scale,
        anim_speed = CFG.anim_mult,
        glow_enabled = CFG.glow_enabled,
        sfx_enabled = CFG.sfx_enabled,
        ribbon_sfx_enabled = CFG.ribbon_sfx_enabled,
        in_mission = ST.in_mission,
        gui_ok = ST.gui_ref ~= nil,
        canvas_feed_ok = UI.cv_feed ~= nil,
        canvas_kf_ok = UI.cv_killfeed ~= nil,
        canvas_hit_ok = UI.cv_hit ~= nil,
        hub_ready = get_hub() ~= nil,
        hub_070 = ST.hub_070,
        subscribed = ST.subscribed,
        active_subs = #ST.sub_handles,
        kills = ST.kills,
        ekills = ST.ekills,
        ckills = ST.ckills,
        hits = ST.hits,
        streak = ST.streak,
        active_lines = active_count,
        kf_lines = #ST.kf_lines,
        queued_lines = #ST.queue,
        score_total = ST.score_total,
        test_preview = ST.test_preview,
        sfx_bank_loaded = package.loaded[SFX_MOD_NAME] ~= nil,
        audio_ok = (ST.audio_reg ~= nil),
        audio_stage = ST.audio_stage,
        audio_total = ST.audio_total,
        audio_plays = ST.audio_plays,
        audio_play_fails = ST.audio_play_fails,
        audio_err = ST.audio_err,
        last_kill_sfx_step = ST.last_kill_sfx_step,
        last_error = M.last_error,
        last_draw_error = M.last_draw_error,
    }
end

return M
