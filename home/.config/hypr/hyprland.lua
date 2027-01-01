------------------
---- MONITORS ----
------------------

hl.monitor({
	output = "",
	mode = "preferred",
	position = "auto",
	scale = "auto",
})
hl.monitor({ output = "eDP-1", mode = "preferred", position = "0x0", scale = "auto" })

----------------------
---- DEFAULT APPS ----
----------------------

local terminal = "kitty --single-instance"
local fileManager = "kitty -e yazi"
local browser = "librewolf"

-------------------
---- AUTOSTART ----
-------------------

hl.on("hyprland.start", function()
	hl.exec_cmd("systemctl --user start hyprpolkitagent")
	hl.exec_cmd("qs")
	hl.exec_cmd("hypridle")
	hl.exec_cmd("udiskie")
	hl.exec_cmd("awww-daemon")
	hl.exec_cmd("sleep 1 && " .. os.getenv("HOME") .. "/.local/bin/theme-apply")
end)

if not os.getenv("EDITOR") then hl.env("EDITOR", "nvim") end

-------------------------------
---- ENVIRONMENT VARIABLES ----
-------------------------------

hl.env("XCURSOR_SIZE", "24")
hl.env("HYPRCURSOR_SIZE", "24")
hl.env("XCURSOR_THEME", "Frame")
hl.env("HYPRCURSOR_THEME", "Frame")
hl.env("SUDO_ASKPASS", os.getenv("HOME") .. "/.local/bin/qs-askpass")

-----------------------
---- YOUR SETTINGS ----
-----------------------

RICE = {
	lateResize = { "zen", "firefox", "librewolf", "chrom", "brave", "vivaldi", "spotify", "vesktop", "discord", "obsidian", "electron", "code" },
	gapsIn = 4,
	gapsOut = 14,
	frameLone = true,
	dim = 0.35,
	rounding = 0,
	animations = true,
	dodgePopout = true,
	zoomStep = 0.5,
	reelMain = 0.6,
	reelSide = 0.85,
	trackpoint = 0.3,
	pointer = 0,
	naturalScroll = true,
	repeatRate = 25,
	repeatDelay = 600,
	back = "121212",
	light = false,
	hideCursor = true,
	ring = true,
}
do
	local ok, saved = pcall(dofile, os.getenv("HOME") .. "/.config/hypr/settings.lua")
	if ok and type(saved) == "table" then
		for k, v in pairs(saved) do
			if RICE[k] ~= nil and type(v) == type(RICE[k]) then
				RICE[k] = v
			end
		end
	end
end

--------------------------
---- GAPS AND BORDERS ----
--------------------------

hl.config({
	general = {
		gaps_in = RICE.gapsIn,
		gaps_out = RICE.gapsOut,

		border_size = 0,

		col = {
			active_border = { colors = { "rgba(33ccffee)", "rgba(00ff99ee)" }, angle = 45 },
			inactive_border = "rgba(595959aa)",
		},

		resize_on_border = false,
		allow_tearing = true,
		layout = "dwindle",
	},
})

-----------------------------------
---- BLUR, DIMMING AND OPACITY ----
-----------------------------------

local gamingOn = io.open((os.getenv("XDG_RUNTIME_DIR") or "/tmp") .. "/gaming-mode", "r")
if gamingOn then gamingOn:close() end

hl.config({
	decoration = {
		rounding = math.max(1, RICE.rounding),
		rounding_power = 2,

		active_opacity = 1.0,
		inactive_opacity = 1.0,

		dim_special = 0,

		dim_inactive = true,
		dim_strength = RICE.light and 0.2 or RICE.dim,

		shadow = {
			enabled = false,
			range = 4,
			render_power = 3,
			color = 0xee1a1a1a,
		},

		blur = {
			enabled = not gamingOn,
			special = false,
			size = 3,
			passes = 2,
		},
	},
})

--------------------
---- ANIMATIONS ----
--------------------

hl.config({
	animations = {
		enabled = RICE.animations,
	},
})

hl.curve("smooth", { type = "bezier", points = { { 0.25, 0.9 }, { 0.1, 1.0 } } })
hl.curve("quick", { type = "bezier", points = { { 0.15, 0 }, { 0.1, 1 } } })
hl.curve("linear", { type = "bezier", points = { { 0, 0 }, { 1, 1 } } })
hl.curve("snap", { type = "bezier", points = { { 0.2, 1 }, { 0.2, 1 } } })

hl.curve("soft", { type = "spring", mass = 1, stiffness = 300, damping = 28 })

