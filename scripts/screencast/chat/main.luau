local chat = use "agent-chat"

return mod {
	window = { size = { width = 720, height = 560 } },
	view = function()
		return chat { id = "recording", title = "Ask the agent" }
	end,
}
