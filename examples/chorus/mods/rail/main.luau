-- Far-left Discord/Slack workspace switcher rail + Activity, Channel Browser,
-- and Search quick utilities pinned at the foot.

local workspace_rail = use "workspace-rail"

type State = {}

return mod<<State>> {
	init = function()
		return {}
	end,

	update = function(state, msg)
		if type(msg) == "table" then
			if msg.select_workspace then
				return state, { { to = "provider:chorus", msg = { cmd = "select_workspace", workspace_id = msg.select_workspace } } }
			elseif msg.toggle_folder then
				return state, { { to = "provider:chorus", msg = { cmd = "toggle_folder", folder_id = msg.toggle_folder } } }
			elseif msg.cmd then
				return state, { { to = "provider:chorus", msg = msg } }
			end
		end
	end,

	view = function(_, app)
		local chorus = app.chorus
		if not chorus or chorus.demo_mode == false then
			return ui.row { width = 0 }
		end

		local items: { any } = {}
		for _, ws in chorus.workspaces or {} do
			table.insert(items, {
				id = ws.id,
				name = ws.name,
				initial = ws.initial,
				color = ws.color,
				unread = ws.unread,
				mentions = ws.mentions,
				tooltip = ws.name,
			})
		end

		local folders: { any } = {}
		for _, folder in chorus.folders or {} do
			table.insert(folders, {
				id = folder.id,
				name = folder.name,
				color = folder.color,
				collapsed = folder.collapsed,
				items = folder.items or {},
				tooltip = folder.name,
			})
		end

		local view = chorus.view or "feed"
		local huddle_on = chorus.huddle and chorus.huddle.connected == true

		return ui.column {
			class = "ch-rail",
			width = 60,
			shrink = false,
			workspace_rail {
				items = items,
				folders = folders,
				selected = if view == "feed" or view == "stage" then chorus.workspace_id else nil,
				event = "select_workspace",
				folder_event = "toggle_folder",
				add = { cmd = "add_workspace" },
				add_tooltip = "Create a demo workspace",
				fill = true,
				bottom = {
					{
						id = "activity",
						icon = "bell",
						tooltip = "Activity & Mentions",
						count = chorus.activity_unread or 0,
						selected = view == "activity",
						msg = { cmd = "set_view", view = "activity" },
					},
					{
						id = "browser",
						icon = "globe",
						tooltip = "Browse Channels",
						selected = view == "browser",
						msg = { cmd = "set_view", view = "browser" },
					},
					{
						id = "stage",
						icon = "headphones",
						tooltip = if huddle_on then "Open Active Huddle Stage" else "Start Design Lounge Huddle",
						selected = view == "stage",
						msg = { cmd = "set_view", view = "stage" },
					},
				},
			},
		}
	end,
}
