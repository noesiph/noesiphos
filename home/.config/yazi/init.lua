if Dnd and Dnd.drag then
	local drag = Dnd.drag
	function Dnd.drag(event)
		if event.type == "offer" then
			os.execute("qs ipc call hole peek >/dev/null 2>&1 &")
		elseif event.type == "end" or event.type == "error" then
			os.execute("qs ipc call hole unpeek >/dev/null 2>&1 &")
		end
		return drag(event)
	end
end
