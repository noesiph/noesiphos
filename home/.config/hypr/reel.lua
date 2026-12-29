-- Main window with a scrolling column
return function(RICE)
	local FILE = (os.getenv("XDG_RUNTIME_DIR") or "/tmp") .. "/rice-reel"
	local reels = {}
	local closing = {}

	-- Save and report
	local function save()
		local f = io.open(FILE, "w")
		if not f then return end
		for name, r in pairs(reels) do
			if r.on then f:write(table.concat({ name, r.cur or "-", r.main or "-", table.concat(r.order, " ") }, "\t") .. "\n") end
		end
		f:close()
	end

	local function tell()
		local on = {}
		for name, r in pairs(reels) do
			if r.on then on[#on + 1] = name end
		end
		hl.dispatch(hl.dsp.event("rice-reel " .. table.concat(on, ",")))
	end

	local function count(name, r)
		hl.dispatch(hl.dsp.event("rice-side " .. name .. " " .. (r.n or 0) .. " " .. (r.i or 0)))
	end

	local function rule(name, on)
		hl.workspace_rule({ workspace = name, layout = on and "lua:reel" or hl.get_config("general.layout") })
	end

	-- Window order
	local function find(list, x)
		for i, v in ipairs(list) do
			if v == x then return i end
		end
	end

	local function drop(r, id)
		local i = find(r.order, id)
		if not i then return false end
		if i == 1 and r.cur then
			local c = find(r.order, r.cur)
			if c and c > 1 then
				r.order[1] = r.cur
				table.remove(r.order, c)
				r.cur = r.order[math.min(c, #r.order)]
				if r.cur == r.order[1] then r.cur = nil end
				return true
			end
		end
		table.remove(r.order, i)
		if r.cur == id then
			r.cur = r.order[math.min(i, #r.order)]
			if r.cur == r.order[1] then r.cur = nil end
		end
		return true
	end

	-- Placing the windows
	hl.layout.register("reel", {
		recalculate = function(ctx)
			local a, by, name = ctx.area, {}, nil
			for i, t in ipairs(ctx.targets) do
				local w = t.window
				by[w and w.address or ("?" .. i)] = t
				if w and w.workspace then name = w.workspace.name end
			end
			local r = reels[name or ""] or { order = {} }
			for i, t in ipairs(ctx.targets) do
				local id = t.window and t.window.address or ("?" .. i)
				if not closing[id] and not find(r.order, id) then
					local at = r.cur and find(r.order, r.cur) or #r.order
					table.insert(r.order, at + 1, id)
					if #r.order > 1 then r.cur = id end
				end
			end
			local side, main = {}, nil
			for _, id in ipairs(r.order) do
				if by[id] then
					if main then side[#side + 1] = id else main = id end
				end
			end
			if not main then return end
			local i = find(side, r.cur) or 1
			if name and r.on and (r.n ~= #side or r.i ~= i) then
				r.n, r.i = #side, i
				count(name, r)
			end
			if #side == 0 then return by[main]:place(a) end

			local mw = math.floor(a.w * (r.main or RICE.reelMain))
			local h = #side == 1 and a.h or math.floor(a.h * RICE.reelSide)
			local off = (i - 1) * h
			off = math.max(0, math.min(off, #side * h - a.h))
			by[main]:place({ x = a.x, y = a.y, w = mw, h = a.h })
			for i, id in ipairs(side) do
				by[id]:place({ x = a.x + mw, y = a.y + (i - 1) * h - off, w = a.w - mw, h = h })
			end
		end,
		layout_msg = function() return true end,
	})

	-- Current workspace
	local function here()
		local ws = hl.get_active_special_workspace() or hl.get_active_workspace()
		local r = ws and reels[ws.name]
		return ws, r and r.on and r or nil
	end

	local function again(r)
		local _, on = here()
		if r and r ~= on then r.stale = true return end
		if not on then return end
		on.stale = nil
		hl.dispatch(hl.dsp.layout("again"))
		if riceFocus then riceFocus() end
	end
	for _, e in ipairs({ "workspace.active", "workspace.special_active" }) do
		hl.on(e, function()
			hl.timer(function()
				local _, on = here()
				if on and on.stale then again(on) end
			end, { timeout = 10, type = "oneshot" })
		end)
	end

	local function tiled(ws, r)
		local there, out = {}, {}
		for _, w in ipairs(hl.get_workspace_windows(ws.name)) do
			if not w.floating then there[w.address] = true end
		end
		for _, id in ipairs(r.order) do
			if there[id] then out[#out + 1] = id end
		end
		return out
	end

	local function focus(id) hl.dispatch(hl.dsp.focus({ window = "address:" .. id })) end

	-- Turn on and off
	local function toggle(ws)
		local r = reels[ws.name]
		if r and r.on then
			r.on = false
		else
			local act, wins = hl.get_active_window(), {}
			for _, w in ipairs(hl.get_workspace_windows(ws.name)) do
				if not w.floating then wins[#wins + 1] = w end
			end
			local function key(w)
				if act and w.address == act.address then return -1 end
				local at = w.at
				return (at.x or at[1]) * 10000 + (at.y or at[2])
			end
			table.sort(wins, function(x, y) return key(x) < key(y) end)
			r = { on = true, order = {} }
			for i, w in ipairs(wins) do r.order[i] = w.address end
			r.cur = r.order[2]
			reels[ws.name] = r
		end
		rule(ws.name, r.on)
		save()
		tell()
		return true
	end

	-- Shortcuts
	local function act(what)
		if what == "tell" then
			tell()
			for name, r in pairs(reels) do
				if r.on then count(name, r) end
			end
			return true
		end
		local ws, r = here()
		if not ws then return false end
		if what == "toggle" then return toggle(ws) end
		if not r then return false end
		if what == "again" then again() return true end

		local ids, w = tiled(ws, r), hl.get_active_window()
		local now = w and find(ids, w.address) or nil
		local cur = find(ids, r.cur) or 2
		if w and w.floating and not ({ main = 1, side = 1, next = 1, prev = 1 })[what] then return false end
		if what == "ignore" then return true end

		if what == "wider" or what == "narrower" then
			r.main = math.max(0.3, math.min(0.8, (r.main or RICE.reelMain) + (what == "wider" and 0.03 or -0.03)))
			again()
			return true
		end
		if #ids < 2 then return true end
		if what == "main" then
			focus(ids[1])
		elseif what == "side" then
			focus(ids[cur])
		elseif what == "next" or what == "prev" then
			local to = math.max(2, math.min(#ids, cur + (what == "next" and 1 or -1)))
			if r.cur ~= ids[to] then
				r.cur = ids[to]
				again()
			end
			if now ~= to then focus(ids[to]) end
		elseif what == "swapin" or what == "swapout" then
			local s = now and now > 1 and now or cur
			if (what == "swapin") ~= (now ~= 1) then return true end
			local x, y = find(r.order, ids[1]), find(r.order, ids[s])
			r.order[x], r.order[y] = r.order[y], r.order[x]
			r.cur = ids[1]
			again()
			focus(now == 1 and ids[1] or ids[s])
		elseif what == "later" or what == "sooner" then
			local s = now and now > 1 and now or cur
			local to = s + (what == "later" and 1 or -1)
			if to >= 2 and to <= #ids then
				local x, y = find(r.order, ids[s]), find(r.order, ids[to])
				r.order[x], r.order[y] = r.order[y], r.order[x]
			end
			r.cur = ids[s]
			again()
			focus(ids[s])
		end
		return true
	end

	-- Focus changes
	hl.on("window.active", function(w)
		pcall(function()
			if not w or w.floating or not w.workspace then return end
			local r = reels[w.workspace.name]
			if not r or not r.on or w.address == r.cur or w.address == r.order[1] or not find(r.order, w.address) then return end
			local at, size, c, m = w.at, w.size, hl.get_cursor_pos(), w.monitor
			local x, y, sw, sh = at.x or at[1], at.y or at[2], size.x or size[1], size.y or size[2]
			local visible = m and y < m.y + m.height and y + sh > m.y
			if visible and c and c.x >= x and c.x <= x + sw and c.y >= y and c.y <= y + sh then return end
			r.cur = w.address
			again(r)
		end)
	end)

	-- Closed and moved windows
	local function gone(w, keep)
		pcall(function()
			for name, r in pairs(reels) do
				if name ~= keep and w and drop(r, w.address) and r.on then again(r) end
			end
		end)
	end
	hl.on("window.close", function(w)
		if w then closing[w.address] = true end
		gone(w)
	end)
	hl.on("window.destroy", function(w) if w then closing[w.address] = nil end end)
	hl.on("window.open_early", function(w) if w then closing[w.address] = nil end end)
	hl.on("window.move_to_workspace", function(w, ws) gone(w, (ws or w.workspace or {}).name) end)
	hl.on("config.unload", save)

	-- Restore after a reload
	local f = io.open(FILE, "r")
	if f then
		for line in f:lines() do
			local name, cur, main, ids = line:match("^([^\t]*)\t([^\t]*)\t([^\t]*)\t(.*)$")
			if name then
				local r = { on = true, order = {}, cur = cur ~= "-" and cur or nil, main = tonumber(main) }
				for id in ids:gmatch("%S+") do r.order[#r.order + 1] = id end
				reels[name] = r
				rule(name, true)
			end
		end
		f:close()
	end

	return act
end
