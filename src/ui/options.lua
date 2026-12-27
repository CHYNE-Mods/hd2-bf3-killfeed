-- HD2 BF3 Kill Feedback v0.3.0: ModOptionsMenu trilingual registration, _last_opt_vals no-op guard, and cfg_ver tracking.
local floor = math.floor
local s_match = string.match
local s_lower = string.lower
local s_sub = string.sub
local type = type
local tonumber = tonumber
local pairs = pairs
local ipairs = ipairs

local _state = require('mods/local/bf3_killfeed/core/state')
local CFG = _state.CFG
local ST = _state.ST
local UI = _state.UI
local UTIL = _state.UTIL
local get_lang = UTIL.get_lang

function UTIL.parse_mult(val, lo, hi, fallback)
    local num = tonumber(val)
    if not num and type(val) == 'string' then
        num = tonumber(s_match(val, '([%d%.]+)'))
    end
    if not num then return fallback end
    return UTIL.clamp(num, lo, hi)
end

local LANG_CHOICES = { 'auto', 'zh_cn', 'zh_tw', 'en' }

local function mark_ui_dirty()
    ST.cfg_ver = ST.cfg_ver + 1
    ST.feed_dirty = true
    ST.feed_struct_dirty = true
    ST.kf_dirty = true
    ST.ribbon_dirty = true
    ST.strat_dirty = true
    ST.hit_dirty = true
end

