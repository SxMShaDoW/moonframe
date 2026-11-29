-- A far-left vertical strip of workspaces or servers, as in Slack and Discord:
-- avatars or icons, an active pill or unread dot on the left edge, mention
-- count bubbles, optional collapsible server folders, an add action, and
-- utility slots pinned to the bottom.

local avatar = use "avatar"
local count_bubble = use "count-bubble"

type WorkspaceItem = {
	id: string,
	name: string,
	initial: string?,
	icon: string?,
	src: string?,
	color: string?,
	unread: boolean?,
	mentions: number?,
	tooltip: string?,
	msg: any,
	context: any,
	-- A folder inline in `items`: carries its own nested `items`.
	items: { WorkspaceItem }?,
	collapsed: boolean?,
	toggle: any,
}

type Folder = {
	id: string,
	name: string,
	color: string?,
	collapsed: boolean?,
	items: { WorkspaceItem },
	toggle: any,
	tooltip: string?,
}

type Utility = {
	id: string?,
	icon: string,
	tooltip: string?,
	count: number?,
	selected: boolean?,
	msg: any,
	to: string?,
}

type Props = {
	items: { WorkspaceItem },
	folders: { Folder }?,
	selected: string?,
	event: string?,
	folder_event: string?,
	add: any,
	add_tooltip: string?,
	header: { any }?,
	bottom: { any }?,
	to: string?,
	height: number?,
	fill: boolean?,
}

-- Lists in the preview mix optional fields; typed loosely for the checker.
local function loose(list: { any }): { any }
	return list
end

local function is_element(value: any): boolean
	return type(value) == "table" and type(value.type) == "string"
end

-- Left-edge indicator: a tall accent pill for the selected workspace, or a
-- short dot for unread activity.
local function edge_mark(active: boolean, unread: boolean, left: number?): Element?
	local x = left or 0
	if active then
		return ui.row {
			class = "workspace-rail-pill",
			width = 4,
			height = 24,
			float = { left = x, top = 7 },
		}
	elseif unread then
		return ui.row {
			class = "workspace-rail-dot",
			width = 4,
			height = 8,
			float = { left = x, top = 15 },
		}
	end
	return nil
end

local function workspace_tile(item: WorkspaceItem, props: Props, in_folder: boolean?): Element
	local is_selected = item.id == props.selected
	local mentions = item.mentions or 0
	local has_unread = item.unread == true or mentions > 0
	local face: Element
	if item.icon then
		local icon_classes = { "workspace-rail-icon-tile" }
		if is_selected then
			table.insert(icon_classes, "workspace-rail-icon-tile-selected")
		end
		face = ui.row {
			class = icon_classes,
			width = 34,
			height = 34,
			align = "center",
			justify = "center",
			style = if item.color then { background = item.color, color = "#ffffff" } else nil,
			ui.icon { name = item.icon :: any },
		}
	else
		face = avatar {
			name = item.name,
			initial = item.initial,
			letters = if item.initial then nil else 2,
			src = item.src,
			color = item.color,
			size = "large",
			shape = if is_selected then "square" else "circle",
			tooltip = item.tooltip or item.name,
		}
	end

	local tile_classes = { "workspace-rail-tile" }
	if is_selected then
		table.insert(tile_classes, "workspace-rail-tile-selected")
	end

	local button = ui.row {
		class = tile_classes,
		width = 38,
		height = 38,
		align = "center",
		justify = "center",
		shrink = false,
		selected = is_selected,
		msg = item.msg or { [props.event or "workspace"] = item.id },
		context = item.context,
		to = props.to,
		tooltip = item.tooltip or item.name,
		face,
		mentions > 0 and count_bubble {
			count = mentions,
			tone = "danger",
			float = { right = -4, bottom = -4 },
		},
	}

	if in_folder then
		return ui.row {
			class = "workspace-rail-entry",
			width = 46,
			height = 38,
			align = "center",
			justify = "center",
			shrink = false,
			edge_mark(is_selected, has_unread, -7),
			button,
		}
	end

	return ui.row {
		class = "workspace-rail-entry",
		width = 60,
		height = 38,
		align = "center",
		justify = "center",
		shrink = false,
		edge_mark(is_selected, has_unread),
		button,
	}
