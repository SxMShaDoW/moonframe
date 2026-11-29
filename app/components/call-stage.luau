-- A full call, huddle or meeting stage view (Discord / Teams / Slack Huddles):
-- top bar with title, live timer, count, Grid/Spotlight toggle and invite/pop-out;
-- auto-arranged participant grid or spotlight + filmstrip; bottom floating call
-- control bar with mic, camera, screen share, raise hand/reactions, panel toggles,
-- settings and red Leave Call button.

local avatar = use "avatar"
local icon_button = use "icon-button"

type Participant = {
	id: string?,
	name: string,
	src: string?,
	color: string?,
	speaking: boolean?,
	muted: boolean?,
	hand_raised: boolean?,
	presenting: boolean?,
	is_self: boolean?,
	subtitle: string?,
	video_src: string?,
	content: Element?,
	msg: any,
}

type Props = {
	title: string,
	subtitle: string?,
	duration: string?,
	participants: { Participant },
	layout: ("grid" | "spotlight")?,
	pinned: string?,
	columns: number?,
	tile_height: number?,
	muted: boolean?,
	camera_on: boolean?,
	sharing: boolean?,
	hand_raised: boolean?,
	chat_open: boolean?,
	chat_badge: any,
	participants_open: boolean?,
	layout_msg: any,
	pin_msg: any,
	invite_msg: any,
	popout_msg: any,
	mute_msg: any,
	camera_msg: any,
	share_msg: any,
	hand_msg: any,
	reaction_msg: any,
	chat_msg: any,
	participants_msg: any,
	settings_msg: any,
	leave_msg: any,
	leave_label: string?,
	side_panel: Element?,
	header_actions: { any }?,
	to: string?,
}

local function with(message: any, fields: { [string]: any }): any
	if message == nil then
		return nil
	end
	local copy: { [string]: any } = {}
	if typeof(message) == "table" then
		for key, value in message do
			copy[key] = value
		end
	else
		copy.msg = message
	end
	for key, value in fields do
		copy[key] = value
	end
	return copy
end

local function participant_id(person: Participant): string
	return person.id or person.name
end

local function grid_columns(count: number, override: number?): number
	if override ~= nil and override >= 1 then
		return math.floor(override)
	end
	if count <= 1 then
		return 1
	elseif count <= 4 then
		return 2
	elseif count <= 9 then
		return 3
	end
	return 4
end

local function pick_spotlight(participants: { Participant }, pinned: string?): number
	if pinned ~= nil then
		for index, person in participants do
			if participant_id(person) == pinned or person.name == pinned then
				return index
			end
		end
	end
	for index, person in participants do
		if person.presenting or person.content ~= nil then
			return index
		end
	end
	for index, person in participants do
		if person.speaking then
			return index
		end
	end
	return 1
end