hl.animation({ leaf = "global", enabled = true, speed = 10, bezier = "default" })
hl.animation({ leaf = "border", enabled = true, speed = 2.5, bezier = "snap" })
hl.animation({ leaf = "windows", enabled = true, speed = 2.5, spring = "soft" })
hl.animation({ leaf = "windowsIn", enabled = true, speed = 2.5, spring = "soft", style = "popin 90%" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 2, bezier = "snap", style = "popin 90%" })
hl.animation({ leaf = "fade", enabled = true, speed = 2, bezier = "quick" })
hl.animation({ leaf = "fadeIn", enabled = true, speed = 1.5, bezier = "quick" })
hl.animation({ leaf = "fadeOut", enabled = true, speed = 1.5, bezier = "quick" })
local layerSpeed, layerCurve = 2.5, "snap"
hl.animation({ leaf = "layers", enabled = true, speed = layerSpeed, bezier = layerCurve })
hl.curve("leave", { type = "bezier", points = { { 0.45, 0 }, { 0.75, 0.6 } } })
function sideTerminalLeaving(speed)
	hl.animation({ leaf = "layersIn", enabled = true, speed = speed or layerSpeed, bezier = speed and "leave" or layerCurve, style = "fade" })
end
sideTerminalLeaving(nil)
hl.animation({ leaf = "layersOut", enabled = true, speed = 1.5, bezier = "linear", style = "fade" })
hl.animation({ leaf = "fadeLayersIn", enabled = true, speed = 1.5, bezier = "quick" })
hl.animation({ leaf = "fadeLayersOut", enabled = true, speed = 1.5, bezier = "quick" })
hl.animation({ leaf = "workspaces", enabled = true, speed = 5, spring = "soft", style = "slidefade 20%" })
hl.animation({ leaf = "specialWorkspace", enabled = true, speed = 5, spring = "soft", style = "slidefadevert 20%" })
hl.animation({ leaf = "zoomFactor", enabled = true, speed = 4, bezier = "quick" })

------------------------
---- TILING LAYOUTS ----
------------------------

hl.config({
	dwindle = {
		preserve_split = true,
	},
})

hl.config({
	master = {
		new_status = "master",
	},
})

hl.config({
	scrolling = {
		fullscreen_on_one_column = true,
	},
})

----------------
---- CURSOR ----
----------------

hl.config({
	cursor = {
		no_warps = false,
		warp_on_change_workspace = 1,
		warp_on_toggle_special = 1,
	},
})

--------------------
---- BACKGROUND ----
--------------------

hl.config({
	misc = {
		force_default_wallpaper = -1,
		disable_hyprland_logo = false,
		background_color = tonumber("0xff" .. RICE.back),
	},
})

-----------------------------
---- FULLSCREEN OVERLAYS ----
-----------------------------

hl.config({
	layers = {
		allow_new_top_layers_over_existing_fullscreen = true,
	},
})

--------------------------------------
---- KEYBOARD, MOUSE AND TOUCHPAD ----
--------------------------------------

hl.config({
	input = {
		kb_layout = "us",
		kb_variant = "",
		kb_model = "",
		kb_options = "",
		kb_rules = "",

		follow_mouse = 1,
		sensitivity = RICE.pointer,
		repeat_rate = RICE.repeatRate,
		repeat_delay = RICE.repeatDelay,

		touchpad = {
			natural_scroll = RICE.naturalScroll,
		},
	},
})

---------------------------
---- TOUCHPAD GESTURES ----
---------------------------

hl.gesture({
	fingers = 3,
	direction = "horizontal",
	action = "workspace",
})

for what, g in pairs({ volume = { fingers = 3 }, winvol = { fingers = 3, mods = "SUPER" }, overview = { fingers = 4 } }) do
	local function send(step, v)
		hl.dispatch(hl.dsp.event("rice-swipe " .. what .. " " .. step .. " " .. v))
	end
	hl.gesture({
		fingers = g.fingers,
		mods = g.mods,
		direction = "vertical",
		action = {
			start = function(e) send("start", string.format("%.2f", e.delta.y)) end,
			update = function(e) send("move", string.format("%.2f", e.delta.y)) end,
			finish = function(e) send("end", e.cancelled and "1" or "0") end,
		},
	})
end

-----------------------------------
---- SUPER KEY AND CURSOR RING ----
-----------------------------------

local mainMod = "SUPER"

local superKeys = { [133] = true, [134] = true, [125] = true, [126] = true }
local superDown = {}
local shiftKeys = { [50] = true, [62] = true }
local shiftDown = {}
local altDown = {}

