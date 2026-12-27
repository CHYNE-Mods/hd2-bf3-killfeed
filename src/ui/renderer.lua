-- HD2 BF3 Kill Feedback v0.3.0: Canvas renderer with UTF-8 byte offsets, 2-level measure cache,
-- smooth persistent elliptical blue glow, pure-text bottom kill banner, 4-stage mosaic ribbons,
-- fade-in/out stratagem ready, DLSS/high-res aim scaling, and zero-allocation dirty-flag rendering.
local floor = math.floor
local min = math.min
local max = math.max
local abs = math.abs
local sqrt = math.sqrt
local s_sub = string.sub
local s_byte = string.byte
local s_format = string.format
local type = type
local tostring = tostring
local tonumber = tonumber

local _state = require('mods/local/bf3_killfeed/core/state')
local CFG = _state.CFG
local ST = _state.ST
local CACHE = _state.CACHE
local PAT = _state.PAT
local UI = _state.UI
local UTIL = _state.UTIL
local get_gui = UTIL.get_gui
local get_lang = UTIL.get_lang
local fc_get = UTIL.fc_get
local fc_set = UTIL.fc_set
local make_flip_cache = UTIL.make_flip_cache
local clamp = UTIL.clamp
local T = UTIL.T

function UTIL.utf8_offsets(s)
    local out = {}
    if type(s) ~= 'string' or s == '' then
        return out
    end
    local i = 1
    local n = #s
    local k = 0
    while i <= n do
        local b = s_byte(s, i)
        local step = 1
        if b >= 240 then
            step = 4
        elseif b >= 224 then
            step = 3
        elseif b >= 192 then
            step = 2
        end
        local j = i + step - 1
        if j > n then j = n end
        k = k + 1
        out[k] = j
        i = j + 1
    end
    return out
end

UTIL.utf8_chars = UTIL.utf8_offsets

function UTIL.utf8_prefix(full, offsets, count)
    if count <= 0 or type(full) ~= 'string' or #offsets == 0 then return '' end
    if count >= #offsets then return full end
    return s_sub(full, 1, offsets[count])
end

function UTIL.utf8_slice(full, offsets, s_idx, e_idx)
    local n = #offsets
    if n == 0 or e_idx < s_idx or e_idx < 1 or s_idx > n then return '' end
    local a = (s_idx > 1) and (offsets[s_idx - 1] + 1) or 1
    local b = (e_idx >= n) and offsets[n] or offsets[e_idx]
    return s_sub(full, a, b)
end

function UTIL.rgba(r, g, b, a)
    local ri = floor(clamp(r, 0, 255))
    local gi = floor(clamp(g, 0, 255))
    local bi = floor(clamp(b, 0, 255))
    local ai = floor(clamp(a or 255, 0, 255))
    if ai > 0 and ai < 255 then
        ai = floor((ai + 1) / 3) * 3
        if ai > 255 then ai = 255 end
    end
    local key = ((ri * 256 + gi) * 256 + bi) * 256 + ai
    local cached = fc_get(CACHE.rgba, key)
    if cached ~= nil then return cached end
    local col = { ri, gi, bi, ai }
    return fc_set(CACHE.rgba, key, col)
end

local function text_opt(sz, r, g, b, a)
    local col = UTIL.rgba(r, g, b, a)
    local ckey = ((col[1] * 256 + col[2]) * 256 + col[3]) * 256 + col[4]
    local key = sz * 4294967296 + ckey
    local cached = fc_get(CACHE.text_opt, key)
    if cached ~= nil then return cached end
    local opt = { size = sz, color = col }
    return fc_set(CACHE.text_opt, key, opt)
end