local function build_tile(
	person: Participant,
	opts: {
		pinned: boolean,
		compact: boolean,
		spotlight: boolean,
		height: number?,
		width: number?,
		pin_msg: any,
		to: string?,
	}
): Element
	local id = participant_id(person)
	local classes: { string } = { "call-stage-tile" }
	if opts.compact then
		table.insert(classes, "call-stage-tile-compact")
	elseif opts.spotlight then
		table.insert(classes, "call-stage-tile-spotlight")
	end
	if person.speaking then
		table.insert(classes, "call-stage-tile-speaking")
	elseif person.presenting then
		table.insert(classes, "call-stage-tile-presenting")
	end

	local pin_action = person.msg
	if pin_action == nil and opts.pin_msg ~= nil then
		pin_action = with(opts.pin_msg, {
			participant = id,
			pinned = not opts.pinned,
		})
	end

	local media: Element
	if person.content ~= nil then
		media = ui.column {
			class = "call-stage-media",
			grow = true,
			person.content,
		}
	elseif person.video_src ~= nil then
		media = ui.column {
			class = "call-stage-media",
			grow = true,
			ui.image {
				src = person.video_src,
				fit = "cover",
			},
		}
	else
		local avatar_size = if opts.compact then "large" else "xlarge"
		media = ui.column {
			class = "call-stage-avatar-wrap",
			grow = true,
			align = "center",
			justify = "center",
			ui.row {
				class = if person.speaking
					then { "call-stage-avatar-ring", "call-stage-avatar-ring-speaking" }
					else "call-stage-avatar-ring",
				self_align = "center",
				shrink = false,
				align = "center",
				justify = "center",
				avatar {
					name = person.name,
					src = person.src,
					color = person.color,
					size = avatar_size,
					shape = "circle",
					letters = 2,
				},
			},
			not opts.compact and person.subtitle ~= nil and ui.text {
				person.subtitle,
				class = "call-stage-tile-sub",
				truncate = true,
			},
		}
	end

	local top_badges: { Element } = {}
	if person.presenting then
		table.insert(top_badges, ui.row {
			class = { "call-stage-pill", "call-stage-pill-presenting" },
			hug = true,
			shrink = false,
			align = "center",
			ui.icon { name = "monitor", size = "small" },
			not opts.compact and ui.text { "Presenting", size = "small", weight = "medium" },
		})
	end
	if person.hand_raised then
		table.insert(top_badges, ui.row {
			class = { "call-stage-pill", "call-stage-pill-hand" },
			hug = true,
			shrink = false,
			align = "center",
			tooltip = `{person.name} raised their hand`,
			ui.icon { name = "arrow-up", size = "small" },
			not opts.compact and ui.text { "Hand raised", size = "small", weight = "medium" },
		})
	end

	local pin_button: Child = false
	if pin_action ~= nil then
		pin_button = ui.row {
			class = if opts.pinned
				then { "call-stage-pin", "call-stage-pin-active" }
				else "call-stage-pin",
			float = { at = "top-right", inset = if opts.compact then 6 else 10 },
			width = 24,
			height = 24,
			align = "center",
			justify = "center",
			tooltip = if opts.pinned then `Unpin {person.name}` else `Spotlight {person.name}`,
			msg = pin_action,
			to = opts.to,
			ui.icon { name = (if opts.pinned then "pin-off" else "pin") :: any, size = "small" },
		}
	end

	local name_pill = ui.row {
		class = "call-stage-name-pill",
		float = { at = "bottom-left", inset = if opts.compact then 6 else 10 },
		hug = true,
		align = "center",
		person.speaking and ui.row {
			class = "call-stage-speak-dot",
			width = 7,
			height = 7,
			shrink = false,
		},
		ui.text {
			if person.is_self then `{person.name} (You)` else person.name,
			class = "call-stage-name-text",
			truncate = true,
		},
		person.muted and ui.icon {
			name = "mic",
			class = "call-stage-muted-icon",
			size = "small",
			tooltip = "Muted",
		},
	}

	return ui.column {
		class = classes,
		grow = not opts.compact,
		shrink = not opts.compact,
		width = opts.width,
		height = opts.height,
		msg = pin_action,
		to = opts.to,
		media,
		#top_badges > 0 and ui.row {
			class = "call-stage-top-badges",
			float = { at = "top-left", inset = if opts.compact then 6 else 10 },
			hug = true,
			align = "center",
			table.unpack(top_badges),
		},
		pin_button,
		name_pill,
	}
end

