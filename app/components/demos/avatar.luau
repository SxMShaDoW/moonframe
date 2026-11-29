-- Workspace and people avatars: click one to cycle its agent status or chat
-- presence dot; switch the shape and size. The same name always gets the same
-- colour.
local avatar = use "avatar"
local segmented = use "segmented"

local AGENT_CYCLE = { none = "working", working = "blocked", blocked = "done", done = "idle", idle = "none" }
local PRESENCE_CYCLE = { online = "away", away = "dnd", dnd = "offline", offline = "online" }

type State = {
	size: string,
	shape: string,
	spaces: { { name: string, status: string } },
	people: { { name: string, status: string } },
}

return mod<<State>> {
	init = function(previous)
		return previous
			or {
				size = "xlarge",
				shape = "square",
				spaces = {
					{ name = "harbor-docs", status = "working" },
					{ name = "moonframe", status = "blocked" },
					{ name = "lumen", status = "none" },
					{ name = "ledger", status = "done" },
					{ name = "penso", status = "idle" },
				},
				people = {
					{ name = "Alex Kim", status = "online" },
					{ name = "Maya Lin", status = "away" },
					{ name = "Sam Rivera", status = "dnd" },
					{ name = "Jordan Park", status = "offline" },
				},
			}
	end,

	update = function(state, msg)
		if type(msg) ~= "table" then
			return
		end
		if msg.size then
			state.size = msg.size
		elseif msg.shape then
			state.shape = msg.shape
		elseif msg.cycle then
			local space = state.spaces[msg.cycle]
			space.status = AGENT_CYCLE[space.status]
		elseif msg.presence then
			local person = state.people[msg.presence]
			person.status = PRESENCE_CYCLE[person.status]
		end
	end,

	view = function(state)
		local tiles: { Element } = {}
		for index, space in state.spaces do
			tiles[index] = ui.column {
				gap = "small",
				align = "center",
				msg = { cycle = index },
				avatar {
					name = space.name,
					size = state.size,
					shape = state.shape,
					status = if space.status == "none" then nil else space.status,
				},
				ui.text { space.name, size = "small", tone = "muted" },
			}
		end
		local presence: { Element } = {}
		for index, person in state.people do
			presence[index] = ui.column {
				gap = "small",
				align = "center",
				msg = { presence = index },
				avatar {
					name = person.name,
					letters = 2,
					size = state.size,
					shape = "circle",
					status = person.status,
				},
				ui.text { person.name, size = "small", tone = "muted" },
				ui.text { person.status, size = "small", tone = "muted" },
			}
		end
		return ui.column {
			gap = "large",
			ui.row {
				gap = "normal",
				segmented {
					selected = state.shape,
					small = true,
					event = "shape",
					options = { { id = "square", label = "Square" }, { id = "circle", label = "Circle" } },
				},
				segmented {
					selected = state.size,
					small = true,
					event = "size",
					options = {
						{ id = "small", label = "S" },
						{ id = "normal", label = "M" },
						{ id = "large", label = "L" },
						{ id = "xlarge", label = "XL" },
					},
				},
			},
			ui.column {
				gap = "small",
				ui.text { "Agent status", size = "small", tone = "muted" },
				ui.row { gap = "large", align = "end", table.unpack(tiles) },
			},
			ui.column {
				gap = "small",
				ui.text { "Chat presence", size = "small", tone = "muted" },
				ui.row { gap = "large", align = "end", table.unpack(presence) },
			},
		}
	end,
}