local function anySuperDown()
	for _ in pairs(superDown) do
		return true
	end
	return false
end

local DEBUG_RING = false

local function superlog(msg)
	if not DEBUG_RING then
		return
	end
	local f = io.open("/tmp/hl-super.log", "a")
	if f then
		f:write(os.date("%H:%M:%S ") .. msg .. "\n")
		f:close()
	end
end

local function ringCall(what)
	if DEBUG_RING then
		hl.exec_cmd(
			"qs ipc call cursor " .. what .. ' $(date +%s%3N) >> /tmp/hl-qs.log 2>&1; echo "' .. what .. ' exit=$? $(date +%T)" >> /tmp/hl-qs.log'
		)
	else
		hl.exec_cmd("exec qs ipc call cursor " .. what .. " $(date +%s%3N)")
	end
end

local cheatOpen = false

hl.on("input.keyboard.key", function(code, _, state)
	local ok, err = pcall(function()
		if shiftKeys[code] and state ~= 2 then
			shiftDown[code] = (state == 1) or nil
			if anySuperDown() then hl.dispatch(hl.dsp.event("rice-shift " .. (next(shiftDown) and 1 or 0))) end
		end
		if riceFocus and anySuperDown() then riceFocus() end
		if not superKeys[code] or state == 2 then
			return
		end
		superlog("super code=" .. tostring(code) .. " state=" .. tostring(state))
		if state == 1 then
			superDown[code] = true
			if riceDrag then riceDrag.super(true) end
			if RICE.hideCursor then
				hl.config({ cursor = { invisible = true } })
			end
			ringCall("hold")
			if next(shiftDown) then hl.dispatch(hl.dsp.event("rice-shift 1")) end
			hl.dispatch(hl.dsp.event("rice-super 1"))
			if next(altDown) ~= nil then
				hl.exec_cmd("exec qs ipc call cursor alt 1")
			end
		else
			superDown[code] = nil
			if not anySuperDown() then
				if riceDrag then riceDrag.super(false) end
				hl.config({ cursor = { invisible = false } })
				ringCall("release")
				hl.dispatch(hl.dsp.event("rice-super 0"))
				hl.exec_cmd("pgrep -x qs >/dev/null || hyprctl eval 'hl.config({ cursor = { invisible = false } })'")
				if cheatOpen then
					cheatOpen = false
					hl.exec_cmd("qs ipc call keys close")
				end
			end
		end
	end)
	if not ok then
		superlog("ERROR " .. tostring(err))
	end
end)

-------------------------------------
---- SHORTCUTS: APPS AND WINDOWS ----
-------------------------------------

local grabbing = false

hl.bind(mainMod .. " + Return", hl.dsp.exec_cmd(terminal), { description = "Apps · Terminal" })
hl.bind(mainMod .. " + B", hl.dsp.exec_cmd(browser), { description = "Apps · Browser" })
hl.bind(mainMod .. " + E", hl.dsp.exec_cmd(fileManager), { description = "Apps · Files (yazi)" })
hl.bind(mainMod .. " + X", hl.dsp.send_shortcut({ mods = "", key = "Menu" }), { description = "Apps · Right-click menu (Menu key)" })
hl.bind(mainMod .. " + R", hl.dsp.exec_cmd("qs ipc call panel launcher"), { description = "Apps · App launcher" })
hl.bind(mainMod .. " + Q", hl.dsp.window.close(), { description = "Windows · Close" })
hl.bind(mainMod .. " + G", hl.dsp.exec_cmd(os.getenv("HOME") .. "/.local/bin/gaming-mode toggle"), { description = "System · Gaming mode" })
hl.bind(mainMod .. " + F", hl.dsp.window.fullscreen(), { description = "Windows · Fullscreen" })
hl.bind(mainMod .. " + J", hl.dsp.layout("togglesplit"), { description = "Windows · Flip split" })
hl.bind(
	mainMod .. " + M",
	hl.dsp.exec_cmd("uwsm stop || hyprctl dispatch 'hl.dsp.exit()'"),
	{ description = "System · Log out" }
)

local function floatSize()
	local m = hl.get_active_monitor()
	local s = m and (m.scale or 1) or 1
	local k = m and math.min(1, m.width / s * 0.9 / 1280, m.height / s * 0.85 / 720) or 1
	return { x = math.floor(1280 * k), y = math.floor(720 * k) }
end

----------------------------------
---- SHORTCUTS: FLOAT AND PIN ----
----------------------------------

