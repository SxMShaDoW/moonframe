-- Workspace switcher: click a server to open it and clear its unread count,
-- click the Clients folder to expand or collapse it, click `+` to add a new
-- workspace, or simulate a mention.

local workspace_rail = use "workspace-rail"

type Workspace = {
	id: string,
	name: string,
	color: string?,
	unread: boolean?,
	mentions: number?,
}

type State = {
	selected: string,
	clients_collapsed: boolean,
	activity_count: number,
	workspaces: { Workspace },
	clients: { Workspace },
}

local function find_workspace(state: State, id: string): Workspace?
	for _, ws in state.workspaces do
		if ws.id == id then
			return ws
		end
	end
	for _, ws in state.clients do
		if ws.id == id then
			return ws
		end
	end
	return nil
end

return mod<<State>> {
	init = function(previous)
		return previous
			or {
				selected = "acme",
				clients_collapsed = true,
				activity_count = 3,
				workspaces = {
					{ id = "acme", name = "Acme Eng", color = "#4f46e5" },
					{ id = "design", name = "Design Guild", unread = true, mentions = 4 },
					{ id = "ops", name = "Ops & SRE", unread = true },
				},
				clients = {
					{ id = "lumen", name = "Lumen Retail", mentions = 2 },
					{ id = "harbor", name = "Harbor Labs" },
					{ id = "north", name = "Northwind", unread = true },
				},
			}
	end,

	update = function(state, msg)
		if msg == "add-workspace" then
			local n = #state.workspaces + 1
			local id = `team-{n}`
			table.insert(state.workspaces, { id = id, name = `Team {n}` })
			state.selected = id
		elseif msg == "ping" then
			local design = find_workspace(state, "design")
			if design then
				design.unread = true
				design.mentions = (design.mentions or 0) + 1
			end
			state.activity_count += 1
		elseif type(msg) == "table" then
			if msg.toggle_folder == "clients" then
				state.clients_collapsed = not state.clients_collapsed
			elseif msg.workspace then
				state.selected = msg.workspace
				if msg.workspace == "activity" then
					state.activity_count = 0
				else
					local ws = find_workspace(state, msg.workspace)
					if ws then
						ws.unread = false
						ws.mentions = 0
					end
				end
			end
		end
	end,

	view = function(state)
		local active = find_workspace(state, state.selected)
		local title = if active
			then active.name
			elseif state.selected == "home" then "Direct Messages"
			elseif state.selected == "activity" then "Activity"
			else "Workspace Settings"

		return ui.row {
			height = 420,
			gap = "none",
			workspace_rail {
				selected = state.selected,
				header = {
					{ id = "home", icon = "message-square", tooltip = "Direct messages", selected = state.selected == "home" },
				},
				items = state.workspaces :: { any },
				folders = {
					{
						id = "clients",
						name = "Clients",
						color = "#22a99a",
						collapsed = state.clients_collapsed,
						items = state.clients,
					},
				} :: { any },
				add = "add-workspace",
				bottom = {
					{
						id = "activity",
						icon = "bell",
						tooltip = "Activity",
						count = state.activity_count,
						selected = state.selected == "activity",
					},
					{ id = "settings", icon = "settings", tooltip = "Settings", selected = state.selected == "settings" },
				},
			},
			ui.column {
				grow = true,
				padding = "large",
				gap = "normal",
				ui.text { title, size = "large", weight = "bold" },
				ui.text {
					`Folder "Clients" is {if state.clients_collapsed then "collapsed" else "expanded"}. Click a workspace to clear its unread badge.`,
					tone = "muted",
					size = "small",
				},
				ui.row {
					gap = "small",
					ui.button { "Simulate mention", icon = "bell", small = true, variant = "outline", msg = "ping" },
					ui.button {
						if state.clients_collapsed then "Expand folder" else "Collapse folder",
						icon = "folder",
						small = true,
						variant = "ghost",
						msg = { toggle_folder = "clients" },
					},
				},
			},
		}
	end,
}