function UTIL.measure_text(cv, str, sz)
    if type(str) ~= 'string' or str == '' then return 0 end
    local bucket = CACHE.measure[sz]
    if not bucket then
        bucket = make_flip_cache(512)
        CACHE.measure[sz] = bucket
    end
    local cached = fc_get(bucket, str)
    if cached ~= nil then return cached end
    local mw = cv:measure(str, sz)
    local w = tonumber(mw) or (#str * sz * 0.52)
    return fc_set(bucket, str, w)
end

function UTIL.clear_canvases()
    if UI.cv_feed and not ST.feed_cleared then
        pcall(function() UI.cv_feed:clear() end)
        ST.feed_cleared = true
        ST.feed_sig = ''
        ST.feed_struct_sig = ''
        ST.feed_dirty = true
        ST.feed_struct_dirty = true
    end
    if UI.cv_killfeed and not ST.kf_cleared then
        pcall(function() UI.cv_killfeed:clear() end)
        ST.kf_cleared = true
        ST.kf_sig = ''
        ST.kf_dirty = true
    end
    if UI.cv_hit and not ST.hit_cleared then
        pcall(function() UI.cv_hit:clear() end)
        ST.hit_cleared = true
        ST.hit_dirty = true
    end
    if UI.cv_ribbon and not ST.ribbon_cleared then
        pcall(function() UI.cv_ribbon:clear() end)
        ST.ribbon_cleared = true
        ST.ribbon_sig = ''
        ST.ribbon_dirty = true
    end
    if UI.cv_strat and not ST.strat_cleared then
        pcall(function() UI.cv_strat:clear() end)
        ST.strat_cleared = true
        ST.strat_sig = ''
        ST.strat_dirty = true
    end
end

function UTIL.drop_canvases()
    if UI.cv_feed then
        pcall(function() UI.cv_feed:destroy() end)
        UI.cv_feed = nil
    end
    if UI.cv_killfeed then
        pcall(function() UI.cv_killfeed:destroy() end)
        UI.cv_killfeed = nil
    end
    if UI.cv_hit then
        pcall(function() UI.cv_hit:destroy() end)
        UI.cv_hit = nil
    end
    if UI.cv_ribbon then
        pcall(function() UI.cv_ribbon:destroy() end)
        UI.cv_ribbon = nil
    end
    if UI.cv_strat then
        pcall(function() UI.cv_strat:destroy() end)
        UI.cv_strat = nil
    end
    ST.feed_cleared = true
    ST.kf_cleared = true
    ST.hit_cleared = true
    ST.ribbon_cleared = true
    ST.strat_cleared = true
    ST.feed_sig = ''
    ST.feed_struct_sig = ''
    ST.kf_sig = ''
    ST.hit_sig = ''
    ST.ribbon_sig = ''
    ST.strat_sig = ''
    ST.feed_dirty = true
    ST.feed_struct_dirty = true
    ST.kf_dirty = true
    ST.hit_dirty = true
    ST.ribbon_dirty = true
    ST.strat_dirty = true
    ST.gui_ref = nil
end

local function canvas_healthy(cv)
    if not cv or type(cv.screen) ~= 'function' then return false end
    local ok, s = pcall(cv.screen, cv)
    return ok and type(s) == 'table'
end

function UTIL.ensure_canvases()
    local api = get_gui()
    if not api or type(api.canvas) ~= 'function' then
        UTIL.drop_canvases()
        return false
    end
    if ST.gui_ref and ST.gui_ref ~= api then
        UTIL.drop_canvases()
    end
    if UI.cv_feed and UI.cv_killfeed and UI.cv_hit and UI.cv_ribbon and UI.cv_strat then
        if ST.canvas_check_acc < 1.0 then
            return true
        end
        ST.canvas_check_acc = 0
    end
    if (UI.cv_feed and not canvas_healthy(UI.cv_feed))
       or (UI.cv_killfeed and not canvas_healthy(UI.cv_killfeed))
       or (UI.cv_hit and not canvas_healthy(UI.cv_hit))
       or (UI.cv_ribbon and not canvas_healthy(UI.cv_ribbon))
       or (UI.cv_strat and not canvas_healthy(UI.cv_strat)) then
        UTIL.drop_canvases()
    end
    if not UI.cv_feed then
        local ok, c = pcall(api.canvas, { layer = 72, units = 'reference' })
        if ok and c then UI.cv_feed = c end
    end
    if not UI.cv_killfeed then
        local ok, c = pcall(api.canvas, { layer = 73, units = 'reference' })
        if ok and c then UI.cv_killfeed = c end
    end
    if not UI.cv_hit then
        local ok, c = pcall(api.canvas, { layer = 76, units = 'reference' })
        if ok and c then UI.cv_hit = c end
    end
    if not UI.cv_ribbon then
        local ok, c = pcall(api.canvas, { layer = 74, units = 'reference' })
        if ok and c then UI.cv_ribbon = c end
    end
    if not UI.cv_strat then
        local ok, c = pcall(api.canvas, { layer = 75, units = 'reference' })
        if ok and c then UI.cv_strat = c end
    end
    if UI.cv_feed or UI.cv_killfeed or UI.cv_hit or UI.cv_ribbon or UI.cv_strat then
        ST.gui_ref = api
    end
    return (UI.cv_feed ~= nil) or (UI.cv_killfeed ~= nil) or (UI.cv_hit ~= nil) or (UI.cv_ribbon ~= nil) or (UI.cv_strat ~= nil)
end

function UTIL.draw_blue_ellipse_glow(cv, cx, cy, rx, ry, alpha)
    if not CFG.glow_enabled or alpha <= 2 or rx <= 4 or ry <= 4 then return end
    cv:image('mods/local/bf3_killfeed/img/blue_glow', cx - rx, cy - ry, rx * 2, ry * 2, { color = UTIL.rgba(255, 255, 255, min(255, alpha)) })
end

function UTIL.draw_bf3_glow_text(cv, str, x, y, sz, rgb, alpha, measured_w, glow_rgb)
    if not str or str == '' then return 0 end
    local w = measured_w or UTIL.measure_text(cv, str, sz)
    local r, g, b = rgb[1], rgb[2], rgb[3]
    if CFG.glow_enabled and alpha > 4 then
        local gr, gg, gb
        if glow_rgb then
            gr, gg, gb = glow_rgb[1], glow_rgb[2], glow_rgb[3]
        else
            gr, gg, gb = PAT.col_bf3_glow[1], PAT.col_bf3_glow[2], PAT.col_bf3_glow[3]
        end
        if alpha >= 48 then
            local outer_a = min(255, alpha * 0.28)
            local oopt = text_opt(sz, gr, gg, gb, outer_a)
            cv:text(str, x - 2.2, y - 1.2, oopt)
            cv:text(str, x + 2.2, y - 1.2, oopt)
            cv:text(str, x - 2.2, y + 1.2, oopt)
            cv:text(str, x + 2.2, y + 1.2, oopt)
        end
        local ir, ig, ib
        if glow_rgb then
            ir = min(255, gr + 50)
            ig = min(255, gg + 50)
            ib = min(255, gb + 50)
        else
            ir, ig, ib = PAT.col_bf3_glow_inner[1], PAT.col_bf3_glow_inner[2], PAT.col_bf3_glow_inner[3]
        end
        local mid_a = min(255, alpha * 0.44)
        local mopt = text_opt(sz, ir, ig, ib, mid_a)
        cv:text(str, x - 1.1, y - 0.6, mopt)
        cv:text(str, x + 1.1, y + 0.6, mopt)
    end
    cv:text(str, x + 1.2, y + 1.2, text_opt(sz, 0, 0, 0, alpha * 0.78))
    cv:text(str, x, y, text_opt(sz, r, g, b, alpha))
    return w
end

function UTIL.draw_crt_text(cv, str, x, y, sz, rgb, alpha, measured_w)
    return UTIL.draw_bf3_glow_text(cv, str, x, y, sz, rgb, alpha, measured_w)
end

function UTIL.draw_segment(cv, str, x, y, sz, rgb, alpha, measured_w)
    return UTIL.draw_bf3_glow_text(cv, str, x, y, sz, rgb, alpha, measured_w)
end

function UTIL.draw_feed()
    local cv = UI.cv_feed
    if not cv then return end
    local lines = ST.lines
    local nlines = #lines
    local has_lines = nlines > 0
    local has_glow = CFG.glow_enabled and ST.glow_alpha > 2
    if not has_lines and not has_glow then
        if not ST.feed_cleared then
            cv:clear()
            ST.feed_cleared = true
            ST.feed_sig = ''
            ST.feed_struct_sig = ''
            ST.feed_dirty = false
            ST.feed_struct_dirty = false
        end
        return
    end

    -- Zero-allocation dirty-flag early out when static hold has nothing changed
    if not ST.feed_cleared and not ST.feed_dirty and not ST.feed_struct_dirty
       and ST.last_feed_cfg_ver == ST.cfg_ver then
        return
    end
    if not ST.feed_cleared and not ST.feed_struct_dirty and (ST.clock - ST.last_feed_draw_at) < 0.0155 then
        return
    end

    local s = cv:screen()
    local sw = (s and s.w) or 1920
    local sh = (s and s.h) or 1080
    ST.last_sh = sh

    local blink_on = (floor(ST.cursor_clock * 5) % 2) == 0
    local cx = sw * 0.5
    local sc = CFG.feed_scale
    local base_y = sh * CFG.feed_y_frac

    -- Compute smooth elliptical glow target strictly from non-exiting lines
    if CFG.glow_enabled then
        local min_y, max_y, max_w = nil, nil, 0
        local active_n = 0
        for i = 1, nlines do
            local ln = lines[i]
            if not ln.exiting then
                active_n = active_n + 1
                local ly = ln.y_cur or base_y
                local lsz = ln.is_bonus and floor(16 * sc) or floor(22 * sc)
                local lw = UTIL.measure_text(cv, ln.full, lsz)
                if lw > max_w then max_w = lw end
                if min_y == nil or ly < min_y then min_y = ly end
                local bottom_y = ly + lsz + 4 * sc
                if max_y == nil or bottom_y > max_y then max_y = bottom_y end
            end
        end
        if active_n > 0 then
            local total_extra = (ST.score_total > 0) and (76 * sc) or (18 * sc)
            local t_cx = cx + total_extra * 0.32
            local t_cy = (min_y + max_y) * 0.5
            local t_rx = max_w * 0.64 + total_extra * 0.68 + 44 * sc
            local t_ry = max(64 * sc, (max_y - min_y) * 0.90 + 48 * sc)
            if not ST.glow_active then
                ST.glow_cx = t_cx
                ST.glow_cy = t_cy
                ST.glow_rx = t_rx
                ST.glow_ry = t_ry
                ST.glow_active = true
                ST.glow_alpha = max(ST.glow_alpha, 12)
            end
            ST.glow_target_cx = t_cx
            ST.glow_target_cy = t_cy
            ST.glow_target_rx = t_rx
            ST.glow_target_ry = t_ry
            ST.glow_has_target = true
        else
            ST.glow_has_target = false
        end
    else
        ST.glow_has_target = false
    end

    ST.feed_dirty = false
    ST.feed_struct_dirty = false
    ST.last_feed_cfg_ver = ST.cfg_ver
    ST.last_feed_draw_at = ST.clock

    cv:begin()

    if CFG.glow_enabled and ST.glow_alpha > 2 then
        UTIL.draw_blue_ellipse_glow(cv, ST.glow_cx, ST.glow_cy, ST.glow_rx, ST.glow_ry, ST.glow_alpha)
    end

    if has_lines then
        local top_ln = lines[1]
        local top_sz = top_ln.is_bonus and floor(16 * sc) or floor(22 * sc)
        local top_full_w = UTIL.measure_text(cv, top_ln.full, top_sz)
        local clip_x = cx + top_full_w * 0.5 + 8 * sc

        for i = 1, nlines do
            local ln = lines[i]
            local y_pos = ln.y_cur or base_y
            local sz = ln.is_bonus and floor(16 * sc) or floor(22 * sc)
            local full_w = UTIL.measure_text(cv, ln.full, sz)
            local line_right = cx + full_w * 0.5
            local line_left = line_right - full_w
            if line_right + 8 * sc > clip_x and i == 1 then
                clip_x = line_right + 8 * sc
            end

            if ln.revealed > 0 then
                local s_idx = ln.total_chars - ln.revealed + 1
                if s_idx < 1 then s_idx = 1 end
                local offsets = ln.offsets or ln.chars
                local vis_str = (s_idx == 1) and ln.full or UTIL.utf8_slice(ln.full, offsets, s_idx, ln.total_chars)
                local vis_w = UTIL.measure_text(cv, vis_str, sz)
                local draw_x = line_right - vis_w
                local line_alpha = 255

                if ln.exiting then
                    local ep = clamp(ln.exit_p or 0, 0, 1)
                    local slide_dist = (clip_x - line_left) + 12 * sc
                    draw_x = draw_x + ep * slide_dist
                    line_alpha = floor(255 * clamp(1.0 - ep * 0.35, 0, 1))
                    if draw_x >= clip_x then
                        vis_str = ''
                    elseif draw_x + vis_w > clip_x then
                        local voff = UTIL.utf8_offsets(vis_str)
                        local n_vc = #voff
                        while n_vc > 0 do
                            local sub = UTIL.utf8_prefix(vis_str, voff, n_vc)
                            local sw_sub = UTIL.measure_text(cv, sub, sz)
                            if draw_x + sw_sub <= clip_x + 2 then
                                vis_str = sub
                                vis_w = sw_sub
                                break
                            end
                            n_vc = n_vc - 1
                        end
                        if n_vc == 0 then vis_str = '' end
                    end
                end

                if vis_str ~= '' and line_alpha > 2 then
                    UTIL.draw_bf3_glow_text(cv, vis_str, draw_x, y_pos, sz, ln.color, line_alpha, vis_w)
                end

                -- Active leftward-scanning cursor on the leading left edge while printing right-to-left
                if not ln.exiting and ln.revealed < ln.total_chars then
                    local cw = max(4, floor(5 * sc))
                    local ch = sz + 2
                    local scan_x = draw_x - cw - 3 * sc
                    local scan_y = y_pos - 1
                    if CFG.glow_enabled then
                        cv:rect(scan_x - 8, scan_y - 5, cw + 16, ch + 10, UTIL.rgba(42, 168, 255, 56))
                        cv:rect(scan_x - 4, scan_y - 2, cw + 8, ch + 4, UTIL.rgba(42, 168, 255, 102))
                        cv:rect(scan_x - 2, scan_y - 1, cw + 4, ch + 2, UTIL.rgba(110, 214, 255, 140))
                    end
                    cv:rect(scan_x, scan_y, cw, ch, UTIL.rgba(234, 248, 255, 255))
                end
            end

            -- Blinking cyan-white resting cursor ONLY on the right side of the topmost line (i == 1) once print finishes
            if i == 1 and (ln.revealed >= ln.total_chars or ln.exiting) then
                local cur_alpha = 255
                if ln.exiting and (ln.exit_p or 0) > 0.65 then
                    cur_alpha = floor(255 * clamp((1.0 - ln.exit_p) / 0.35, 0, 1))
                end
                if (blink_on or ln.exiting) and cur_alpha > 4 then
                    local cw = max(4, floor(5 * sc))
                    local ch = sz + 2
                    local cur_x = clip_x
                    local cur_y = y_pos - 1
                    if CFG.glow_enabled then
                        cv:rect(cur_x - 8, cur_y - 5, cw + 16, ch + 10, UTIL.rgba(42, 168, 255, cur_alpha * 0.22))
                        cv:rect(cur_x - 4, cur_y - 2, cw + 8, ch + 4, UTIL.rgba(42, 168, 255, cur_alpha * 0.40))
                        cv:rect(cur_x - 2, cur_y - 1, cw + 4, ch + 2, UTIL.rgba(110, 214, 255, cur_alpha * 0.55))
                    end
                    cv:rect(cur_x, cur_y, cw, ch, UTIL.rgba(234, 248, 255, cur_alpha))
                end
            end
        end

        if ST.score_total > 0 then
            local total_str = tostring(ST.score_total)
            local pulse_boost = ST.score_pulse > 0 and (1.0 + 0.14 * (ST.score_pulse / 0.24)) or 1.0
            local tsz = floor(28 * sc * pulse_boost)
            local tw = UTIL.measure_text(cv, total_str, tsz)
            local tx = clip_x + 18 * sc
            local ty = (top_ln.y_cur or base_y) - (tsz - top_sz) * 0.45
            UTIL.draw_bf3_glow_text(cv, total_str, tx, ty, tsz, PAT.col_bf3_main, 255, tw)
        end
    end

    cv:finish()
    ST.feed_cleared = false
end

function UTIL.update_killfeed(dt)
    if not CFG.kf_enabled then
        ST.kf_lines = {}
        return
    end
    local kf = ST.kf_lines
    local n = #kf
    if n == 0 then return end
    local sh = ST.last_sh or 1080
    local sc = CFG.kf_scale or 1.0
    local row_gap = 24 * sc
    local base_y = sh * (CFG.kf_y_frac or 0.84)
    local lerp_k = min(1, dt * 11.0 * (CFG.anim_mult or 1.0))

    local active_total = 0
    for i = 1, n do
        if not kf[i].exiting then
            active_total = active_total + 1
        end
    end

    local slot = 0
    local changed = false
    for i = 1, n do
        local kl = kf[i]
        local prev_yq = kl.y_cur and floor(kl.y_cur) or -99999
        local prev_aq = floor((kl.enter_alpha or 1) * (kl.exit_alpha or 1) * 20)
        if kl.exiting then
            kl.exit_alpha = max(0, kl.exit_alpha - dt * 6.5 * (CFG.exit_mult or 1.0))
        else
            slot = slot + 1
            local target_y = base_y - (active_total - slot) * row_gap
            if kl.y_cur == nil then
                kl.y_cur = target_y + row_gap * 0.5
            else
                kl.y_cur = kl.y_cur + (target_y - kl.y_cur) * lerp_k
                if abs(target_y - kl.y_cur) < 0.5 then
                    kl.y_cur = target_y
                end
            end
            if kl.enter_alpha < 1 then
                kl.enter_alpha = min(1, kl.enter_alpha + dt * 8.0 * (CFG.anim_mult or 1.0))
            end
            kl.hold_left = (kl.hold_left or 0) - dt
            if kl.hold_left <= 0 then
                kl.exiting = true
            end
        end
        if floor(kl.y_cur or 0) ~= prev_yq or floor((kl.enter_alpha or 1) * (kl.exit_alpha or 1) * 20) ~= prev_aq then
            changed = true
        end
    end

    for i = #kf, 1, -1 do
        if kf[i].exiting and kf[i].exit_alpha <= 0 then
            table.remove(kf, i)
            changed = true
        end
    end
    if changed then
        ST.kf_dirty = true
    end
end

function UTIL.draw_killfeed()
    local cv = UI.cv_killfeed
    if not cv then return end
    local kf = ST.kf_lines
    if not CFG.kf_enabled or #kf == 0 then
        if not ST.kf_cleared then
            cv:clear()
            ST.kf_cleared = true
            ST.kf_dirty = false
        end
        return
    end
    if not ST.kf_cleared and not ST.kf_dirty then
        return
    end
    if not ST.kf_cleared and (ST.clock - ST.last_kf_draw_at) < 0.0155 then
        return
    end
    ST.kf_dirty = false
    ST.last_kf_draw_at = ST.clock

    local s = cv:screen()
    local sw = (s and s.w) or 1920
    local sh = (s and s.h) or 1080
    ST.last_sh = sh
    local sc = CFG.kf_scale or 1.0
    local sz = max(13, floor(17 * sc))
    local cx = sw * 0.5
    local base_y = sh * (CFG.kf_y_frac or 0.84)

    cv:begin()
    -- Pure text ONLY, ZERO glow (crisp 1px dark shadow for legibility)
    for i = 1, #kf do
        local kl = kf[i]
        local alpha = floor(255 * (kl.enter_alpha or 1) * (kl.exit_alpha or 1))
        if alpha > 2 then
            local y_pos = kl.y_cur or base_y
            local w_str = kl.sep_l .. kl.weapon .. kl.sep_r
            local wp = UTIL.measure_text(cv, kl.player, sz)
            local ww = UTIL.measure_text(cv, w_str, sz)
            local we = UTIL.measure_text(cv, kl.enemy, sz)
            local tx = cx - (wp + ww + we) * 0.5
            local shadow_opt = text_opt(sz, 0, 0, 0, alpha * 0.85)
            cv:text(kl.player, tx + 1, y_pos + 1, shadow_opt)
            cv:text(kl.player, tx, y_pos, text_opt(sz, PAT.col_kf_player[1], PAT.col_kf_player[2], PAT.col_kf_player[3], alpha))
            tx = tx + wp
            cv:text(w_str, tx + 1, y_pos + 1, shadow_opt)
            cv:text(w_str, tx, y_pos, text_opt(sz, PAT.col_kf_weapon[1], PAT.col_kf_weapon[2], PAT.col_kf_weapon[3], alpha))
            tx = tx + ww
            cv:text(kl.enemy, tx + 1, y_pos + 1, shadow_opt)
            cv:text(kl.enemy, tx, y_pos, text_opt(sz, PAT.col_kf_enemy[1], PAT.col_kf_enemy[2], PAT.col_kf_enemy[3], alpha))
        end
    end
    cv:finish()
    ST.kf_cleared = false
end

function UTIL.update_ribbon(dt)
    if not CFG.ribbons_enabled then
        ST.ribbon_active = nil
        ST.ribbon_queue = {}
        return
    end
    if not ST.ribbon_active then
        if #ST.ribbon_queue == 0 then return end
        local nxt = table.remove(ST.ribbon_queue, 1)
        local def = UTIL.RIBBON_DEFS and UTIL.RIBBON_DEFS[nxt.id]
        if not def then return end
        local l = get_lang()
        local base_title = def[l] or def.en
        local full = (nxt.count and nxt.count > 1) and (base_title .. ' x' .. tostring(nxt.count)) or base_title
        ST.ribbon_active = {
            id = nxt.id,
            full = full,
            t = 0,
        }
        ST.ribbon_dirty = true
        UTIL.play_sfx('ribbon:1', 'ribbon', 1.0)
        return
    end

    local act = ST.ribbon_active
    local prev_t = act.t
    local r_rate = (act.t > 2.60) and CFG.exit_mult or CFG.anim_mult
    act.t = act.t + dt * r_rate
    if act.t >= 2.98 then
        ST.ribbon_active = nil
        ST.ribbon_dirty = true
        return
    end
    -- Static hold (0.72..2.60) does not need per-frame redraws
    if prev_t >= 0.72 and act.t <= 2.60 and not ST.ribbon_dirty then
        return
    end
    ST.ribbon_dirty = true
end

local function mos_hash(n)
    local x = (n * 1103515245 + 12345) % 2147483647
    return (x % 997) / 997.0
end

function UTIL.draw_ribbon()
    local cv = UI.cv_ribbon
    if not cv then return end
    local act = ST.ribbon_active
    if not CFG.ribbons_enabled or not act then
        if not ST.ribbon_cleared then
            cv:clear()
            ST.ribbon_cleared = true
            ST.ribbon_dirty = false
        end
        return
    end
    if not ST.ribbon_cleared and not ST.ribbon_dirty and ST.last_ribbon_cfg_ver == ST.cfg_ver then
        return
    end
    if not ST.ribbon_cleared and (ST.clock - ST.last_ribbon_draw_at) < 0.0155 then
        return
    end
    ST.ribbon_dirty = false
    ST.last_ribbon_cfg_ver = ST.cfg_ver
    ST.last_ribbon_draw_at = ST.clock

    local s = cv:screen()
    local sw = (s and s.w) or 1920
    local sh = (s and s.h) or 1080
    local sc = CFG.ribbon_scale or 1.0
    local yf = CFG.ribbon_y_frac or 0.15
    local cx = sw * 0.5
    local cy = sh * yf
    local base_w = 240 * sc
    local base_h = 120 * sc
    local t = act.t

    local title_alpha = 0
    if t >= 0.08 and t < 0.36 then
        title_alpha = floor(255 * clamp((t - 0.08) / 0.28, 0, 1))
    elseif t >= 0.36 and t <= 2.60 then
        title_alpha = 255
    elseif t > 2.60 and t < 2.86 then
        title_alpha = floor(255 * clamp(1.0 - (t - 2.60) / 0.26, 0, 1))
    end

    local underglow_alpha = 0
    if CFG.glow_enabled then
        if t < 0.30 then
            underglow_alpha = floor(195 * clamp(t / 0.30, 0, 1))
        elseif t <= 2.60 then
            underglow_alpha = 195
        elseif t < 2.94 then
            underglow_alpha = floor(195 * clamp(1.0 - (t - 2.60) / 0.34, 0, 1))
        end
    end

    local mos = PAT.ribbon_mosaic[act.id]
    local img_path = 'mods/local/bf3_killfeed/img/' .. act.id

    local function draw_mosaic(scale_m, alpha_m, min_row, scatter_amt)
        if not mos or alpha_m <= 2 then return end
        local dw = base_w * scale_m
        local dh = base_h * scale_m
        local ox = cx - dw * 0.5
        local oy = cy - dh * 0.5
        local cols = mos.cols or 16
        local rows = mos.rows or 8
        local cw = dw / cols
        local ch = dh / rows
        local cells = mos.cells
        local pad = max(0.8, 1.2 * sc * scale_m)
        local frame_bucket = floor(t * 15)
        for j = 1, #cells, 3 do
            local c = cells[j]
            local r = cells[j + 1]
            if r >= min_row then
                local q = cells[j + 2]
                local dc, dr = 0, 0
                if scatter_amt and scatter_amt > 0 then
                    local h1 = mos_hash(j + frame_bucket * 31)
                    if h1 < 0.25 then
                        local h2 = mos_hash(j * 7 + frame_bucket * 17)
                        local h3 = mos_hash(j * 13 + frame_bucket * 23)
                        dc = floor((h2 - 0.5) * 6.5 * scatter_amt)
                        dr = floor((h3 - 0.5) * 3.5 * scatter_amt)
                    end
                end
                local cr = 26 + q * 22
                local cg = 115 + q * 30
                local cb = 205 + q * 12
                local ca = min(255, alpha_m * (0.68 + q * 0.08))
                cv:rect(ox + (c + dc) * cw + pad * 0.5, oy + (r + dr) * ch + pad * 0.5, cw - pad, ch - pad, UTIL.rgba(cr, cg, cb, ca))
            end
        end
        if scatter_amt and scatter_amt > 0 then
            for k = 1, 12 do
                local hx = mos_hash(k * 97 + frame_bucket * 43)
                local hy = mos_hash(k * 151 + frame_bucket * 61)
                local hs = mos_hash(k * 211 + frame_bucket * 19)
                local gc = floor((hx * (cols + 6)) - 3)
                local gr = floor((hy * (rows + 4)) - 2)
                if gr >= min_row - 1 then
                    local bscale = 0.65 + hs * 0.90
                    local sa = min(255, alpha_m * (0.48 + hs * 0.42))
                    cv:rect(ox + gc * cw, oy + gr * ch, cw * bscale, ch * (0.55 + hs * 0.55), UTIL.rgba(55 + floor(hs * 85), 165 + floor(hs * 75), 255, sa))
                end
            end
        end
    end

    cv:begin()

    if underglow_alpha > 2 then
        local glow_sc = (t > 2.72) and clamp(1.0 - (t - 2.72) / 0.26, 0.15, 1.0) or 1.0
        UTIL.draw_blue_ellipse_glow(cv, cx, cy + base_h * 0.14, base_w * 0.68 * glow_sc, base_h * 0.42 * glow_sc, underglow_alpha)
    end

    if t < 0.30 then
        local p = clamp(t / 0.30, 0, 1)
        draw_mosaic(0.94 + 0.06 * p, floor(255 * p), 0, 1.0)
    elseif t < 0.72 then
        local p = clamp((t - 0.30) / 0.42, 0, 1)
        local ox = cx - base_w * 0.5
        local oy = cy - base_h * 0.5
        cv:image(img_path, ox, oy, base_w, base_h, { color = UTIL.rgba(255, 255, 255, 255) })
        local rows = (mos and mos.rows) or 8
        local min_row = floor(p * rows)
        draw_mosaic(1.0, 235, min_row, 1.0 - p * 0.45)
        local scan_y = oy + base_h * p
        local band_defs = {
            { off = -10, h = 2, w_mul = 0.86, col = { 110, 214, 255 }, a = 150 },
            { off = -4,  h = 4, w_mul = 1.06, col = { 42, 168, 255 },  a = 210 },
            { off = 0,   h = 3, w_mul = 1.14, col = { 230, 248, 255 }, a = 245 },
            { off = 5,   h = 6, w_mul = 0.94, col = { 30, 150, 255 },  a = 190 },
            { off = 13,  h = 2, w_mul = 1.02, col = { 150, 226, 255 }, a = 140 },
        }
        for b = 1, #band_defs do
            local bd = band_defs[b]
            local by = scan_y + bd.off * sc
            if by >= oy - 8 * sc and by <= oy + base_h + 8 * sc then
                local bw = base_w * bd.w_mul
                local bh = max(1.5, bd.h * sc)
                cv:rect(cx - bw * 0.5, by, bw, bh, UTIL.rgba(bd.col[1], bd.col[2], bd.col[3], bd.a))
            end
        end
    elseif t < 2.60 then
        local ox = cx - base_w * 0.5
        local oy = cy - base_h * 0.5
        cv:image(img_path, ox, oy, base_w, base_h, { color = UTIL.rgba(255, 255, 255, 255) })
    elseif t < 2.72 then
        local p = clamp((t - 2.60) / 0.12, 0, 1)
        local ox = cx - base_w * 0.5
        local oy = cy - base_h * 0.5
        cv:image(img_path, ox, oy, base_w, base_h, { color = UTIL.rgba(255, 255, 255, floor(255 * (1.0 - p))) })
        draw_mosaic(1.0, floor(255 * p), 0, 0.85)
    else
        local p = clamp((t - 2.72) / 0.26, 0, 1)
        draw_mosaic(1.0 - p * 0.92, floor(255 * (1.0 - p)), 0, 1.15)
    end

    if title_alpha > 2 then
        local sz = max(14, floor(21 * sc))
        local full_w = UTIL.measure_text(cv, act.full, sz)
        local tx = cx - full_w * 0.5
        local title_y = cy - base_h * 0.36 - sz - 8 * sc
        UTIL.draw_bf3_glow_text(cv, act.full, tx, title_y, sz, PAT.col_bf3_main, title_alpha, full_w)
    end

    cv:finish()
    ST.ribbon_cleared = false
end

function UTIL.push_strat_ready(sname, scol)
    if not CFG.strat_ready_enabled then return end
    local full = s_format(T('strat_ready_fmt'), tostring(sname or T('stratagem')))
    ST.strat_queue[#ST.strat_queue + 1] = { text = full, color = scol or PAT.col_strat }
end

function UTIL.update_strat_ready(dt)
    if not CFG.strat_ready_enabled then
        ST.strat_active = nil
        ST.strat_queue = {}
        return
    end
    if not ST.strat_active then
        if #ST.strat_queue == 0 then return end
        local nxt = table.remove(ST.strat_queue, 1)
        ST.strat_active = {
            full = nxt.text,
            color = nxt.color or PAT.col_strat,
            t = 0,
        }
        ST.strat_dirty = true
        return
    end

    local act = ST.strat_active
    local prev_t = act.t
    act.t = act.t + dt * (CFG.strat_anim_mult or 1.0)
    if act.t >= 2.68 then
        ST.strat_active = nil
        ST.strat_dirty = true
        return
    end
    -- Static hold (0.30..2.35) skips redundant redraws
    if prev_t >= 0.30 and act.t <= 2.35 and not ST.strat_dirty then
        return
    end
    ST.strat_dirty = true
end

function UTIL.draw_strat_ready()
    local cv = UI.cv_strat
    if not cv then return end
    local act = ST.strat_active
    if not CFG.strat_ready_enabled or not act then
        if not ST.strat_cleared then
            cv:clear()
            ST.strat_cleared = true
            ST.strat_dirty = false
        end
        return
    end

    local t = act.t
    local alpha = 255
    if t < 0.30 then
        alpha = floor(255 * clamp(t / 0.30, 0, 1))
    elseif t > 2.35 then
        alpha = floor(255 * clamp(1.0 - (t - 2.35) / 0.33, 0, 1))
    end
    if alpha <= 2 then
        if not ST.strat_cleared then
            cv:clear()
            ST.strat_cleared = true
            ST.strat_dirty = false
        end
        return
    end

    local col = (CFG.strat_color_by_type and act.color) or PAT.col_bf3_main
    local cid = col[4] or 15
    if not ST.strat_cleared and not ST.strat_dirty
       and act.full == ST.last_strat_full and alpha == ST.last_strat_alpha
       and cid == ST.last_strat_col_id and ST.last_strat_cfg_ver == ST.cfg_ver then
        return
    end
    ST.last_strat_full = act.full
    ST.last_strat_alpha = alpha
    ST.last_strat_col_id = cid
    ST.last_strat_cfg_ver = ST.cfg_ver
    ST.strat_dirty = false
    ST.last_strat_draw_at = ST.clock

    local s = cv:screen()
    local sw = (s and s.w) or 1920
    local sh = (s and s.h) or 1080
    local sc = CFG.strat_scale or 1.0
    local yf = CFG.strat_y_frac or 0.25
    local cx = sw * 0.5
    local cy = sh * yf
    local sz = max(14, floor(24 * sc))
    local full_w = UTIL.measure_text(cv, act.full, sz)

    cv:begin()
    UTIL.draw_bf3_glow_text(cv, act.full, cx - full_w * 0.5, cy - sz * 0.5, sz, col, alpha, full_w, col)
    cv:finish()
    ST.strat_cleared = false
end

function UTIL.update_aim_scale(aim, pw, ph)
    if type(pw) ~= 'number' or type(ph) ~= 'number' or pw <= 0 or ph <= 0 then return end
    if pw ~= ST.aim_cal_pw or ph ~= ST.aim_cal_ph then
        ST.aim_cal_pw = pw
        ST.aim_cal_ph = ph
        ST.aim_render_scale = 1.0
        ST.aim_cal_samples = 0
    end
    if type(aim) ~= 'table' or type(aim.screen) ~= 'table' then return end
    local ax = tonumber(aim.screen.x)
    local ay = tonumber(aim.screen.y)
    if not ax or not ay or ax <= 1 or ay <= 1 then return end
    local kx = ax / (pw * 0.5)
    local ky = ay / (ph * 0.5)
    if kx < 0.25 or kx > 2.2 or ky < 0.25 or ky > 2.2 then return end
    local centered = false
    local cam = type(aim.camera) == 'table' and aim.camera or nil
    local fwd = type(aim.forward) == 'table' and aim.forward or nil
    local pt = (type(aim.impact) == 'table' and aim.impact)
        or (type(aim.target) == 'table' and aim.target)
        or (type(aim.camera_point) == 'table' and aim.camera_point)
        or nil
    if cam and fwd and pt
       and type(cam.x) == 'number' and type(fwd.x) == 'number' and type(pt.x) == 'number' then
        local dx = pt.x - cam.x
        local dy = pt.y - cam.y
        local dz = (pt.z or 0) - (cam.z or 0)
        local len = sqrt(dx * dx + dy * dy + dz * dz)
        local flen = sqrt(fwd.x * fwd.x + fwd.y * fwd.y + (fwd.z or 0) * (fwd.z or 0))
        if len > 0.5 and flen > 0.5 then
            local cos_a = (dx * fwd.x + dy * fwd.y + dz * (fwd.z or 0)) / (len * flen)
            if cos_a >= 0.9995 then
                centered = true
            end
        end
    elseif aim.aiming == true and abs(kx - ky) <= 0.025 then
        centered = true
    end
    if not centered or abs(kx - ky) > 0.04 then return end
    local k = (kx + ky) * 0.5
    if abs(k - 1.0) <= 0.03 then
        k = 1.0
    end
    if ST.aim_cal_samples == 0 or abs(k - ST.aim_render_scale) > 0.08 then
        ST.aim_render_scale = k
        ST.aim_cal_samples = 1
    else
        ST.aim_render_scale = ST.aim_render_scale * 0.75 + k * 0.25
        if abs(ST.aim_render_scale - 1.0) <= 0.025 then
            ST.aim_render_scale = 1.0
        end
        ST.aim_cal_samples = min(64, ST.aim_cal_samples + 1)
    end
end

local function safe_aim(D)
    local ok, aim = pcall(D.aim)
    if ok and type(aim) == 'table' then return aim end
    return nil
end

function UTIL.draw_hitmarker(D)
    local cv = UI.cv_hit
    if not cv then return end
    if not CFG.crosshair_enabled or ST.hit_timer <= 0 then
        if not ST.hit_cleared then
            cv:clear()
            ST.hit_cleared = true
            ST.hit_dirty = false
        end
        return
    end

    local s = cv:screen()
    local sw = (s and s.w) or 1920
    local sh = (s and s.h) or 1080
    local pw = (s and s.pixel_w) or sw
    local ph = (s and s.pixel_h) or sh
    local cx, cy = sw * 0.5, sh * 0.5

    if CFG.follow_aim and D and type(D.aim) == 'function' then
        local aim = safe_aim(D)
        if aim and type(aim.screen) == 'table' then
            UTIL.update_aim_scale(aim, pw, ph)
            local ax = tonumber(aim.screen.x)
            local ay = tonumber(aim.screen.y)
            if ax and ay and pw > 0 and ph > 0 then
                local k = ST.aim_render_scale or 1.0
                local rx = ax * (sw / (pw * k))
                local ry = ay * (sh / (ph * k))
                if rx > 20 and rx < (sw - 20) and ry > 20 and ry < (sh - 20) then
                    cx, cy = rx, ry
                end
            end
        end
    end

    local frac = clamp(ST.hit_timer / max(0.01, ST.hit_dur), 0, 1)
    local alpha = floor(255 * frac)
    local aq = floor(frac * 24)
    local icx = floor(cx)
    local icy = floor(cy)
    local is_k = ST.hit_is_kill and true or false
    if not ST.hit_cleared and not ST.hit_dirty
       and is_k == ST.last_hit_is_kill and aq == ST.last_hit_alpha_q
       and icx == ST.last_hit_cx and icy == ST.last_hit_cy
       and ST.last_hit_cfg_ver == ST.cfg_ver then
        return
    end
    if not ST.hit_cleared and not is_k and (ST.clock - ST.last_hit_draw_at) < 0.0155 then
        return
    end
    ST.last_hit_is_kill = is_k
    ST.last_hit_alpha_q = aq
    ST.last_hit_cx = icx
    ST.last_hit_cy = icy
    ST.last_hit_cfg_ver = ST.cfg_ver
    ST.hit_dirty = false
    ST.last_hit_draw_at = ST.clock

    local hsc = CFG.hitmarker_scale or 1.0
    local gap, len, thick, col
    if is_k then
        local pop = (1.0 - frac) * 5.0 * hsc
        gap = 8 * hsc + pop
        len = 13 * hsc
        thick = 2.6 * hsc
        col = UTIL.rgba(255, 59, 31, alpha)
    else
        gap = 7 * hsc
        len = 9 * hsc
        thick = 2.0 * hsc
        col = UTIL.rgba(255, 255, 255, alpha)
    end

    local d1 = gap * 0.7071
    local d2 = (gap + len) * 0.7071

    cv:begin()
    cv:line(cx - d2, cy - d2, cx - d1, cy - d1, thick, col)
    cv:line(cx + d1, cy - d1, cx + d2, cy - d2, thick, col)
    cv:line(cx - d2, cy + d2, cx - d1, cy + d1, thick, col)
    cv:line(cx + d1, cy + d1, cx + d2, cy + d2, thick, col)
    cv:finish()
    ST.hit_cleared = false
end

return true