hl.bind(mainMod .. " + T", function()
	local w = hl.get_active_window()
	if w ~= nil and not w.floating then
		hl.dispatch(hl.dsp.window.float({ action = "set" }))
		hl.dispatch(hl.dsp.window.resize(floatSize()))
		hl.dispatch(hl.dsp.window.center())
	else
		hl.dispatch(hl.dsp.window.float({ action = "toggle" }))
	end
end, { description = "Windows · Float 1280×720" })
local pinFloated = {}
hl.bind(mainMod .. " + SHIFT + P", function()
	local w = hl.get_active_window()
	if w == nil then
		return
	end
	if w.pinned then
		hl.dispatch(hl.dsp.window.pin({ action = "unset" }))
		if pinFloated[w.address] then
			pinFloated[w.address] = nil
			hl.dispatch(hl.dsp.window.float({ action = "unset" }))
		end
		return
	end
	if w.workspace ~= nil and w.workspace.special then
		return
	end
	if not w.floating then
		pinFloated[w.address] = true
		hl.dispatch(hl.dsp.window.float({ action = "set" }))
		hl.dispatch(hl.dsp.window.resize(floatSize()))
		hl.dispatch(hl.dsp.window.center())
	end
	hl.dispatch(hl.dsp.window.pin({ action = "set" }))
	if tostring(w.class):lower():find("vesktop") then
		for _, p in ipairs({ "opacity_override", "opacity_inactive_override" }) do
			hl.dispatch(hl.dsp.window.set_prop({ window = "address:" .. w.address, prop = p, value = "1" }))
		end
		hl.dispatch(hl.dsp.window.set_prop({ window = "address:" .. w.address, prop = "no_dim", value = "1" }))
	end
end, { description = "Windows · Pin on every workspace" })

---------------------
---- SCREEN ZOOM ----
---------------------

local function zoomBy(step)
	local z = tonumber(hl.get_config("cursor.zoom_factor")) or 1
	z = math.max(1, math.min(5, z + step))
	hl.config({ cursor = { zoom_factor = z } })
end
hl.bind(mainMod .. " + ALT + mouse_up", function() zoomBy(RICE.zoomStep) end, { description = "System · Zoom in" })
hl.bind(mainMod .. " + ALT + mouse_down", function() zoomBy(-RICE.zoomStep) end, { description = "System · Zoom out" })

--------------------
---- TRACKPOINT ----
--------------------

hl.device({ name = "tpps/2-alps-trackpoint", accel_profile = "flat", sensitivity = RICE.trackpoint })

--------------------
---- MOUSE MODE ----
--------------------

local function nudge(dx, dy)
	return function()
		local p = hl.get_cursor_pos()
		hl.dispatch(hl.dsp.cursor.move({ x = math.floor(p.x + dx), y = math.floor(p.y + dy) }))
	end
end
hl.define_submap("mouse", function()
	local dirs = { { "h", "left", -1, 0 }, { "j", "down", 0, 1 }, { "k", "up", 0, -1 }, { "l", "right", 1, 0 } }
	for _, d in ipairs(dirs) do
		for _, key in ipairs({ d[1], d[2] }) do
			hl.bind(key, nudge(d[3] * 30, d[4] * 30), { repeating = true })
			hl.bind("SHIFT + " .. key, nudge(d[3] * 120, d[4] * 120), { repeating = true })
			hl.bind("CTRL + " .. key, nudge(d[3] * 6, d[4] * 6), { repeating = true })
		end
	end
	hl.bind("space", hl.dsp.exec_cmd("wlrctl pointer click left"))
	hl.bind("Return", hl.dsp.exec_cmd("wlrctl pointer click right"))
	hl.bind("m", hl.dsp.exec_cmd("wlrctl pointer click middle"))
	hl.bind("u", hl.dsp.exec_cmd("wlrctl pointer scroll -60 0"), { repeating = true })
	hl.bind("d", hl.dsp.exec_cmd("wlrctl pointer scroll 60 0"), { repeating = true })
	for _, key in ipairs({ "escape", "q", mainMod .. " + K" }) do
		hl.bind(key, function()
			hl.dispatch(hl.dsp.submap("reset"))
			hl.exec_cmd("notify-send -a Mouse -t 1200 'Mouse mode off'")
		end)
	end
end)
hl.bind(mainMod .. " + K", function()
	hl.dispatch(hl.dsp.submap("mouse"))
	hl.exec_cmd("notify-send -a Mouse -t 1500 'Mouse mode on' 'hjkl move · Space click · Esc to exit'")
end, { description = "Mouse · Mouse mode (Esc to exit)" })

----------------------------
---- CAPTION SCREENSHOT ----
----------------------------