end

local function folder_block(folder: Folder, props: Props): Element
	local total_mentions = 0
	local any_unread = false
	local any_selected = false
	for _, item in folder.items do
		total_mentions += item.mentions or 0
		if item.unread == true or (item.mentions or 0) > 0 then
			any_unread = true
		end
		if item.id == props.selected then
			any_selected = true
		end
	end

	local toggle_msg = folder.toggle or { [props.folder_event or "toggle_folder"] = folder.id }

	if folder.collapsed then
		local mini: { Element } = {}
		for index, item in folder.items do
			if index > 4 then
				break
			end
			mini[#mini + 1] = avatar {
				name = item.name,
				initial = item.initial,
				src = item.src,
				color = item.color,
				size = "small",
				shape = "circle",
				tooltip = folder.tooltip or folder.name,
			}
		end
		local grid = if #mini > 0
			then ui.column {
				gap = "none",
				align = "center",
				justify = "center",
				ui.row {
					class = "workspace-rail-mini-row",
					align = "center",
					justify = "center",
					mini[1],
					mini[2] or false,
				},
				#mini > 2 and ui.row {
					class = "workspace-rail-mini-row",
					align = "center",
					justify = "center",
					mini[3],
					mini[4] or false,
				},
			}
			else ui.icon { name = "folder", size = "normal" }

		return ui.row {
			class = "workspace-rail-entry",
			width = 60,
			height = 42,
			align = "center",
			justify = "center",
			shrink = false,
			edge_mark(any_selected, any_unread),
			ui.row {
				class = if any_selected then { "workspace-rail-folder-closed", "workspace-rail-tile-selected" } else "workspace-rail-folder-closed",
				width = 40,
				height = 40,
				align = "center",
				justify = "center",
				shrink = false,
				selected = any_selected,
				msg = toggle_msg,
				to = props.to,
				tooltip = folder.tooltip or `{folder.name} ({#folder.items})`,
				style = if folder.color then { background = `{folder.color}/18` } else nil,
				grid,
				total_mentions > 0 and count_bubble {
					count = total_mentions,
					tone = "danger",
					float = { right = -4, bottom = -4 },
				},
			},
		}
	end

	local rows: { Element } = {
		ui.row {
			class = "workspace-rail-folder-head",
			width = 36,
			height = 28,
			align = "center",
			justify = "center",
			shrink = false,
			msg = toggle_msg,
			to = props.to,
			tooltip = folder.tooltip or `Collapse {folder.name}`,
			style = if folder.color then { color = folder.color } else nil,
			ui.icon { name = "folder-open", size = "small" },
		},
	}
	for _, item in folder.items do
		rows[#rows + 1] = workspace_tile(item, props, true)
	end

	return ui.row {
		width = 60,
		align = "center",
		justify = "center",
		shrink = false,
		ui.column {
			class = "workspace-rail-folder-open",
			width = 48,
			align = "center",
			shrink = false,
			style = if folder.color then { border_color = `{folder.color}/35`, background = `{folder.color}/10` } else nil,
			table.unpack(rows),
		},
	}
end

local function utility_slot(entry: any, props: Props): Element
	if is_element(entry) then
		return entry
	end
	local item: Utility = entry
	local count = item.count or 0
	return ui.row {
		class = "workspace-rail-utility",
		width = 36,
		height = 36,
		align = "center",
		justify = "center",
		shrink = false,
		selected = item.selected == true,
		msg = item.msg or (if item.id then { [props.event or "workspace"] = item.id } else nil),
		to = item.to or props.to,
		tooltip = item.tooltip,
		ui.icon { name = item.icon :: any },
		count > 0 and count_bubble {
			count = count,
			tone = "danger",
			float = { top = -3, right = -3 },
		},
	}
end

return component {
	title = "Workspace Rail",
	category = "Messaging",
	icon = "layers",
	description = "A far-left strip of workspace and server tiles with active pills, unread dots, mention count bubbles, collapsible folders, an add action, and bottom utilities.",
	when = "Switching between team-chat workspaces or servers on the left edge of a Slack, Discord, or Teams layout. For IDE view icons use `activity-bar`; for a collapsed general sidebar use `rail`.",
	props = {
		["items"] = "list of workspaces `{ id, name, initial?, icon?, src?, color?, unread?, mentions?, tooltip?, msg?, context? }`, or inline folders `{ id, name, color?, collapsed?, items, toggle? }`",
		["folders"] = "optional separate list of collapsible server folders `{ id, name, color?, collapsed?, items, toggle?, tooltip? }`",
		["selected"] = "id of the active workspace, shown with a left accent pill and rounded-square frame",
		["event"] = "message key sent when clicking a workspace; default \"workspace\" (`{ workspace = id }`)",
		["folder_event"] = "message key sent when toggling a folder; default \"toggle_folder\" (`{ toggle_folder = id }`)",
		["add"] = "message sent by the `+` Add workspace button; omit to hide the button",
		["add_tooltip"] = "tooltip for the `+` button (default \"Add workspace\")",
		["header"] = "elements or utility items `{ icon, tooltip?, count?, selected?, msg }` pinned above a divider at the top",
		["bottom"] = "elements or utility items pinned to the bottom (notifications, settings, profile)",
		["to"] = "mod to send messages to, if not the drawing one",
		["height"] = "fixed height in pixels; in a row it stretches to the row's height",
		["fill"] = "grow to fill a column parent's height (default false)",
	},
	styles = {
		[".workspace-rail"] = {
			background = "sidebar",
			border = "right",
			border_color = "border",
			padding = { 10, 0 },
			gap = 8,
		},
		[".workspace-rail-list"] = { gap = 8 },
		[".workspace-rail-top"] = { gap = 8 },
		[".workspace-rail-entry"] = { gap = 0 },
		[".workspace-rail-divider"] = { background = "border" },
		[".workspace-rail-pill"] = { background = "accent", radius = { 0, 4, 4, 0 } },
		[".workspace-rail-dot"] = { background = "foreground", radius = { 0, 4, 4, 0 } },
		[".workspace-rail-tile"] = { radius = 999, padding = 2 },
		[".workspace-rail-tile:hover"] = { background = "list-hover" },
		[".workspace-rail-tile-selected"] = {
			radius = 10,
			border = "all",
			border_color = "accent",
			background = "accent/12",
		},
		[".workspace-rail-icon-tile"] = {
			radius = 999,
			background = "secondary",
			color = "foreground",
		},
		[".workspace-rail-icon-tile-selected"] = {
			radius = 8,
			background = "accent",
			color = "accent-foreground",
		},
		[".workspace-rail-folder-closed"] = {
			radius = 12,
			background = "secondary",
			color = "muted-foreground",
			border = "all",
			border_color = "border",
		},
		[".workspace-rail-folder-closed:hover"] = { background = "list-hover", color = "foreground" },
		[".workspace-rail-folder-open"] = {
			radius = 14,
			padding = { 4, 0, 6, 0 },
			gap = 4,
			background = "muted",
			border = "all",
			border_color = "border",
		},
		[".workspace-rail-folder-head"] = { radius = 8, color = "muted-foreground" },
		[".workspace-rail-folder-head:hover"] = { background = "list-hover", color = "foreground" },
		[".workspace-rail-mini-row"] = { gap = 2 },
		[".workspace-rail-add"] = {
			radius = 999,
			border = "all",
			border_color = "border",
			color = "muted-foreground",
		},
		[".workspace-rail-add:hover"] = {
			background = "accent/14",
			border_color = "accent/50",
			color = "accent",
		},
		[".workspace-rail-utility"] = { radius = 10, color = "muted-foreground" },
		[".workspace-rail-utility:hover"] = { background = "list-hover", color = "foreground" },
		[".workspace-rail-utility:selected"] = { background = "accent/15", color = "accent" },
		[".workspace-rail-bottom"] = { gap = 6 },
	},
	usage = [[local workspace_rail = use "workspace-rail"

workspace_rail {
	selected = state.workspace,
	header = { { id = "home", icon = "message-square", tooltip = "Direct messages", selected = state.workspace == "home" } },
	items = {
		{ id = "acme", name = "Acme Eng", unread = true, mentions = 3 },
		{ id = "design", name = "Design Guild", unread = true },
		{ id = "oss", name = "Moonframe OSS" },
	},
	folders = {
		{ id = "clients", name = "Clients", color = "#5b8def", collapsed = state.clients_closed, items = {
			{ id = "lumen", name = "Lumen Retail", mentions = 1 },
			{ id = "northwind", name = "Northwind" },
		} },
	},
	add = "add-workspace",
	bottom = {
		{ id = "activity", icon = "bell", tooltip = "Activity", count = 2 },
		{ id = "settings", icon = "settings", tooltip = "Settings" },
	},
}]],
	example = {
		selected = "acme",
		height = 460,
		header = loose {
			{ id = "home", icon = "message-square", tooltip = "Direct messages" },
		},
		items = loose {
			{ id = "acme", name = "Acme Eng", color = "#4f46e5" },
			{ id = "design", name = "Design Guild", unread = true, mentions = 4 },
			{ id = "ops", name = "Ops & SRE", unread = true },
		},
		folders = loose {
			{
				id = "clients",
				name = "Clients",
				color = "#22a99a",
				collapsed = true,
				items = loose {
					{ id = "lumen", name = "Lumen Retail", mentions = 2 },
					{ id = "harbor", name = "Harbor Labs" },
					{ id = "north", name = "Northwind" },
				},
			},
		},
		add = "add-workspace",
		bottom = loose {
			{ id = "activity", icon = "bell", tooltip = "Activity", count = 5 },
			{ id = "settings", icon = "settings", tooltip = "Workspace settings" },
		},
	},

	build = function(props: Props)
		local top: { Element } = {}
		if props.header and #props.header > 0 then
			for _, entry in props.header do
				top[#top + 1] = utility_slot(entry, props)
			end
			top[#top + 1] = ui.row { class = "workspace-rail-divider", width = 28, height = 1, shrink = false }
		end

		local body: { Element } = {}
		for _, item in props.items do
			if item.items ~= nil then
				body[#body + 1] = folder_block(item :: any, props)
			else
				body[#body + 1] = workspace_tile(item, props, false)
			end
		end
		if props.folders then
			for _, folder in props.folders do
				body[#body + 1] = folder_block(folder, props)
			end
		end
		if props.add ~= nil then
			body[#body + 1] = ui.row {
				class = "workspace-rail-add",
				width = 36,
				height = 36,
				align = "center",
				justify = "center",
				shrink = false,
				msg = props.add,
				to = props.to,
				tooltip = props.add_tooltip or "Add workspace",
				ui.icon { name = "plus" },
			}
		end

		local footer: { Element } = {}
		if props.bottom and #props.bottom > 0 then
			footer[#footer + 1] = ui.row { class = "workspace-rail-divider", width = 28, height = 1, shrink = false }
			for _, entry in props.bottom do
				footer[#footer + 1] = utility_slot(entry, props)
			end
		end

		local scrolls = props.fill == true or props.height ~= nil
		return ui.column {
			class = "workspace-rail",
			align = "center",
			width = 60,
			shrink = false,
			grow = props.fill == true,
			height = props.height,
			#top > 0 and ui.column {
				class = "workspace-rail-top",
				align = "center",
				shrink = false,
				table.unpack(top),
			},
			ui.column {
				class = "workspace-rail-list",
				align = "center",
				grow = scrolls,
				scroll = if scrolls then "y" else nil,
				scrollbar = false,
				table.unpack(body),
			},
			not scrolls and #footer > 0 and ui.spacer(),
			#footer > 0 and ui.column {
				class = "workspace-rail-bottom",
				align = "center",
				shrink = false,
				table.unpack(footer),
			},
		}
	end,
}
