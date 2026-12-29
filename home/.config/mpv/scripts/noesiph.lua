local mp, utils = require "mp", require "mp.utils"

local HIDE, OPEN, CLOSE = 1.4, 0.26, 0.16
local SANS, MONO = "IBM Plex Sans", "Share Tech Mono"
local SETTINGS = (os.getenv("XDG_CONFIG_HOME") or os.getenv("HOME") .. "/.config") .. "/quickshell/settings.json"

local W, H, S = 0, 0, 1
local ov = mp.create_osd_overlay("ass-events")
local sent
local probe = mp.create_osd_overlay("ass-events")
local p, from, to, began = 0, 0, 0, 0
local hide_at, pin, drag, seeking = 0, false, false, false
local vol_until, vol_seen = 0, false
local mx, my, inside = -1, -1, false
local zones, seekbar = {}, nil
local timer
local st = { pause = false, tracks = {}, chapters = {} }
local thumb = { disabled = true }
local thumb_on = false
local WHITE, BLACK, ORANGE = "FFFFFF", "000000", "1980FE"

-- Drawing
local out, fade
local function unit(v) return math.max(0, math.min(1, v)) end
local function hexa(a) return string.format("%02X", math.floor(255 - 255 * unit(a * fade) + .5)) end
local function rect(x, y, w, h, c, a)
	if w <= 0 or h <= 0 then return end
	x, y, w, h = math.floor(x + .5), math.floor(y + .5), math.max(1, math.floor(w + .5)), math.max(1, math.floor(h + .5))
	out[#out + 1] = string.format("{\\an7\\pos(0,0)\\bord0\\shad0\\3a&HFF&\\4a&HFF&\\1c&H%s&\\1a&H%s&\\p1}m %d %d l %d %d %d %d %d %d",
		c, hexa(a or 1), x, y, x + w, y, x + w, y + h, x, y + h)
end
local function frame(x, y, w, h, c, a)
	local t = math.max(1, math.floor(S + .5))
	rect(x, y, w, t, c, a) rect(x, y + h - t, w, t, c, a) rect(x, y + t, t, h - 2 * t, c, a) rect(x + w - t, y + t, t, h - 2 * t, c, a)
end
local function box(x, y, w, h, len)
	rect(x, y, w, h, BLACK) frame(x, y, w, h, WHITE, .2)
	local t = math.max(2, math.floor(2 * S + .5)); len = math.min(len, w / 2, h / 2)
	for _, r in ipairs { { x - 1, y - 1, 1, 1 }, { x + w + 1, y - 1, -1, 1 }, { x - 1, y + h + 1, 1, -1 }, { x + w + 1, y + h + 1, -1, -1 } } do
		rect(r[3] > 0 and r[1] or r[1] - len, r[4] > 0 and r[2] or r[2] - t, len, t, WHITE)
		rect(r[3] > 0 and r[1] or r[1] - t, r[4] > 0 and r[2] or r[2] - len, t, len, WHITE)
	end
end
local escaped, nesc = {}, 0
local function esc(s)
	if not escaped[s] then
		if nesc > 400 then escaped, nesc = {}, 0 end
		escaped[s] = mp.command_native({ "escape-ass", (s:gsub("[\r\n]+", " ")) }); nesc = nesc + 1
	end
	return escaped[s]