local capDragging = false
hl.bind(mainMod .. " + mouse:274", function()
	local p = hl.get_cursor_pos()
	capDragging = true
	hl.config({ cursor = { invisible = false } })
	hl.exec_cmd("qs ipc call capshot start " .. math.floor(p.x) .. " " .. math.floor(p.y))
end, { description = "Screenshot · Area + caption (middle-drag)" })
hl.bind("mouse:274", function()
	if capDragging then
		capDragging = false
		local p = hl.get_cursor_pos()
		hl.exec_cmd("qs ipc call capshot end " .. math.floor(p.x) .. " " .. math.floor(p.y))
	end
end, { release = true, ignore_mods = true, non_consuming = true, transparent = true })

--------------------------
---- SHORTCUTS: TOOLS ----
--------------------------

hl.bind(mainMod .. " + I", hl.dsp.exec_cmd("qs ipc call dossier open"), { description = "Windows · Dossier (hold)" })
hl.bind(mainMod .. " + I", hl.dsp.exec_cmd("qs ipc call dossier close"), { release = true })
hl.bind(mainMod .. " + Y", hl.dsp.exec_cmd("qs ipc call keyviz lyrics"), { description = "Media · Lyrics in the key strip" })
hl.bind(mainMod .. " + comma", hl.dsp.exec_cmd("qs ipc call settings toggle"), { description = "System · Settings" })

hl.bind(mainMod .. " + grave", hl.dsp.exec_cmd(os.getenv("HOME") .. "/.local/bin/side-terminal"), { description = "Apps · Side terminal" })
hl.bind(mainMod .. " + N", hl.dsp.exec_cmd("qs ipc call panel notes"), { description = "Panel · Quick note" })
hl.bind(mainMod .. " + SHIFT + T", hl.dsp.exec_cmd("qs ipc call theme toggle"), { description = "System · White / dark mode" })
hl.bind(mainMod .. " + H", hl.dsp.exec_cmd("qs ipc call hole toggle"), { description = "Panel · Black hole" })

hl.bind(mainMod .. " + SHIFT + N", hl.dsp.exec_cmd("qs ipc call timer toggle"), { description = "System · Countdown timer" })

---------------------------------------------
---- PINNED CALL WINDOW AVOIDS THE MOUSE ----
---------------------------------------------

local altKeys = { [56] = true, [100] = true, [64] = true, [108] = true }
hl.on("input.keyboard.key", function(code, _, state)
	if altKeys[code] and state ~= 2 then
		local was = next(altDown) ~= nil
		altDown[code] = (state == 1) or nil
		local now = next(altDown) ~= nil
		if was ~= now and anySuperDown() then
			hl.exec_cmd("exec qs ipc call cursor alt " .. (now and "1" or "0"))
		end
	end
end)
hl.on("window.active", function()
	pcall(function()
		if next(altDown) ~= nil or not RICE.dodgePopout then
			return
		end
		local w = hl.get_active_window()
		if w == nil or not w.pinned or not w.floating or not tostring(w.class):lower():find("vesktop") then
			return
		end
		local c, m = hl.get_cursor_pos(), hl.get_active_monitor()
		local wx, wy, ww, wh = w.at.x, w.at.y, w.size.x, w.size.y
		if c.x < wx or c.x > wx + ww or c.y < wy or c.y > wy + wh then
			return
		end
		local left, right = m.x + 24, m.x + m.width - ww - 24
		local top, bottom = m.y + 44, m.y + m.height - wh - 24
		local best, bx, by = -1, wx, wy
		for _, x in ipairs({ left, right }) do
			for _, y in ipairs({ top, bottom }) do
				local d = (x + ww / 2 - c.x) ^ 2 + (y + wh / 2 - c.y) ^ 2
				if d > best then
					best, bx, by = d, x, y
				end
			end
		end
		hl.dispatch(hl.dsp.window.move({ x = math.floor(bx), y = math.floor(by) }))
	end)
end)

------------------------------------------
---- SHORTCUTS: PANEL AND LOCK SCREEN ----
------------------------------------------

hl.bind(mainMod .. " + slash", function()
	cheatOpen = true
	hl.exec_cmd("qs ipc call keys open")
end, { description = "Panel · Shortcut sheet (hold)" })

hl.bind(mainMod .. " + space", hl.dsp.exec_cmd("qs ipc call panel toggle"), { description = "Panel · Open panel" })

hl.bind(mainMod .. " + L", hl.dsp.exec_cmd("qs ipc call lock lock"), { description = "System · Lock" })