local _last_opt_vals = {}
function UTIL.apply_option(key, val)
    if _last_opt_vals[key] == val then return end
    _last_opt_vals[key] = val
    if key == 'bf3_kf_enabled' and type(val) == 'boolean' then
        CFG.enabled = val
        if not val then UTIL.reset_runtime() end
    elseif key == 'bf3_kf_lang' then
        local mapped = nil
        if type(val) == 'number' then
            mapped = LANG_CHOICES[floor(val)]
        elseif type(val) == 'string' then
            local low = s_lower(val)
            if low == 'auto' or low == 'zh_cn' or low == 'zh_tw' or low == 'en' then
                mapped = low
            elseif low == 'sc' then
                mapped = 'zh_cn'
            elseif low == 'tc' then
                mapped = 'zh_tw'
            end
        end
        if mapped and mapped ~= CFG.lang then
            CFG.lang = mapped
            mark_ui_dirty()
        end
    elseif key == 'bf3_kf_font_size' then
        local sc = UTIL.parse_mult(val, 0.7, 1.6, 1.0)
        if sc ~= CFG.feed_scale then
            CFG.feed_scale = sc
            mark_ui_dirty()
        end
    elseif key == 'bf3_kf_max_lines' then
        local ml = floor(UTIL.parse_mult(val, 2, 12, 7) + 0.5)
        if ml ~= CFG.max_lines then
            CFG.max_lines = ml
            mark_ui_dirty()
        end
    elseif key == 'bf3_kf_anim_speed' then
        CFG.anim_mult = UTIL.parse_mult(val, 0.5, 3.0, 1.0)
    elseif key == 'bf3_kf_exit_speed' then
        CFG.exit_mult = UTIL.parse_mult(val, 0.5, 3.0, 1.0)
    elseif key == 'bf3_kf_y_pos' then
        local yf = UTIL.parse_mult(val, 0.45, 0.80, 0.62)
        if yf ~= CFG.feed_y_frac then
            CFG.feed_y_frac = yf
            mark_ui_dirty()
        end
    elseif key == 'bf3_kf_hold_time' then
        CFG.hold_time = UTIL.parse_mult(val, 1.5, 6.0, 3.2)
    elseif key == 'bf3_kf_bonus_hold_time' then
        CFG.bonus_hold_time = UTIL.parse_mult(val, 0.8, 4.0, 1.6)
    elseif key == 'bf3_kf_glow_enabled' and type(val) == 'boolean' then
        if val ~= CFG.glow_enabled then
            CFG.glow_enabled = val
            mark_ui_dirty()
        end
    elseif key == 'bf3_kf_banner_enabled' and type(val) == 'boolean' then
        CFG.kf_enabled = val
        if not val and UI.cv_killfeed then
            ST.kf_lines = {}
            pcall(function() UI.cv_killfeed:clear() end)
            ST.kf_cleared = true
            ST.kf_dirty = true
        end
    elseif key == 'bf3_kf_banner_scale' then
        local ksc = UTIL.parse_mult(val, 0.7, 1.5, 1.0)
        if ksc ~= CFG.kf_scale then
            CFG.kf_scale = ksc
            ST.kf_dirty = true
        end
    elseif key == 'bf3_kf_banner_y' then
        local kyf = UTIL.parse_mult(val, 0.72, 0.94, 0.84)
        if kyf ~= CFG.kf_y_frac then
            CFG.kf_y_frac = kyf
            ST.kf_dirty = true
        end
    elseif key == 'bf3_kf_banner_hold' then
        CFG.kf_hold_time = UTIL.parse_mult(val, 0.8, 4.0, 2.0)
    elseif key == 'bf3_kf_player_name_mode' then
        local next_mode = CFG.player_name_mode
        if val == 1 or val == 'auto' then
            next_mode = 'auto'
        elseif val == 2 or val == 'title' then
            next_mode = 'title'
        elseif val == 3 or val == 'short' then
            next_mode = 'short'
        end
        if next_mode ~= CFG.player_name_mode then
            CFG.player_name_mode = next_mode
            ST.cached_player_name = nil
            ST.kf_dirty = true
        end
    elseif key == 'bf3_kf_crosshair' and type(val) == 'boolean' then
        CFG.crosshair_enabled = val
        if not val and UI.cv_hit then
            pcall(function() UI.cv_hit:clear() end)
            ST.hit_cleared = true
        end
    elseif key == 'bf3_kf_follow_aim' and type(val) == 'boolean' then
        CFG.follow_aim = val
    elseif key == 'bf3_kf_hitmarker_scale' then
        local hsc = UTIL.parse_mult(val, 0.5, 2.0, 1.0)
        if hsc ~= CFG.hitmarker_scale then
            CFG.hitmarker_scale = hsc
            ST.hit_dirty = true
        end
    elseif key == 'bf3_kf_sfx_enabled' and type(val) == 'boolean' then
        CFG.sfx_enabled = val
    elseif key == 'bf3_kf_dot_sfx_enabled' and type(val) == 'boolean' then
        CFG.dot_sfx_enabled = val
    elseif key == 'bf3_kf_ribbon_sfx_enabled' and type(val) == 'boolean' then
        CFG.ribbon_sfx_enabled = val
    elseif key == 'bf3_kf_strat_ready_enabled' and type(val) == 'boolean' then
        CFG.strat_ready_enabled = val
        if not val and UI.cv_strat then
            ST.strat_active = nil
            ST.strat_queue = {}
            pcall(function() UI.cv_strat:clear() end)
            ST.strat_cleared = true
            ST.strat_dirty = true
        end
    elseif key == 'bf3_kf_mission_strat_ready' and type(val) == 'boolean' then
        CFG.mission_strat_ready_enabled = val
    elseif key == 'bf3_kf_strat_color_by_type' and type(val) == 'boolean' then
        CFG.strat_color_by_type = val
        ST.strat_dirty = true
    elseif key == 'bf3_kf_strat_scale' then
        local ssc = UTIL.parse_mult(val, 0.6, 1.6, 1.0)
        if ssc ~= CFG.strat_scale then
            CFG.strat_scale = ssc
            ST.strat_dirty = true
        end
    elseif key == 'bf3_kf_strat_y' then
        local syf = UTIL.parse_mult(val, 0.05, 0.45, 0.25)
        if syf ~= CFG.strat_y_frac then
            CFG.strat_y_frac = syf
            ST.strat_dirty = true
        end
    elseif key == 'bf3_kf_strat_anim_speed' then
        CFG.strat_anim_mult = UTIL.parse_mult(val, 0.5, 3.0, 1.0)
    elseif key == 'bf3_kf_sfx_volume' then
        CFG.sfx_volume = floor(UTIL.parse_mult(val, 0, 100, 80) + 0.5)
    elseif key == 'bf3_kf_ribbons_enabled' and type(val) == 'boolean' then
        CFG.ribbons_enabled = val
        if not val and UI.cv_ribbon then
            ST.ribbon_active = nil
            ST.ribbon_queue = {}
            pcall(function() UI.cv_ribbon:clear() end)
            ST.ribbon_cleared = true
            ST.ribbon_dirty = true
        end
    elseif key == 'bf3_kf_ribbon_scale' then
        local rsc = UTIL.parse_mult(val, 0.6, 1.6, 1.0)
        if rsc ~= CFG.ribbon_scale then
            CFG.ribbon_scale = rsc
            ST.ribbon_dirty = true
        end
    elseif key == 'bf3_kf_ribbon_y' then
        local ryf = UTIL.parse_mult(val, 0.08, 0.35, 0.15)
        if ryf ~= CFG.ribbon_y_frac then
            CFG.ribbon_y_frac = ryf
            ST.ribbon_dirty = true
        end
    elseif key == 'bf3_kf_helllog_export' and type(val) == 'boolean' then
        CFG.helllog_export = val
    elseif key == 'bf3_kf_test_preview' and type(val) == 'boolean' then
        if val ~= ST.test_preview then
            ST.test_preview = val
            ST.preview_timer = 0
            if not val and not ST.in_mission then
                UTIL.reset_runtime()
            end
        end
    end