return component {
	title = "Call Stage",
	category = "Content",
	icon = "users",
	description = "A full call, huddle or meeting stage with top header, auto-arranged participant grid or spotlight + filmstrip view, speaker rings, status badges, and floating bottom call controls.",
	when = "Main stage for a live voice/video call, team meeting or Slack huddle. Supports Grid and Spotlight layouts, video or screen-share slots, pinning participants, and a floating control dock. Pair with `voice-channel-item` and `huddle-bar`.",
	props = {
		["title"] = "call or channel title shown in the top bar",
		["subtitle"] = "optional muted subtitle beside the title",
		["duration"] = "live elapsed timer text (e.g. \"24:18\")",
		["participants"] = "list of { id?, name, src?, color?, speaking?, muted?, hand_raised?, presenting?, is_self?, subtitle?, video_src?, content?, msg? }",
		["layout"] = "\"grid\" (default) or \"spotlight\"",
		["pinned"] = "id or name of the participant pinned in spotlight mode",
		["columns"] = "override automatic grid column count",
		["tile_height"] = "height in pixels for grid tiles (default 148)",
		["muted"] = "local microphone is muted",
		["camera_on"] = "local camera is enabled",
		["sharing"] = "local screen share is active",
		["hand_raised"] = "local user has raised their hand",
		["chat_open"] = "chat side panel toggle is active",
		["chat_badge"] = "optional unread count badge on the chat button",
		["participants_open"] = "participants side panel toggle is active",
		["layout_msg"] = "message sent by Grid/Spotlight toggle, with `layout` added",
		["pin_msg"] = "message sent when pinning/clicking a tile, with `participant` and `pinned` added",
		["invite_msg"] = "message sent by the top-bar Invite button",
		["popout_msg"] = "message sent by the top-bar Pop-out button",
		["mute_msg"] = "message sent by the bottom Mic toggle",
		["camera_msg"] = "message sent by the bottom Camera toggle",
		["share_msg"] = "message sent by the bottom Screen Share toggle",
		["hand_msg"] = "message sent by the Raise Hand toggle",
		["reaction_msg"] = "message sent by the Reaction button",
		["chat_msg"] = "message sent by the Chat panel toggle",
		["participants_msg"] = "message sent by the Participants panel toggle",
		["settings_msg"] = "message sent by the Settings button",
		["leave_msg"] = "message sent by the red Leave Call button",
		["leave_label"] = "text on the Leave button (default \"Leave\")",
		["side_panel"] = "optional element rendered to the right of the stage (e.g. chat or participants drawer)",
		["header_actions"] = "extra elements placed on the right of the top bar",
		["to"] = "mod to send messages to, if not the drawing one",
	},
	styles = {
		[".call-stage"] = {
			background = "sidebar",
			border = "all",
			border_color = "border",
			radius = 12,
			clip = true,
		},
		[".call-stage-header"] = {
			background = "background",
			border = "bottom",
			border_color = "border",
			padding = { 8, 12 },
			gap = 10,
		},
		[".call-stage-title-group"] = { gap = 8 },
		[".call-stage-live-dot"] = { radius = 999, background = "success" },
		[".call-stage-title"] = { weight = "semibold", color = "foreground" },
		[".call-stage-subtitle"] = { size = "small", color = "muted-foreground" },
		[".call-stage-meta"] = {
			padding = { 2, 7 },
			radius = 999,
			background = "secondary",
			color = "muted-foreground",
			gap = 4,
		},
		[".call-stage-timer"] = { size = "small", font = "mono", color = "foreground" },
		[".call-stage-count"] = { size = "small", color = "muted-foreground" },
		[".call-stage-layout-switch"] = {
			background = "secondary",
			radius = 8,
			padding = 2,
			gap = 2,
		},
		[".call-stage-layout-btn"] = {
			padding = { 4, 8 },
			radius = 6,
			gap = 5,
			color = "muted-foreground",
		},
		[".call-stage-layout-btn:hover"] = { color = "foreground" },
		[".call-stage-layout-btn:selected"] = {
			background = "background",
			color = "foreground",
			shadow = "small",
		},
		[".call-stage-header-actions"] = { gap = 4 },
		[".call-stage-workspace"] = { gap = 0 },
		[".call-stage-main"] = { padding = 12, gap = 12 },
		[".call-stage-grid"] = { gap = 10 },
		[".call-stage-grid-row"] = { gap = 10 },
		[".call-stage-spotlight"] = { gap = 10 },
		[".call-stage-filmstrip"] = { gap = 8, padding = { bottom = 2 } },
		[".call-stage-tile"] = {
			background = "secondary",
			border = "all",
			border_color = "border",
			radius = 12,
			clip = true,
		},
		[".call-stage-tile-compact"] = { radius = 10 },
		[".call-stage-tile-spotlight"] = { background = "background" },
		[".call-stage-tile-speaking"] = { border_color = "success" },
		[".call-stage-tile-presenting"] = { border_color = "accent" },
		[".call-stage-media"] = { background = "background" },
		[".call-stage-avatar-wrap"] = { gap = 8, padding = 12 },
		[".call-stage-avatar-ring"] = {
			padding = 3,
			radius = 999,
			border = "all",
			border_color = "background/0",
		},
		[".call-stage-avatar-ring-speaking"] = {
			border_color = "success",
			background = "success/16",
		},
		[".call-stage-tile-sub"] = { size = "small", color = "muted-foreground" },
		[".call-stage-top-badges"] = { gap = 6 },
		[".call-stage-pill"] = {
			padding = { 2, 7 },
			radius = 999,
			gap = 4,
			background = "background/85",
			border = "all",
			border_color = "border",
		},
		[".call-stage-pill-presenting"] = {
			background = "accent",
			border_color = "accent",
			color = "accent-foreground",
		},
		[".call-stage-pill-hand"] = {
			background = "warning/20",
			border_color = "warning/50",
			color = "warning",
		},
		[".call-stage-pin"] = {
			radius = 999,
			background = "background/80",
			border = "all",
			border_color = "border",
			color = "muted-foreground",
		},
		[".call-stage-pin:hover"] = { color = "foreground", background = "background" },
		[".call-stage-pin-active"] = {
			background = "accent",
			border_color = "accent",
			color = "accent-foreground",
		},
		[".call-stage-name-pill"] = {
			padding = { 3, 8 },
			radius = 8,
			gap = 5,
			background = "background/85",
			border = "all",
			border_color = "border",
		},
		[".call-stage-speak-dot"] = { radius = 999, background = "success" },
		[".call-stage-name-text"] = { size = "small", weight = "medium", color = "foreground" },
		[".call-stage-muted-icon"] = { color = "danger" },
		[".call-stage-empty"] = { padding = 32, gap = 8 },
		[".call-stage-dock-wrap"] = { padding = { top = 2 } },
		[".call-stage-dock"] = {
			background = "background",
			border = "all",
			border_color = "border",
			radius = 14,
			padding = { 6, 10 },
			gap = 6,
			shadow = "small",
		},
		[".call-stage-ctrl"] = {
			radius = 10,
			padding = { 6, 10 },
			gap = 5,
			background = "secondary",
			color = "foreground",
		},
		[".call-stage-ctrl:hover"] = { background = "list-hover" },
		[".call-stage-ctrl-active"] = { background = "accent/16", color = "accent" },
		[".call-stage-ctrl-live"] = { background = "success/16", color = "success" },
		[".call-stage-ctrl-warn"] = { background = "warning/18", color = "warning" },
		[".call-stage-ctrl-danger"] = { background = "danger/16", color = "danger" },
		[".call-stage-ctrl-badge"] = {
			padding = { 0, 5 },
			radius = 999,
			background = "accent",
			color = "accent-foreground",
			size = "small",
			weight = "medium",
		},
		[".call-stage-sep"] = { background = "border" },
		[".call-stage-leave"] = {
			radius = 10,
			padding = { 6, 14 },
			gap = 6,
			background = "danger",
			color = "#ffffff",
		},
		[".call-stage-leave:hover"] = { background = "danger/85", color = "#ffffff" },
		[".call-stage-leave-label"] = { weight = "semibold", size = "small", color = "#ffffff" },
		[".call-stage-side"] = {
			background = "background",
			border = "left",
			border_color = "border",
			padding = 12,
			gap = 8,
		},
	},
	example = {
		title = "Design Review Huddle",
		duration = "24:18",
		layout = "grid",
		participants = {
			{ id = "maya", name = "Maya Lin", speaking = true, presenting = true, subtitle = "Presenting Figma" },
			{ id = "noah", name = "Noah Brooks", hand_raised = true },
			{ id = "priya", name = "Priya Patel", muted = true },
			{ id = "you", name = "Alex Kim", is_self = true },
		},
		camera_on = true,
		sharing = false,
		chat_badge = 2,
		layout_msg = "set-layout",
		pin_msg = "pin",
		invite_msg = "invite",
		popout_msg = "popout",
		mute_msg = "mute",
		camera_msg = "camera",
		share_msg = "share",
		hand_msg = "hand",
		reaction_msg = "react",
		chat_msg = "chat",
		participants_msg = "participants",
		settings_msg = "settings",
		leave_msg = "leave",
	},
	usage = [[local call_stage = use "call-stage"

call_stage {
	title = "Design Review Huddle",
	duration = "24:18",
	layout = state.layout,
	pinned = state.pinned,
	participants = state.participants,
	muted = state.muted,
	camera_on = state.camera_on,
	sharing = state.sharing,
	hand_raised = state.hand_raised,
	layout_msg = "layout",
	pin_msg = "pin",
	mute_msg = "mute",
	camera_msg = "camera",
	share_msg = "share",
	hand_msg = "hand",
	leave_msg = "leave",
}]],

	build = function(props: Props)
		local participants = props.participants or {}
		local count = #participants
		local layout = if props.layout == "spotlight" then "spotlight" else "grid"
		local tile_height = props.tile_height or 148

		local layout_switch: Child = false
		if props.layout_msg ~= nil then
			layout_switch = ui.row {
				class = "call-stage-layout-switch",
				hug = true,
				shrink = false,
				align = "center",
				ui.row {
					class = "call-stage-layout-btn",
					align = "center",
					selected = layout == "grid",
					tooltip = "Grid view",
					msg = with(props.layout_msg, { layout = "grid" }),
					to = props.to,
					ui.icon { name = "layout-grid", size = "small" },
					ui.text { "Grid", size = "small", weight = "medium" },
				},
				ui.row {
					class = "call-stage-layout-btn",
					align = "center",
					selected = layout == "spotlight",
					tooltip = "Spotlight view",
					msg = with(props.layout_msg, { layout = "spotlight" }),
					to = props.to,
					ui.icon { name = "columns-2", size = "small" },
					ui.text { "Spotlight", size = "small", weight = "medium" },
				},
			}
		end

		local header_extras: { Child } = {}
		if props.invite_msg ~= nil then
			table.insert(header_extras, icon_button {
				icon = "user-plus",
				tooltip = "Invite people",
				msg = props.invite_msg,
				to = props.to,
				size = "small",
			})
		end
		if props.popout_msg ~= nil then
			table.insert(header_extras, icon_button {
				icon = "external-link",
				tooltip = "Pop out call",
				msg = props.popout_msg,
				to = props.to,
				size = "small",
			})
		end
		for _, extra in props.header_actions or {} do
			table.insert(header_extras, extra)
		end

		local header = ui.row {
			class = "call-stage-header",
			align = "center",
			ui.row {
				class = "call-stage-title-group",
				grow = true,
				align = "center",
				ui.row {
					class = "call-stage-live-dot",
					width = 8,
					height = 8,
					shrink = false,
				},
				ui.text { props.title, class = "call-stage-title", truncate = true },
				props.subtitle ~= nil and ui.text { props.subtitle, class = "call-stage-subtitle", truncate = true },
				props.duration ~= nil and ui.row {
					class = "call-stage-meta",
					hug = true,
					shrink = false,
					align = "center",
					tooltip = "Call duration",
					ui.icon { name = "clock", size = "small" },
					ui.text { props.duration, class = "call-stage-timer" },
				},
				ui.row {
					class = "call-stage-meta",
					hug = true,
					shrink = false,
					align = "center",
					tooltip = `{count} participants`,
					ui.icon { name = "users", size = "small" },
					ui.text { tostring(count), class = "call-stage-count" },
				},
			},
			layout_switch,
			#header_extras > 0 and ui.row {
				class = "call-stage-header-actions",
				hug = true,
				shrink = false,
				align = "center",
				table.unpack(header_extras),
			},
		}

		local stage_body: Element
		if count == 0 then
			stage_body = ui.column {
				class = "call-stage-empty",
				grow = true,
				align = "center",
				justify = "center",
				ui.icon { name = "headphones", size = "title", tone = "muted" },
				ui.text { "Waiting for others to join…", tone = "muted" },
			}
		elseif layout == "spotlight" then
			local focus_index = pick_spotlight(participants, props.pinned)
			local focused = participants[focus_index]
			local focused_id = participant_id(focused)
			local is_pinned = props.pinned == focused_id or props.pinned == focused.name
			local primary = build_tile(focused, {
				pinned = is_pinned,
				compact = false,
				spotlight = true,
				height = math.max(tile_height + 90, 260),
				width = nil,
				pin_msg = props.pin_msg,
				to = props.to,
			})
			local strip_tiles: { Element } = {}
			for index, person in participants do
				if index ~= focus_index then
					table.insert(strip_tiles, build_tile(person, {
						pinned = false,
						compact = true,
						spotlight = false,
						height = 104,
						width = 168,
						pin_msg = props.pin_msg,
						to = props.to,
					}))
				end
			end
			stage_body = ui.column {
				class = "call-stage-spotlight",
				grow = true,
				primary,
				#strip_tiles > 0 and ui.row {
					class = "call-stage-filmstrip",
					scroll = "x",
					shrink = false,
					table.unpack(strip_tiles),
				},
			}
		else
			local cols = grid_columns(count, props.columns)
			local rows: { Element } = {}
			local index = 1
			while index <= count do
				local row_tiles: { Element } = {}
				for offset = 0, cols - 1 do
					local person = participants[index + offset]
					if person == nil then
						break
					end
					local id = participant_id(person)
					local is_pinned = props.pinned == id or props.pinned == person.name
					table.insert(row_tiles, build_tile(person, {
						pinned = is_pinned,
						compact = false,
						spotlight = false,
						height = tile_height,
						width = nil,
						pin_msg = props.pin_msg,
						to = props.to,
					}))
				end
				table.insert(rows, ui.row {
					class = "call-stage-grid-row",
					grow = true,
					table.unpack(row_tiles),
				})
				index += cols
			end
			stage_body = ui.column {
				class = "call-stage-grid",
				grow = true,
				table.unpack(rows),
			}
		end

		local dock_primary: { Child } = {}
		local dock_secondary: { Child } = {}

		local function dock_btn(
			target: { Child },
			icon: string,
			tooltip: string,
			state_class: string?,
			msg: any,
			badge: any
		)
			local cls: any = if state_class then { "call-stage-ctrl", state_class } else "call-stage-ctrl"
			table.insert(target, ui.row {
				class = cls,
				hug = true,
				shrink = false,
				height = 34,
				align = "center",
				justify = "center",
				tooltip = tooltip,
				msg = msg,
				to = props.to,
				ui.icon { name = icon :: any, size = "normal" },
				badge ~= nil and ui.row {
					class = "call-stage-ctrl-badge",
					hug = true,
					align = "center",
					ui.text { tostring(badge), size = "small" },
				},
			})
		end

		if props.mute_msg ~= nil or props.muted ~= nil then
			local muted = props.muted == true
			dock_btn(
				dock_primary,
				"mic",
				if muted then "Unmute microphone" else "Mute microphone",
				if muted then "call-stage-ctrl-danger" else nil,
				props.mute_msg,
				nil
			)
		end
		if props.camera_msg ~= nil or props.camera_on ~= nil then
			local on = props.camera_on == true
			dock_btn(
				dock_primary,
				if on then "eye" else "eye-off",
				if on then "Turn off camera" else "Turn on camera",
				if on then "call-stage-ctrl-active" else nil,
				props.camera_msg,
				nil
			)
		end
		if props.share_msg ~= nil or props.sharing ~= nil then
			local sharing = props.sharing == true
			dock_btn(
				dock_primary,
				"monitor",
				if sharing then "Stop sharing screen" else "Share screen",
				if sharing then "call-stage-ctrl-live" else nil,
				props.share_msg,
				nil
			)
		end
		if props.hand_msg ~= nil or props.hand_raised ~= nil then
			local raised = props.hand_raised == true
			dock_btn(
				dock_primary,
				"arrow-up",
				if raised then "Lower hand" else "Raise hand",
				if raised then "call-stage-ctrl-warn" else nil,
				props.hand_msg,
				nil
			)
		end
		if props.reaction_msg ~= nil then
			dock_btn(dock_primary, "smile-plus", "Send reaction", nil, props.reaction_msg, nil)
		end

		if props.chat_msg ~= nil or props.chat_open ~= nil then
			dock_btn(
				dock_secondary,
				"message-square",
				if props.chat_open then "Hide chat" else "Show chat",
				if props.chat_open then "call-stage-ctrl-active" else nil,
				props.chat_msg,
				props.chat_badge
			)
		end
		if props.participants_msg ~= nil or props.participants_open ~= nil then
			dock_btn(
				dock_secondary,
				"users",
				if props.participants_open then "Hide participants" else "Show participants",
				if props.participants_open then "call-stage-ctrl-active" else nil,
				props.participants_msg,
				nil
			)
		end
		if props.settings_msg ~= nil then
			dock_btn(dock_secondary, "sliders-horizontal", "Call settings", nil, props.settings_msg, nil)
		end

		local dock_items: { Child } = {}
		for _, item in dock_primary do
			table.insert(dock_items, item)
		end
		if #dock_primary > 0 and #dock_secondary > 0 then
			table.insert(dock_items, ui.row { class = "call-stage-sep", width = 1, height = 22, shrink = false })
		end
		for _, item in dock_secondary do
			table.insert(dock_items, item)
		end
		if props.leave_msg ~= nil then
			if #dock_items > 0 then
				table.insert(dock_items, ui.row { class = "call-stage-sep", width = 1, height = 22, shrink = false })
			end
			table.insert(dock_items, ui.row {
				class = "call-stage-leave",
				hug = true,
				shrink = false,
				height = 34,
				align = "center",
				justify = "center",
				tooltip = "Leave call",
				msg = props.leave_msg,
				to = props.to,
				ui.icon { name = "log-out", size = "small" },
				ui.text { props.leave_label or "Leave", class = "call-stage-leave-label" },
			})
		end

		local dock: Child = false
		if #dock_items > 0 then
			dock = ui.row {
				class = "call-stage-dock-wrap",
				justify = "center",
				align = "center",
				shrink = false,
				ui.row {
					class = "call-stage-dock",
					align = "center",
					justify = "center",
					wrap = true,
					table.unpack(dock_items),
				},
			}
		end

		return ui.column {
			class = "call-stage",
			grow = true,
			header,
			ui.row {
				class = "call-stage-workspace",
				grow = true,
				ui.column {
					class = "call-stage-main",
					grow = true,
					stage_body,
					dock,
				},
				props.side_panel ~= nil and ui.column {
					class = "call-stage-side",
					width = 240,
					shrink = false,
					props.side_panel,
				},
			},
		}
	end,
}