hl.bind(mainMod .. " + period", hl.dsp.exec_cmd("qs ipc call emoji toggle"), { description = "Panel · Emoji and stickers" })

hl.bind(mainMod .. " + Tab", hl.dsp.exec_cmd("qs ipc call overview toggle"), { description = "Panel · Window switcher" })

hl.bind(mainMod .. " + V", hl.dsp.exec_cmd("qs ipc call panel clipboard"), { description = "Panel · Clipboard" })

--------------------------
---- SHORTCUTS: FOCUS ----
--------------------------

local function reelOr(what, dispatcher)
	return function()
		if not riceReel(what) then hl.dispatch(dispatcher) end
	end
end
for d, what in pairs({ left = "main", right = "side", up = "prev", down = "next" }) do
	hl.bind(mainMod .. " + " .. d, reelOr(what, hl.dsp.focus({ direction = d })), { description = "Windows · Move focus" })
end
hl.bind(mainMod .. " + P", function() riceReel("toggle") end, { description = "Windows · Main + scrolling column" })

-------------------------------
---- SHORTCUTS: WORKSPACES ----
-------------------------------

hl.config({ binds = { hide_special_on_workspace_change = true } })

for i = 1, 10 do
	local key = i % 10
	hl.bind(mainMod .. " + " .. key, hl.dsp.focus({ workspace = i }), { description = "Workspaces · Go to workspace" })
	hl.bind(mainMod .. " + SHIFT + " .. key, hl.dsp.window.move({ workspace = i }), { description = "Workspaces · Send window to workspace" })
end

------------------------------------
---- SHORTCUTS: MOVE AND RESIZE ----
------------------------------------

local function nudge(dx, dy)
	local w = hl.get_active_window()
	if not w or not w.floating or not w.monitor then return end
	local m = w.monitor
	local scale = m.scale or 1
	local function stop(pos, size, from, len, dir)
		if dir == 0 then return pos end
		local gap = math.min(RICE.gapsOut, (len - size) / 2)
		local low, free = from + gap, len - size - 2 * gap
		local n = 2 * math.max(1, math.floor(free / 2 / (len / 12) + 0.5))
		local to = dir > 0 and low + free or low
		for i = 0, n do
			local s = math.floor(low + free * (dir > 0 and i or n - i) / n + 0.5)
			if (s - pos) * dir > 2 then return s end
		end
		return math.floor(to + 0.5)
	end
	local x = stop(w.at.x, w.size.x, m.x, m.width / scale, dx)
	local y = stop(w.at.y, w.size.y, m.y, m.height / scale, dy)
	hl.dispatch(hl.dsp.window.move({ x = x, y = y }))
end
for d, v in pairs({ left = { -1, 0 }, right = { 1, 0 }, up = { 0, -1 }, down = { 0, 1 } }) do
	hl.bind(mainMod .. " + CTRL + " .. d, function() nudge(v[1], v[2]) end, { description = "Windows · Nudge floating window", repeating = true })
end

for d, what in pairs({ left = "swapin", right = "swapout", up = "sooner", down = "later" }) do
	hl.bind(mainMod .. " + ALT + " .. d, reelOr(what, hl.dsp.window.move({ direction = d })), { description = "Windows · Move in layout" })
end

local resizeStep = { left = { -40, 0 }, right = { 40, 0 }, up = { 0, -40 }, down = { 0, 40 } }
for d, v in pairs(resizeStep) do
	local resize = hl.dsp.window.resize({ x = v[1], y = v[2], relative = true })
	hl.bind(mainMod .. " + SHIFT + " .. d, reelOr(({ left = "narrower", right = "wider" })[d] or "ignore", resize),
		{ repeating = true, description = "Windows · Resize" })
end

-------------------------------------
---- DRAG WINDOWS WITH THE MOUSE ----
-------------------------------------

riceDrag = dofile(os.getenv("HOME") .. "/.config/hypr/drag.lua")(RICE)
hl.bind(mainMod .. " + mouse:273", function() riceDrag.press("resize") end, { transparent = true })
local holeBinds = { hl.bind(mainMod .. " + mouse:272", hl.dsp.window.drag(), { description = "Windows · Drag to move", mouse = true }) }
hl.bind(mainMod .. " + mouse:273", riceDrag.resize, { description = "Windows · Drag to resize", mouse = true })

