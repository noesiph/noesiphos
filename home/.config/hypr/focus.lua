-- Position of the active window, for the focus corners
local last, waiting = "", false
local held, grabs = false, 0
local settleMs = 350

-- Read the position
local function look()
	waiting = false
	if held then return end
	local ok, msg = pcall(function()
		local w = hl.get_active_window()
		if not w or not w.mapped or w.hidden then return "none" end
		local ws, on = w.workspace, hl.get_active_special_workspace() or hl.get_active_workspace()
		if not w.pinned and (not ws or not on or ws.name ~= on.name) then return "none" end
		local at, size = w.at, w.size
		return string.format("%d %d %d %d", at.x or at[1], at.y or at[2], size.x or size[1], size.y or size[2])
	end)
	msg = ok and msg or "none"
	if msg ~= last then
		last = msg
		hl.dispatch(hl.dsp.event("rice-focus " .. msg))
	end
end

-- Show, hide and refresh
local function soon(how)
	if how == "hide" then
		held, grabs = true, grabs + 1
		last = "none"
		hl.dispatch(hl.dsp.event("rice-focus none"))
		return
	end
	if how == "show" then
		local mine = grabs
		hl.timer(function()
			if mine ~= grabs then return end
			held = false
			look()
		end, { timeout = settleMs, type = "oneshot" })
		return
	end
	if how == "tell" then last = "" end
	if waiting then return end
	waiting = true
	hl.timer(look, { timeout = 20, type = "oneshot" })
end

-- Events
for _, e in ipairs({ "window.active", "window.open", "window.destroy", "window.fullscreen", "window.move_to_workspace",
	"workspace.active", "workspace.special_active", "config.reloaded" }) do
	hl.on(e, function() soon() end)
end

return soon