end
local function style(font, size, sp) return string.format("\\bord0\\shad0\\3a&HFF&\\4a&HFF&\\q2\\fn%s\\fs%.1f\\fsp%.1f", font, size * S, (sp or 0) * S) end
local function text(x, y, an, s, font, size, c, a, sp)
	out[#out + 1] = string.format("{\\an%d\\pos(%d,%d)%s\\1c&H%s&\\1a&H%s&}%s", an, x, y, style(font, size, sp), c, hexa(a or 1), esc(s))
end
local widths, count = {}, 0
local function width(s, font, size, sp)
	local key = font .. size .. "|" .. S .. "|" .. s
	if not widths[key] then
		if count > 400 then widths, count = {}, 0 end
		probe.res_x, probe.res_y, probe.hidden, probe.compute_bounds = 8000, 1000, true, true
		probe.data = "{\\an7\\pos(0,0)" .. style(font, size, sp) .. "}" .. esc(s)
		local r = probe:update()
		widths[key] = r and r.x1 and math.max(0, r.x1) or #s * size * S * .5
		count = count + 1
	end
	return widths[key]
end
local cut_key, cut_val
local function cut(s, max, font, size)
	local key = s .. "|" .. math.floor(max) .. "|" .. S
	if key == cut_key then return cut_val end
	local r = s
	if width(s, font, size) > max then
		local ch = {}
		for c in s:gmatch("[%z\1-\127\194-\244][\128-\191]*") do ch[#ch + 1] = c end
		local lo, hi = 0, #ch
		while lo < hi do
			local mid = math.ceil((lo + hi) / 2)
			if width(table.concat(ch, "", 1, mid) .. "…", font, size) <= max then lo = mid else hi = mid - 1 end
		end
		r = table.concat(ch, "", 1, lo) .. "…"
	end
	cut_key, cut_val = key, r
	return r
end
local function clock(t, long)
	t = math.max(0, math.floor(t or 0))
	if long or t >= 3600 then return string.format("%d:%02d:%02d", t / 3600, t / 60 % 60, t % 60) end
	return string.format("%02d:%02d", t / 60, t % 60)
end

-- What the bar shows
local function read_theme()
	local f = io.open(SETTINGS); if not f then return end
	local o = utils.parse_json(f:read("*a") or ""); f:close()
	if type(o) ~= "table" then return end
	if o.light then WHITE, BLACK, ORANGE = "000000", "E2E8EB", "033AAF" else WHITE, BLACK, ORANGE = "FFFFFF", "000000", "1980FE" end
end
local function track(kind)
	local n, on = 0, nil
	for _, t in ipairs(st.tracks) do if t.type == kind and not t.albumart then n = n + 1; if t.selected and (t["main-selection"] or 0) == 0 then on = n end end end
	if n == 0 then return end
	return on and (n > 1 and on .. "/" .. n or "ON") or "OFF"
end
local function lift_subs(on)
	if on and not st.sub_base and mp.get_property("sid") ~= "no" then
		st.sub_base = mp.get_property_number("sub-pos", 100)
		mp.set_property_number("sub-pos", math.max(0, st.sub_base - 130 * S / math.max(1, H) * 100))
	elseif not on and st.sub_base then mp.set_property_number("sub-pos", st.sub_base); st.sub_base = nil end
end
local function thumb_off() if thumb_on then mp.commandv("script-message-to", "thumbfast", "clear"); thumb_on = false end end

local function layout()
	local m = math.floor(24 * S); local w = math.min(W - 2 * m, 900 * S)
	return math.floor((W - w) / 2), math.floor(H - m - 104 * S), math.floor(w), math.floor(104 * S)
end
local function draw_bar()
	local x, y, w, h = layout(); y = y + math.floor((1 - p) * 14 * S + .5)
	local pad = 16 * S
	zones, seekbar = {}, nil
	local dur, pos = mp.get_property_number("duration"), mp.get_property_number("time-pos") or 0
	if dur and dur <= 0 then dur = nil end
	box(x, y, w, h, (inside and 18 or 12) * S)
	local time = clock(pos, dur and dur >= 3600) .. (dur and " / " .. clock(dur) or "")
	text(x + w - pad, y + 24 * S, 6, time, MONO, 17, WHITE, 1)
	local room = w - 2 * pad - width(time:gsub("%d", "0"), MONO, 17) - 20 * S
	text(x + pad, y + 24 * S, 4, cut(mp.get_property("media-title") or "", room, SANS, 17), SANS, 17, WHITE, 1)
	local lx, lw, ly = x + pad, w - 2 * pad, y + 50 * S
	if dur then
		seekbar = { x = lx, w = lw, y0 = y + 38 * S, y1 = y + 62 * S, dur = dur }
		local over = drag or (my >= seekbar.y0 and my <= seekbar.y1 and mx >= lx and mx <= lx + lw)
		local t = (over and 4 or 2) * S
		rect(lx, ly - t / 2, lw, t, WHITE, .18)
		local cache = mp.get_property_bool("demuxer-via-network") and mp.get_property_native("demuxer-cache-state")
		if cache then
			for _, r in ipairs(cache["seekable-ranges"] or {}) do rect(lx + lw * r.start / dur, ly - t / 2, lw * (r["end"] - r.start) / dur, t, WHITE, .25) end
		end
		local f = unit(pos / dur)
		rect(lx, ly - t / 2, lw * f, t, WHITE)
		for _, c in ipairs(st.chapters) do if c.time > 0 and c.time < dur then rect(lx + lw * c.time / dur - S, ly - 5 * S, 2 * S, 10 * S, WHITE, .5) end end
		rect(lx + (lw - 8 * S) * f, ly - 7 * S, 8 * S, 14 * S, drag and ORANGE or WHITE)
		if over and p >= 1 then
			local at = unit((mx - lx) / lw); local sec = at * dur
			local label, chap = clock(sec, dur >= 3600), nil
			for _, c in ipairs(st.chapters) do if c.time <= sec and c.title and c.title ~= "" then chap = c.title end end
			if chap then label = label .. "  " .. (#chap > 40 and chap:sub(1, 40):gsub("[\192-\255][\128-\191]*$", "") .. "…" or chap) end
			local tw, hasthumb = width((label:gsub("%d", "0")), SANS, 13) + 20 * S, not thumb.disabled and (thumb.width or 0) > 0
			local bw = math.max(tw, hasthumb and thumb.width + 8 or 0); local bh = 24 * S + (hasthumb and thumb.height + 4 or 0)
			local bx = math.max(4, math.min(W - bw - 4, lx + lw * at - bw / 2)); local by = y - bh - 10 * S
			if by > 0 then
				box(bx, by, bw, bh, 8 * S)
				text(bx + bw / 2, by + bh - 12 * S, 5, label, SANS, 13, WHITE)
				if hasthumb then
					mp.commandv("script-message-to", "thumbfast", "thumb", sec, math.floor(bx + (bw - thumb.width) / 2 + .5), math.floor(by + 4 + .5)); thumb_on = true
				end
			end
		else thumb_off() end
	else rect(lx, ly - S, lw, 2 * S, WHITE, .18); thumb_off() end
	local by, bh = y + 66 * S, 26 * S
	local function button(bx, label, act, on, right)
		local bw = math.floor(width(label, SANS, 12, 1) + 20 * S)
		if right then bx = bx - bw end
		local over = mx >= bx and mx < bx + bw and my >= by and my < by + bh
		if on then rect(bx, by, bw, bh, WHITE) elseif over then rect(bx, by, bw, bh, WHITE, .13) end
		frame(bx, by, bw, bh, WHITE, on and 1 or .3)
		text(bx + bw / 2, by + bh / 2, 5, label, SANS, 12, on and BLACK or WHITE, 1, 1)
		zones[#zones + 1] = { bx, by, bx + bw, by + bh, act }
		return bw + 6 * S
	end
	local l, r = x + pad, x + w - pad
	l = l + button(l, st.pause and "PLAY" or "PAUSE", "cycle pause", st.pause)
	l = l + button(l, "-10", "no-osd seek -10")
	l = l + button(l, "+10", "no-osd seek 10")
	if (mp.get_property_number("playlist-count") or 0) > 1 and w > 520 * S then
		l = l + button(l, "PREV", "playlist-prev")
		l = l + button(l, "NEXT", "playlist-next")
	end
	local sub, aud = track("sub"), track("audio")
	r = r - button(r, "FULL", "cycle fullscreen", mp.get_property_bool("fullscreen"), true)
	local v = math.floor((mp.get_property_number("volume") or 0) + .5)
	r = r - button(r, st.mute and "MUTED" or "VOL " .. v, "no-osd cycle mute", st.mute, true)
	if aud and aud:find("/") and r - l > 90 * S then r = r - button(r, "AUDIO " .. aud, "script-binding select/select-aid", false, true) end
	if sub and r - l > 80 * S then r = r - button(r, "SUB " .. sub, "script-binding select/select-sid", false, true) end
	local speed = mp.get_property_number("speed") or 1
	if math.abs(speed - 1) > .001 and r - l > 60 * S then button(r, string.format("%.4g×", speed), "set speed 1", false, true) end
end
local function draw_volume()
	local v, h = mp.get_property_number("volume") or 0, math.min(220 * S, H * .5)
	local max = math.max(100, v); local x, y = W - 26 * S, (H - h) / 2
	rect(x - 34 * S, y - 14 * S, 50 * S, h + 46 * S, BLACK, .9)
	rect(x - 10 * S, y, 2 * S, h, WHITE, .25)
	local f = st.mute and 0 or v / max
	rect(x - 11 * S, y + h * (1 - f), 4 * S, h * f, v > 100 and ORANGE or WHITE)
	text(x - 9 * S, y + h + 16 * S, 5, st.mute and "OFF" or tostring(math.floor(v + .5)), MONO, 15, WHITE)
end
local function draw_idle()
	local w, h = math.min(320 * S, W - 20), 84 * S; local x, y = (W - w) / 2, (H - h) / 2
	box(x, y, w, h, 14 * S)
	text(W / 2, H / 2 - 10 * S, 5, "NOTHING PLAYING", SANS, 15, WHITE, 1, 2)
	text(W / 2, H / 2 + 14 * S, 5, "DROP A VIDEO HERE", SANS, 11, WHITE, .5, 1.5)
end

-- Visibility
local tick
local drawn = 0
local function wake(fast)
	if timer and timer.fast == fast then return end
	if timer then timer:kill() end
	timer = mp.add_periodic_timer(fast and 1 / 60 or .1, function() tick() end); timer.fast = fast
end
local function ease(t) t = 1 - t; return 1 - t * t * t end
local function go(target)
	if to == target then return end
	from, to, began = p, target, mp.get_time()
	if target == 1 then read_theme(); lift_subs(true); mp.enable_key_bindings("noesiph_bar") else lift_subs(false); mp.disable_key_bindings("noesiph_bar"); thumb_off() end
end
tick = function()
	W, H = mp.get_osd_size(); W, H = W or 0, H or 0
	drawn = mp.get_time()
	if W < 60 or H < 60 then sent = nil; ov:remove() return end
	S = math.max(.6, math.min(1, W / 640)) * (mp.get_property_number("display-hidpi-scale") or 1)
	if H > 1300 then S = S * H / 1080 end
	local now, idle = mp.get_time(), mp.get_property_bool("idle-active")
	local small = H < 170 * S
	go((not idle and not small and (pin or drag or now < hide_at)) and 1 or 0)
	local t = math.min(1, (now - began) / (to == 1 and OPEN or CLOSE))
	p = from + (to - from) * ease(t); if t >= 1 then p = to end
	out = {}
	if p > 0 then
		local x, y, w, h = layout(); mp.set_mouse_area(x, y, x + w, y + h, "noesiph_bar")
		inside = mx >= x and mx <= x + w and my >= y and my <= y + h
		fade = math.min(1, p * 1.6); draw_bar()
	end
	fade = 1
	if idle then draw_idle() end
	local vol = now < vol_until and not idle
	if vol then fade = math.min(1, (vol_until - now) / .2); draw_volume() end
	if st.buffer and not idle then rect(W / 2 - 80 * S, H / 2 - 16 * S, 160 * S, 32 * S, BLACK, .9); text(W / 2, H / 2, 5, "BUFFERING " .. (mp.get_property_number("cache-buffering-state") or 0) .. "%", MONO, 14, WHITE) end
	local data = #out > 0 and table.concat(out, "\n") or nil
	local key = data and W .. "x" .. H .. data
	if key ~= sent then
		sent = key
		if data then ov.res_x, ov.res_y, ov.data = W, H, data; ov:update() else ov:remove() end
	end
	if p ~= to or (vol and vol_until - now < .25) then wake(true)
	elseif p > 0 or vol or st.buffer then wake(false)
	elseif timer then timer:kill(); timer = nil end
end
local function show(sec) hide_at = math.max(hide_at, mp.get_time() + (sec or HIDE)); tick() end

-- Mouse
local function seek(exact)
	if not seekbar then return end
	mp.commandv("seek", unit((mx - seekbar.x) / seekbar.w) * 100, exact and "absolute-percent+exact" or "absolute-percent+keyframes")
end
mp.set_key_bindings({ { "mbtn_left",
	function() if drag then seek(true) end; drag = false; show() end,
	function()
		if seekbar and my >= seekbar.y0 and my <= seekbar.y1 and mx >= seekbar.x - 8 * S and mx <= seekbar.x + seekbar.w + 8 * S then drag = true; seek(false); return tick() end
		for _, z in ipairs(zones) do if mx >= z[1] and mx < z[3] and my >= z[2] and my < z[4] then mp.command(z[5]); return show() end end
	end }, { "mbtn_left_dbl", "ignore" } }, "noesiph_bar", "force")
mp.observe_property("mouse-pos", "native", function(_, m)
	if not m then return end
	local moved = m.x ~= mx or m.y ~= my
	local first = mx < 0
	mx, my = m.x, m.y
	if not m.hover then if not drag then mx, my = -1, -1; hide_at = 0; if p > 0 then tick() end end return end
	if first or not moved then return end
	if drag then seek(false) end
	hide_at = mp.get_time() + (inside and 4 or st.pause and 2.5 or HIDE)
	if mp.get_time() - drawn >= 1 / 60 then tick() else wake(true) end
end)

-- Changes
mp.observe_property("pause", "bool", function(_, v) local was = st.pause; st.pause = v; if v ~= was then show(v and 2.5 or HIDE) end end)
mp.observe_property("track-list", "native", function(_, v) st.tracks = v or {} end)
mp.observe_property("sid", "string", function() if to == 1 then lift_subs(true) end end)
mp.observe_property("chapter-list", "native", function(_, v) st.chapters = v or {} end)
local function volume() if vol_seen then vol_until = mp.get_time() + 1.1; tick() end end
mp.observe_property("volume", "number", volume)
mp.observe_property("mute", "bool", function(_, v) st.mute = v; volume() end)
mp.observe_property("paused-for-cache", "bool", function(_, v) if st.buffer ~= v and (v or st.buffer) then st.buffer = v; tick() end end)
mp.observe_property("idle-active", "bool", function(_, v) if v then read_theme() end tick() end)
mp.observe_property("osd-dimensions", "native", function() tick() end)
mp.register_event("seek", function() if vol_seen then show() end end)
mp.register_event("file-loaded", function() mp.add_timeout(.3, function() vol_seen = true end); show(2) end)
mp.register_event("end-file", function() vol_seen = false; thumb_off() end)
mp.register_event("shutdown", function() lift_subs(false) end)
mp.register_script_message("thumbfast-info", function(j) thumb = utils.parse_json(j) or thumb end)
mp.add_key_binding(nil, "pin", function() pin = not pin; hide_at = 0; tick() end)