for _, b in ipairs({ { "mouse:272", "move" }, { "mouse:273", "resize" } }) do
	local grab = hl.bind(mainMod .. " + " .. b[1], function()
		grabbing = true
		if b[2] == "move" then riceDrag.press("move") riceDrag.run() end
		hl.exec_cmd("qs ipc call cursor grab " .. b[2])
		riceFocus("hide")
	end, { transparent = true })
	if b[2] == "move" then holeBinds[2] = grab end

	hl.bind(b[1], function()
		if grabbing then
			grabbing = false
			riceDrag.release()
			hl.exec_cmd("qs ipc call cursor grabend")
			riceFocus("show")
		end
	end, { release = true, ignore_mods = true, non_consuming = true, transparent = true })
end

function riceHole(on)
	for _, b in ipairs(holeBinds) do b:set_enabled(not on) end
end

------------------------
---- SUPER + SCROLL ----
------------------------

hl.bind(mainMod .. " + mouse_up", function()
	if next(altDown) ~= nil then zoomBy(RICE.zoomStep) else riceReel("prev") end
end, { description = "Windows · Scroll the side column" })
hl.bind(mainMod .. " + mouse_down", function()
	if next(altDown) ~= nil then zoomBy(-RICE.zoomStep) else riceReel("next") end
end, { description = "Windows · Scroll the side column" })

for key, n in pairs({ mouse_up = 1, mouse_down = -1 }) do
	hl.bind(mainMod .. " + SHIFT + " .. key, hl.dsp.event("rice-winvol " .. n), { description = "Media · Volume of this window" })
end

---------------------
---- SCRATCHPADS ----
---------------------

local specials = {
	{ key = "A", name = "a" },
	{ key = "S", name = "s" },
	{ key = "D", name = "d" },
}

for _, sp in ipairs(specials) do
	hl.bind(mainMod .. " + " .. sp.key, hl.dsp.workspace.toggle_special(sp.name), { description = "Workspaces · Toggle scratchpad" })
	hl.bind(mainMod .. " + SHIFT + " .. sp.key, hl.dsp.window.move({ workspace = "special:" .. sp.name }), { description = "Workspaces · Send window to scratchpad" })
end

---------------------
---- SCREENSHOTS ----
---------------------

hl.bind("Print", hl.dsp.exec_cmd("qs ipc call shot full copy"), { description = "Capture · Screenshot → clipboard" })

hl.bind(mainMod .. " + Print", hl.dsp.exec_cmd("qs ipc call shot full save"), { description = "Capture · Screenshot → file" })

hl.bind("ALT + Print", hl.dsp.exec_cmd("qs ipc call shot area copy"), { description = "Capture · Screenshot area" })

hl.bind("CTRL + Print", hl.dsp.exec_cmd("qs ipc call shot active copy"), { description = "Capture · Screenshot window" })

hl.bind(mainMod .. " + ALT + Print", hl.dsp.exec_cmd("qs ipc call ocr area"), { description = "Capture · Copy text (OCR)" })

--------------------------
---- SCREEN RECORDING ----
--------------------------

hl.bind(mainMod .. " + O", hl.dsp.exec_cmd("qs ipc call rec instant internal"), { description = "Capture · Record screen / stop" })
hl.bind(mainMod .. " + SHIFT + O", hl.dsp.exec_cmd("qs ipc call rec instant mic"), { description = "Capture · Record with mic" })

hl.bind(mainMod .. " + ALT + O", hl.dsp.exec_cmd("qs ipc call rec window"), { description = "Capture · Record window" })

------------------------------------
---- VOLUME AND BRIGHTNESS KEYS ----
------------------------------------

hl.bind(
	"XF86AudioRaiseVolume",
	hl.dsp.exec_cmd("qs ipc call audio up || wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+"),
	{ locked = true, repeating = true }
)
hl.bind(
	"XF86AudioLowerVolume",
	hl.dsp.exec_cmd("qs ipc call audio down || wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"),
	{ locked = true, repeating = true }
)
hl.bind(
	"XF86AudioMute",
	hl.dsp.exec_cmd("qs ipc call audio mute || wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"),
	{ locked = true }
)
hl.bind(
	"XF86AudioMicMute",
	hl.dsp.exec_cmd("qs ipc call audio micmute || wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"),
	{ locked = true }
)
hl.bind("XF86MonBrightnessUp", hl.dsp.exec_cmd("brightnessctl -e4 -n2 set 5%+ && qs ipc call side bright $(brightnessctl -m | cut -d, -f3,5 | tr , ' ')"), { locked = true, repeating = true })
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("brightnessctl -e4 -n2 set 5%- && qs ipc call side bright $(brightnessctl -m | cut -d, -f3,5 | tr , ' ')"), { locked = true, repeating = true })

--------------------
---- MEDIA KEYS ----
--------------------

