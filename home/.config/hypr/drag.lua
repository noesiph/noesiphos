-- Moving and resizing windows with the mouse
return function(RICE)
	local MINW, MINH, PROBE = 160, 120, 12
	local super, mode = false, nil
	local fresh = false
	local late = nil
	local last, quietTicks = "", 0

	-- Helpers
	local function int(n) return math.floor(n + 0.5) end
	local function mouse()
		local p = hl.get_cursor_pos()
		return p and { x = math.floor(p.x), y = math.floor(p.y) }
	end
	local function rect(w)
		local a, s = w.at, w.size
		return { x = int(a.x or a[1]), y = int(a.y or a[2]), w = int(s.x or s[1]), h = int(s.y or s[2]) }
	end
	local function byId(id)
		for _, w in ipairs(hl.get_windows()) do
			if w.address == id then return w end
		end
	end
	local function heavy(w)
		local c = tostring(w.class):lower()
		for _, p in ipairs(RICE.lateResize or {}) do
			if c:find(p, 1, true) then return true end
		end
		return false
	end

	-- Frame while dragging
	local function target(l, p)
		local dx, dy = p.x - l.p.x, p.y - l.p.y
		if l.tiled then
			for k, n in pairs(l.across) do
				local d = k == "x" and dx or dy
				if #n == 0 then d = 0 end
				for _, o in ipairs(n) do
					if k == "x" then
						d = l.left and math.max(d, MINW - o.w) or not l.left and math.min(d, o.w - MINW) or d
					else
						d = l.top and math.max(d, MINH - o.h) or not l.top and math.min(d, o.h - MINH) or d
					end
				end
				if k == "x" then dx = d else dy = d end
			end
		end
		dx = l.left and math.min(dx, l.w - MINW) or not l.left and math.max(dx, MINW - l.w) or dx
		dy = l.top and math.min(dy, l.h - MINH) or not l.top and math.max(dy, MINH - l.h) or dy
		dx, dy = math.floor(dx + 0.5), math.floor(dy + 0.5)
		return { x = l.x + (l.left and dx or 0), y = l.y + (l.top and dy or 0), w = l.w + (l.left and -dx or dx), h = l.h + (l.top and -dy or dy) }, dx, dy
	end

	-- Send the position to the shell
	local function tick()
		local p = mouse()
		if not p then return end
		local msg = string.format("rice-ring %d %d", p.x, p.y)
		if mode then
			local r
			if late then
				r = target(late, p)
			else
				local w = hl.get_active_window()
				r = w and rect(w)
			end
			if r then msg = msg .. string.format(" %d %d %d %d", r.x, r.y, r.w, r.h) end
		end
		quietTicks = quietTicks + 1
		if msg == last and quietTicks < 15 then return end
		last, quietTicks = msg, 0
		hl.dispatch(hl.dsp.event(msg))
	end
	local timer = hl.timer(function() pcall(tick) end, { timeout = 16, type = "repeat" })
	timer:set_enabled(false)
	local function run()
		timer:set_enabled(super and RICE.ring ~= false or mode ~= nil)
		if super or mode then last = "" pcall(tick) end
	end

	-- Neighbouring windows
	local function behind(w, l, axis)
		local out, reach = {}, 4 * (RICE.gapsIn or 4) + 8
		for _, o in ipairs(hl.get_workspace_windows(w.workspace.name)) do
			if o.address ~= w.address and not o.floating and o.mapped and not o.hidden then
				local r = rect(o)
				r.id = o.address
				local gap, lap
				if axis == "x" then
					gap = l.left and l.x - (r.x + r.w) or not l.left and r.x - (l.x + l.w) or 0
					lap = math.min(l.y + l.h, r.y + r.h) - math.max(l.y, r.y)
				else
					gap = l.top and l.y - (r.y + r.h) or not l.top and r.y - (l.y + l.h) or 0
					lap = math.min(l.x + l.w, r.x + r.w) - math.max(l.x, r.x)
				end
				if gap >= -4 and gap <= reach and lap > 10 then out[#out + 1] = r end
			end
		end
		return out
	end

	-- Resize on release
	local function startLate()
		local w, p = hl.get_active_window(), mouse()
		if not w or not p or not heavy(w) or w.group or not w.workspace then return false end
		if w.fullscreen and w.fullscreen ~= 0 then return false end
		if not w.floating and w.workspace.tiled_layout ~= "dwindle" then return false end
		local l = rect(w)
		if p.x < l.x or p.x > l.x + l.w or p.y < l.y or p.y > l.y + l.h then return false end
		l.id, l.p, l.tiled = w.address, { x = p.x, y = p.y }, not w.floating
		l.left, l.top = p.x < l.x + l.w / 2, p.y < l.y + l.h / 2
		if l.tiled then l.across = { x = behind(w, l, "x"), y = behind(w, l, "y") } end
		late = l
		return true
	end

	local function resize(id, x, y, rel)
		hl.dispatch(hl.dsp.window.resize({ x = x, y = y, relative = rel, window = "address:" .. id }))
	end

	local function pull(l, axis, d)
		if d == 0 then return end
		local size, low = axis == "x" and "w" or "h", axis == "x" and l.left or axis == "y" and l.top
		local probe = d > 0 and math.min(d, PROBE) or math.max(d, -PROBE)
		local function move(id, n) resize(id, axis == "x" and n or 0, axis == "y" and n or 0, true) end
		local ids = { l.id }
		for _, o in ipairs(l.across[axis]) do ids[#ids + 1] = o.id end
		for _, id in ipairs(ids) do
			local w = byId(l.id)
			if not w then return end
			local a = rect(w)
			move(id, probe)
			local b = rect(byId(l.id))
			local near, far = b[axis] - a[axis], (b[axis] + b[size]) - (a[axis] + a[size])
			if not low then near, far = far, near end
			if math.abs(near - probe) <= 2 then
				if d ~= probe then move(id, d - probe) end
				local c = rect(byId(l.id))
				far = low and (c[axis] + c[size]) - (a[axis] + a[size]) or c[axis] - a[axis]
				if far ~= 0 then move(l.id, -far) end
				return
			end
			move(id, -probe)
		end
	end

	local function finishLate()
		local l = late
		late = nil
		local p, w = mouse(), byId(l.id)
		if not p or not w then return end
		local r, dx, dy = target(l, p)
		if dx == 0 and dy == 0 then return end
		if l.tiled then
			if w.floating then return end
			pull(l, "x", dx)
			pull(l, "y", dy)
			return
		end
		resize(l.id, r.w, r.h, false)
		local now = rect(byId(l.id))
		hl.dispatch(hl.dsp.window.move({ x = l.left and r.x + r.w - now.w or r.x, y = l.top and r.y + r.h - now.h or r.y, window = "address:" .. l.id }))
	end

	-- Functions used by hyprland.lua
	local D = {}
	function D.super(on)
		super = on
		run()
	end
	function D.press(what)
		mode, fresh, late = what, true, nil
	end
	function D.resize()
		if fresh then
			fresh = false
			local ok, yes = pcall(startLate)
			if not ok then late = nil end
			run()
			if ok and yes then return end
		elseif late then
			return
		end
		hl.dispatch(hl.dsp.window.resize())
	end
	function D.release()
		if late then pcall(finishLate) end
		mode, fresh, late = nil, false, nil
		run()
	end
	D.run = run
	return D
end