end

function UTIL.sync_options(context)
    local menu = ST.menu_ref
    if menu and type(menu.get) == 'function' then
        for _, id in ipairs(ST.opt_ids) do
            local ok, v = pcall(menu.get, id)
            if ok and v ~= nil then
                UTIL.apply_option(id, v)
            end
        end
        if ST.menu_uses_strings and ST.menu_ref and get_lang() ~= ST.menu_last_lang then
            UTIL.register_options(context, true)
        end
    elseif type(context) == 'table' and type(context.settings) == 'table' then
        for k, v in pairs(context.settings) do
            UTIL.apply_option(k, v)
        end
    end
end

function UTIL.register_options(context, force_refresh)
    local cand = rawget(_G, 'ModOptionsMenu')
    if type(cand) ~= 'table' or type(cand.provider) ~= 'string' or s_sub(cand.provider, 1, 3) ~= 'MDL' then return end
    if type(cand.register_option) ~= 'function' or type(cand.get) ~= 'function' then return end
    if ST.menu_ref == cand and not force_refresh then return end

    local ok_lang, saved_lang = pcall(cand.get, 'bf3_kf_lang')
    if ok_lang and saved_lang ~= nil then
        UTIL.apply_option('bf3_kf_lang', saved_lang)
    end

    ST.menu_ref = cand
    if not force_refresh then
        ST.opt_ids = {}
        ST.menu_uses_strings = false
    end

    local function tr_now(en_s, cn_s, tw_s)
        local l = get_lang()
        if l == 'zh_cn' then return cn_s end
        if l == 'zh_tw' then return tw_s end
        return en_s
    end
    local function tr(en_s, cn_s, tw_s)
        return { en_s, cn_s, tw_s }
    end
    local function eval_tr(t)
        if type(t) == 'table' then
            return tr_now(t[1], t[2], t[3])
        end
        return t
    end
    local function fn_tr(t)
        return function()
            return tr_now(t[1], t[2], t[3])
        end
    end
    local mod_title = tr('BF3 Kill Feedback', 'BF3 击杀反馈', 'BF3 擊殺回饋')
    local mod_id = 'mods/local/bf3_killfeed'

    local defs = {
        { id = 'bf3_kf_enabled', spec = { mod = mod_title, mod_id = mod_id, type = 'toggle', label = tr('Enable Kill Feedback', '启用击杀反馈', '啟用擊殺回饋'), description = tr('Master switch for BF3 kill feedback.', '总开关：战地3风格击杀得分条与底部击杀条。', '總開關：戰地3風格擊殺得分條與底部擊殺條。'), default = true } },
        { id = 'bf3_kf_lang', spec = { mod = mod_title, mod_id = mod_id, type = 'choice', label = tr('Language (SC/TC/EN)', '简繁英切换', '簡繁英切換'), description = tr('Switch feed text language: Auto / SC / TC / EN.', '切换击杀信息语言：自动 / 简体中文 / 繁體中文 / English。', '切換擊殺訊息語言：自動 / 簡體中文 / 繁體中文 / English。'), choices = { tr('Auto', '自动', '自動'), tr('SC', '简体中文', '简体中文'), tr('TC', '繁體中文', '繁體中文'), tr('EN', 'English', 'English') }, default = 1 } },
        { id = 'bf3_kf_font_size', spec = { mod = mod_title, mod_id = mod_id, type = 'slider', label = tr('Score Feed Font Size', '得分条字体大小', '得分條字體大小'), description = tr('Scale the BF3 score feed text and burst total.', '调整战地3主得分条与本波总分字体倍率。', '調整戰地3主得分條與本波總分字體倍率。'), min = 0.7, max = 1.6, step = 0.05, default = 1.0 } },
        { id = 'bf3_kf_max_lines', spec = { mod = mod_title, mod_id = mod_id, type = 'slider', label = tr('Max Score Lines', '得分条最大行数', '得分條最大行數'), description = tr('Maximum visible BF3 score feed lines (2 - 12).', '主得分条最多同时显示的行数（2 ~ 12）。', '主得分條最多同時顯示的行數（2 ~ 12）。'), min = 2, max = 12, step = 1, default = 7 } },
        { id = 'bf3_kf_y_pos', spec = { mod = mod_title, mod_id = mod_id, type = 'slider', label = tr('Score Feed Vertical Position', '得分条垂直位置', '得分條垂直位置'), description = tr('Vertical anchor for the BF3 score feed (0.45 - 0.80).', '调整主得分条在屏幕上的垂直高度（0.45 ~ 0.80）。', '調整主得分條在螢幕上的垂直高度（0.45 ~ 0.80）。'), min = 0.45, max = 0.80, step = 0.01, default = 0.62 } },
        { id = 'bf3_kf_hold_time', spec = { mod = mod_title, mod_id = mod_id, type = 'slider', label = tr('Primary Score Hold Time', '主击杀词条停留时间', '主擊殺詞條停留時間'), description = tr('Hold duration in seconds for primary kills and objectives.', '敌人击毙、重型摧毁与目标摧毁词条停留秒数。', '敵人擊斃、重型摧毀與目標摧毀詞條停留秒數。'), min = 1.5, max = 6.0, step = 0.1, default = 3.2 } },
        { id = 'bf3_kf_bonus_hold_time', spec = { mod = mod_title, mod_id = mod_id, type = 'slider', label = tr('Bonus Line Hold Time', '小奖励词条停留时间', '小獎勵詞條停留時間'), description = tr('Shorter hold duration in seconds for bonus score lines.', '爆头、连杀等小奖励词条停留秒数（建议短于主击杀）。', '爆頭、連殺等小獎勵詞條停留秒數（建議短於主擊殺）。'), min = 0.8, max = 4.0, step = 0.1, default = 1.6 } },
        { id = 'bf3_kf_anim_speed', spec = { mod = mod_title, mod_id = mod_id, type = 'slider', label = tr('Appear Animation Speed', '出现动画速度', '出現動畫速度'), description = tr('Right-to-left print and slide speed multiplier.', '右到左逐字打印与滑移补位速度倍率。', '右到左逐字列印與滑移補位速度倍率。'), min = 0.5, max = 3.0, step = 0.1, default = 1.0 } },
        { id = 'bf3_kf_exit_speed', spec = { mod = mod_title, mod_id = mod_id, type = 'slider', label = tr('Exit Animation Speed', '消失动画速度', '消失動畫速度'), description = tr('Right-slide clip exit speed multiplier.', '向右划出裁切与淡出消失速度倍率。', '向右劃出裁切與淡出消失速度倍率。'), min = 0.5, max = 3.0, step = 0.1, default = 1.0 } },
        { id = 'bf3_kf_glow_enabled', spec = { mod = mod_title, mod_id = mod_id, type = 'toggle', label = tr('BF3 Blue Glow', 'BF3 蓝色光晕', 'BF3 藍色光暈'), description = tr('Enable wide BF3 blue glow on score feed, ribbons, and stratagem ready banner.', '为主得分条、勋带标题与战备就绪提示启用大范围蓝色光晕（底部击杀条始终无光效）。', '為主得分條、勳帶標題與戰備就緒提示啟用大範圍藍色光暈（底部擊殺條始終無光效）。'), default = true } },
        { id = 'bf3_kf_banner_enabled', spec = { mod = mod_title, mod_id = mod_id, type = 'toggle', label = tr('Bottom Kill Banner', '底部纯文本击杀条', '底部純文字擊殺條'), description = tr('Show separate plain-text Player [Weapon] Enemy feed at bottom.', '在屏幕底部独立显示无光效的「玩家名 [武器] 敌人名」击杀信息。', '在螢幕底部獨立顯示無光效的「玩家名 [武器] 敵人名」擊殺訊息。'), default = true } },
        { id = 'bf3_kf_banner_scale', spec = { mod = mod_title, mod_id = mod_id, type = 'slider', label = tr('Kill Banner Font Size', '底部击杀条字号', '底部擊殺條字號'), description = tr('Scale bottom kill banner font size (0.7 - 1.5).', '调整底部纯文本击杀条字体倍率（0.7 ~ 1.5）。', '調整底部純文字擊殺條字體倍率（0.7 ~ 1.5）。'), min = 0.7, max = 1.5, step = 0.05, default = 1.0 } },
        { id = 'bf3_kf_banner_y', spec = { mod = mod_title, mod_id = mod_id, type = 'slider', label = tr('Kill Banner Vertical Position', '底部击杀条位置', '底部擊殺條位置'), description = tr('Vertical anchor for bottom kill banner (0.72 - 0.94).', '调整底部击杀条垂直高度（0.72 ~ 0.94）。', '調整底部擊殺條垂直高度（0.72 ~ 0.94）。'), min = 0.72, max = 0.94, step = 0.01, default = 0.84 } },
        { id = 'bf3_kf_banner_hold', spec = { mod = mod_title, mod_id = mod_id, type = 'slider', label = tr('Kill Banner Duration', '底部击杀条停留时间', '底部擊殺條停留時間'), description = tr('Display duration in seconds for bottom kill banner lines.', '底部击杀条单条停留秒数（建议短于得分条）。', '底部擊殺條單條停留秒數（建議短於得分條）。'), min = 0.8, max = 4.0, step = 0.1, default = 2.0 } },
        { id = 'bf3_kf_player_name_mode', spec = { mod = mod_title, mod_id = mod_id, type = 'choice', label = tr('Kill Banner Player Name', '击杀条玩家名来源', '擊殺條玩家名來源'), description = tr('Auto (Data Hub name fallback to Helldiver), Helldiver title, or short YOU.', '选择玩家名来源：自动读取（缺失回退绝地潜兵）/ 固定绝地潜兵 / 简短「你」。', '選擇玩家名來源：自動讀取（缺失回退絕地潛兵）/ 固定絕地潛兵 / 簡短「你」。'), choices = { tr('Auto', '自动', '自動'), tr('Helldiver', '绝地潜兵', '絕地潛兵'), tr('YOU', '你 / YOU', '你 / YOU') }, default = 1 } },
        { id = 'bf3_kf_crosshair', spec = { mod = mod_title, mod_id = mod_id, type = 'toggle', label = tr('Crosshair Hit/Killmarker', '准星命中/击杀反馈', '準星命中/擊殺回饋'), description = tr('Show white hitmarker on hit and red marker on kill.', '命中时显示白色准星标记，击杀时显示红色外弹标记。', '命中時顯示白色準星標記，擊殺時顯示紅色外彈標記。'), default = true } },
        { id = 'bf3_kf_follow_aim', spec = { mod = mod_title, mod_id = mod_id, type = 'toggle', label = tr('Hitmarker Follow Aim', '准星反馈跟随瞄准点', '準星回饋跟隨瞄準點'), description = tr('Follow dynamic aim reticle instead of fixed screen center.', '跟随动态瞄准准星位置而非固定屏幕正中。', '跟隨動態瞄準準星位置而非固定螢幕正中。'), default = true } },
        { id = 'bf3_kf_hitmarker_scale', spec = { mod = mod_title, mod_id = mod_id, type = 'slider', label = tr('Hitmarker Size', '命中反馈大小', '命中回饋大小'), description = tr('Scale the crosshair hit and killmarker size (0.5 - 2.0).', '调整准星命中与击杀反馈标记的大小倍率（0.5 ~ 2.0）。', '調整準星命中與擊殺回饋標記的大小倍率（0.5 ~ 2.0）。'), min = 0.5, max = 2.0, step = 0.05, default = 1.0 } },
        { id = 'bf3_kf_sfx_enabled', spec = { mod = mod_title, mod_id = mod_id, type = 'toggle', label = tr('Kill & Hit SFX', '击杀/命中音效', '擊殺/命中音效'), description = tr('Play kill and hit SFX with up to 8-step streak pitch-up.', '播放击杀与命中音效，连杀时尾段自动升调（最多8级）。', '播放擊殺與命中音效，連殺時尾段自動升調（最多8級）。'), default = true } },
        { id = 'bf3_kf_dot_sfx_enabled', spec = { mod = mod_title, mod_id = mod_id, type = 'toggle', label = tr('DoT Hit SFX (Fire / Gas)', '持续性伤害音效（火/毒）', '持續性傷害音效（火/毒）'), description = tr('Play hit SFX on fire/gas damage-over-time ticks.', '燃烧、毒气等持续性伤害跳字时是否播放命中音效。', '燃燒、毒氣等持續性傷害跳字時是否播放命中音效。'), default = true } },
        { id = 'bf3_kf_ribbon_sfx_enabled', spec = { mod = mod_title, mod_id = mod_id, type = 'toggle', label = tr('Ribbon SFX', '勋带音效', '勳帶音效'), description = tr('Play sound effect when a ribbon is awarded.', '获得勋带时播放提示音效。', '獲得勳帶時播放提示音效。'), default = true } },
        { id = 'bf3_kf_strat_ready_enabled', spec = { mod = mod_title, mod_id = mod_id, type = 'toggle', label = tr('Stratagem Ready Alert & SFX', '战备就绪提示与音效', '戰備就緒提示與音效'), description = tr('Play 5s cooldown countdown SFX and show fade-in/out ready banner.', '携带的战备冷却最后5秒播放倒数音效，就绪时淡入淡出提示。', '攜帶的戰略配備冷卻最後5秒播放倒數音效，就緒時淡入淡出提示。'), default = true } },
        { id = 'bf3_kf_mission_strat_ready', spec = { mod = mod_title, mod_id = mod_id, type = 'toggle', label = tr('Mission Stratagem Ready Alert', '任务战备就绪提示', '任務戰略配備就緒提示'), description = tr('Include Reinforce, Resupply, Hellbomb, Mission Portable Hellbomb, and SEAF Artillery.', '同时提示任务战备：增援（耗尽后冷却）、重新补给、地狱火炸弹、任务地狱火背包、SEAF大炮。', '同時提示任務戰略配備：增援（耗盡後冷卻）、重新補給、地獄火炸彈、任務地獄火背包、SEAF大砲。'), default = true } },
        { id = 'bf3_kf_strat_color_by_type', spec = { mod = mod_title, mod_id = mod_id, type = 'toggle', label = tr('Color Stratagem Alert by Type', '战备就绪文字按图标分色', '戰備就緒文字按圖示分色'), description = tr('Yellow (Mission), Green (Defensive), Blue (Support), Red (Offensive).', '按战备图标类别着色：任务黄、防御绿、支援蓝、进攻红。', '按戰略配備圖示類別著色：任務黃、防禦綠、支援藍、進攻紅。'), default = true } },
        { id = 'bf3_kf_strat_scale', spec = { mod = mod_title, mod_id = mod_id, type = 'slider', label = tr('Stratagem Ready Size', '战备就绪字体大小', '戰備就緒字體大小'), description = tr('Scale the top-screen stratagem ready banner (0.6 - 1.6).', '调整战备就绪提示文字缩放倍率（0.6 ~ 1.6）。', '調整戰備就緒提示文字縮放倍率（0.6 ~ 1.6）。'), min = 0.6, max = 1.6, step = 0.05, default = 1.0 } },
        { id = 'bf3_kf_strat_y', spec = { mod = mod_title, mod_id = mod_id, type = 'slider', label = tr('Stratagem Ready Vertical Position', '战备就绪垂直位置', '戰備就緒垂直位置'), description = tr('Vertical anchor for stratagem ready banner (0.05 - 0.45).', '调整战备就绪提示垂直位置（0.05 ~ 0.45）。', '調整戰備就緒提示垂直位置（0.05 ~ 0.45）。'), min = 0.05, max = 0.45, step = 0.01, default = 0.25 } },
        { id = 'bf3_kf_strat_anim_speed', spec = { mod = mod_title, mod_id = mod_id, type = 'slider', label = tr('Stratagem Ready Animation Speed', '战备就绪动画速度', '戰備就緒動畫速度'), description = tr('Fade-in/out speed multiplier for stratagem ready banner (0.5 - 3.0).', '调整战备就绪提示淡入淡出速度倍率（0.5 ~ 3.0）。', '調整戰備就緒提示淡入淡出速度倍率（0.5 ~ 3.0）。'), min = 0.5, max = 3.0, step = 0.1, default = 1.0 } },
        { id = 'bf3_kf_sfx_volume', spec = { mod = mod_title, mod_id = mod_id, type = 'slider', label = tr('SFX Volume', '音效音量', '音效音量'), description = tr('Adjust SFX playback volume (0 - 100).', '调整击杀、命中与勋带音效播放音量（0 ~ 100）。', '調整擊殺、命中與勳帶音效播放音量（0 ~ 100）。'), min = 0, max = 100, step = 5, default = 80 } },
        { id = 'bf3_kf_ribbons_enabled', spec = { mod = mod_title, mod_id = mod_id, type = 'toggle', label = tr('BF3 Ribbons', '勋带提示', '勳帶提示'), description = tr('Show top-center ribbons with blue mosaic and scanline transition.', '达成条件时在屏幕上方以蓝马赛克扫描线动画显示勋带。', '達成條件時在螢幕上方以藍馬賽克掃描線動畫顯示勳帶。'), default = true } },
        { id = 'bf3_kf_ribbon_scale', spec = { mod = mod_title, mod_id = mod_id, type = 'slider', label = tr('Ribbon Scale', '勋带大小', '勳帶大小'), description = tr('Scale the ribbon icon and title (0.6 - 1.6).', '调整顶部勋带图标与标题缩放倍率。', '調整頂部勳帶圖示與標題縮放倍率。'), min = 0.6, max = 1.6, step = 0.05, default = 1.0 } },
        { id = 'bf3_kf_ribbon_y', spec = { mod = mod_title, mod_id = mod_id, type = 'slider', label = tr('Ribbon Vertical Position', '勋带垂直位置', '勳帶垂直位置'), description = tr('Vertical anchor for ribbon banners (0.08 - 0.35).', '调整勋带在屏幕上方的垂直位置（0.08 ~ 0.35）。', '調整勳帶在螢幕上方的垂直位置（0.08 ~ 0.35）。'), min = 0.08, max = 0.35, step = 0.01, default = 0.15 } },
        { id = 'bf3_kf_helllog_export', spec = { mod = mod_title, mod_id = mod_id, type = 'toggle', label = tr('HELLLOG Data Export', 'HELLLOG 数据导出', 'HELLLOG 資料匯出'), description = tr('Export real-time mission telemetry (JSONL/JSON) to Documents\\HELLLOG.', '将实时战绩数据（JSONL/JSON）导出到 文档\\HELLLOG。', '將即時戰績資料（JSONL/JSON）匯出至 文件\\HELLLOG。'), default = true } },
        { id = 'bf3_kf_test_preview', spec = { mod = mod_title, mod_id = mod_id, type = 'toggle', label = tr('Test Preview (Works on Ship)', '测试预览（船上可用）', '測試預覽（船上可用）'), description = tr('Loop a sample kill sequence to preview layout and animations.', '循环播放示例击杀序列，便于在船上预览布局与动画。', '循環播放範例擊殺序列，便於在船上預覽佈局與動畫。'), default = false } },
    }

    local function build_spec(raw_spec, use_fn, keep_val)
        local sp = {}
        for k, v in pairs(raw_spec) do
            if k == 'mod' or k == 'label' or k == 'description' then
                sp[k] = use_fn and fn_tr(v) or eval_tr(v)
            elseif k == 'choices' and type(v) == 'table' then
                local ch = {}
                for i = 1, #v do
                    ch[i] = use_fn and fn_tr(v[i]) or eval_tr(v[i])
                end
                sp[k] = ch
            else
                sp[k] = v
            end
        end
        if keep_val ~= nil then
            sp.default = keep_val
        end
        return sp
    end

    for _, d in ipairs(defs) do
        local keep_val = nil
        if force_refresh and type(cand.get) == 'function' then
            local ok_g, gv = pcall(cand.get, d.id)
            if ok_g and gv ~= nil then
                keep_val = gv
            end
        end
        local ok, accepted = false, false
        if not force_refresh and not ST.menu_uses_strings then
            ok, accepted = pcall(cand.register_option, d.id, build_spec(d.spec, true, nil))
            if not ok or accepted == false then
                ST.menu_uses_strings = true
            end
        end
        if ST.menu_uses_strings or force_refresh then
            ok, accepted = pcall(cand.register_option, d.id, build_spec(d.spec, false, keep_val))
        end
        if not force_refresh and ok and accepted ~= false then
            ST.opt_ids[#ST.opt_ids + 1] = d.id
            if type(cand.on_change) == 'function' then
                local oid = d.id
                pcall(cand.on_change, oid, function(v)
                    UTIL.apply_option(oid, v)
                end)
            end
        end
    end

    ST.menu_last_lang = get_lang()
    if not force_refresh then
        UTIL.sync_options(context)
    end
end

return true