hl.bind("XF86AudioNext", hl.dsp.exec_cmd("playerctl next"), { locked = true })
hl.bind("XF86AudioPause", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPlay", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPrev", hl.dsp.exec_cmd("playerctl previous"), { locked = true })
hl.bind(mainMod .. " + SHIFT + Next", hl.dsp.exec_cmd("playerctl next"), { locked = true, description = "Media · Next song" })
hl.bind(mainMod .. " + SHIFT + Prior", hl.dsp.exec_cmd("playerctl previous"), { locked = true, description = "Media · Previous song" })

------------------------
---- WORKSPACE GAPS ----
------------------------

local frame = { top = 44, right = 80, bottom = 44, left = 80 }
for _, sp in ipairs(specials) do
	hl.workspace_rule({
		workspace = "special:" .. sp.name,
		gaps_in = 4,
		gaps_out = frame,
	})
end

function riceFrame()
	local g = RICE.gapsOut
	hl.workspace_rule({
		workspace = "w[tv1]s[false]",
		gaps_out = RICE.frameLone and frame or { top = g, right = g, bottom = g, left = g },
	})
end
riceFrame()

-----------------------
---- EXTRA SCRIPTS ----
-----------------------

riceReel = dofile(os.getenv("HOME") .. "/.config/hypr/reel.lua")(RICE)

riceFocus = dofile(os.getenv("HOME") .. "/.config/hypr/focus.lua")

----------------------
---- WINDOW RULES ----
----------------------

hl.window_rule({
	name = "suppress-maximize-events",
	match = { class = ".*" },

	suppress_event = "maximize",
})

hl.window_rule({
	name = "fix-xwayland-drags",
	match = {
		class = "^$",
		title = "^$",
		xwayland = true,
		float = true,
		fullscreen = false,
		pin = false,
	},

	no_focus = true,
})

hl.window_rule({
	name = "no-window-blur",
	match = { class = ".*" },

	no_blur = true,
})

hl.window_rule({
	name = "special-opaque",
	match = { workspace = "s[true]" },

	opacity = "1.0 override 1.0 override",
})

local floatBlur = hl.window_rule({
	name = "float-blur",
	match = { float = true, pin = false, class = "negative:^(spotify-story.*|steam_app_.*|gamescope|.*\\.exe)$" },

	no_blur = false,
	opacity = "0.7 override 0.7 override 1.0 override",
})
function riceFloatBlur(on)
	floatBlur:set_enabled(on)
end
riceFloatBlur(not gamingOn)

hl.window_rule({
	name = "special-white-border",
	match = { workspace = "s[true]" },

	border_color = "rgba(ffffff80)",
})

hl.window_rule({
	name = "move-hyprland-run",
	match = { class = "hyprland-run" },

	move = "20 monitor_h-120",
	float = true,
})

hl.window_rule({
	name = "float-rice-settings",
	match = { title = "^Rice Settings$" },

	float = true,
	size = "980 680",
	center = true,
})

-------------------------------
---- SPOTIFY STORY WINDOWS ----
-------------------------------

hl.window_rule({
	name = "float-spotify-story",
	match = { class = "^spotify-story$" },

	float = true,
	size = "576 1024",
	center = true,
})
hl.monitor({ output = "story", mode = "1080x1920@60", position = "20000x0", scale = "1" })
hl.workspace_rule({ workspace = "name:story", monitor = "story", default = true })
hl.window_rule({
	name = "spotify-story-hd",
	match = { class = "^spotify-story-hd$" },

	workspace = "name:story silent",
	float = true,
	size = "1080 1920",
	move = "0 0",
	border_size = 0,
	rounding = 0,
	no_shadow = true,
	no_blur = true,
	no_initial_focus = true,
	no_focus = true,
	no_dim = true,
	no_anim = true,
})

-----------------------------
---- VOLUME MIXER WINDOW ----
-----------------------------

hl.window_rule({
	name = "float-pavucontrol",
	match = { class = "^(org\\.pulseaudio\\.)?pavucontrol$" },

	float = true,
})

----------------------------
---- BLUR BEHIND PANELS ----
----------------------------

hl.layer_rule({
	name = "panel-blur",
	match = { namespace = "^panel$" },

	blur = true,
	ignore_alpha = 0.01,
})

hl.layer_rule({
	name = "side-terminal-slide",
	match = { namespace = "^kitty-quick-access(-.*)?$" },

	animation = "slide right",
	blur = true,
	ignore_alpha = 0.01,
})

hl.layer_rule({
	name = "overview-blur",
	match = { namespace = "^overview$" },

	blur = true,
	ignore_alpha = 0.01,
})
