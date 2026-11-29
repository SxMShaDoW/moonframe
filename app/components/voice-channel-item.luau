-- A Discord/Slack-style sidebar voice channel row with its nested list of
-- connected participants. Active speakers get a green ring around their mini
-- avatar; muted, deafened, streaming ("LIVE") and video states sit on the right.

local avatar = use "avatar"
local icon_button = use "icon-button"

type Participant = {
	id: string?,
	name: string,
	src: string?,
	color: string?,
	speaking: boolean?,
	muted: boolean?,
	deafened: boolean?,
	streaming: boolean?,
	video: boolean?,
	msg: any,
	tooltip: string?,
}

type Props = {
	name: string,
	icon: string?,
	connected: boolean?,
	selected: boolean?,
	locked: boolean?,
	capacity: number?,
	participants: { Participant }?,
	collapsed: boolean?,
	msg: any,
	invite_msg: any,
	settings_msg: any,
	participant_msg: any,
	actions: { any }?,
	to: string?,
	tooltip: string?,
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

local function participant_badges(person: Participant): { Element }
	local badges: { Element } = {}
	if person.streaming then
		table.insert(badges, ui.row {
			class = "vci-live",
			hug = true,
			shrink = false,
			align = "center",
			tooltip = "Streaming screen",
			ui.text { "LIVE", class = "vci-live-text" },
		})
	end
	if person.video then
		table.insert(badges, ui.row {
			class = { "vci-badge", "vci-badge-video" },
			hug = true,
			shrink = false,
			align = "center",
			justify = "center",
			tooltip = "Camera on",
			ui.icon { name = "eye", size = "small" },
		})
	end
	if person.muted then
		table.insert(badges, ui.row {
			class = { "vci-badge", "vci-badge-danger" },
			hug = true,
			shrink = false,
			align = "center",
			justify = "center",
			tooltip = "Muted",
			ui.icon { name = "mic", size = "small" },
		})
	end
	if person.deafened then
		table.insert(badges, ui.row {
			class = { "vci-badge", "vci-badge-danger" },
			hug = true,
			shrink = false,
			align = "center",
			justify = "center",
			tooltip = "Deafened",
			ui.icon { name = "bell-off", size = "small" },
		})
	end
	return badges
end

return component {
	title = "Voice Channel Item",
	category = "Navigation",
	icon = "headphones",
	description = "A sidebar voice channel row with connected highlight, capacity counter, quick actions, and a nested list of connected participants with speaking rings and state badges.",
	when = "Voice channels and huddles in a chat sidebar, showing who is connected right now, who is speaking, and who is muted, deafened, streaming or on camera. Pair with `huddle-bar` pinned at the bottom of the sidebar and `call-stage` for the main pane.",
	props = {
		["name"] = "channel name",
		["icon"] = "icon before the name (default \"headphones\")",
		["connected"] = "highlight the channel as the one the user is currently connected to",
		["selected"] = "highlight the channel as selected",
		["locked"] = "show a small lock icon beside the channel name",
		["capacity"] = "optional max user capacity, rendered as \"3 / 10\"",
		["participants"] = "list of { id?, name, src?, color?, speaking?, muted?, deafened?, streaming?, video?, msg?, tooltip? }",
		["collapsed"] = "hide the nested participant rows",
		["msg"] = "message sent when clicking the channel row (e.g. join or select)",
		["invite_msg"] = "message sent by the quick invite icon button (omitted when unset)",
		["settings_msg"] = "message sent by the quick settings icon button (omitted when unset)",
		["participant_msg"] = "message sent when a participant row without its own `msg` is clicked, with `participant` added",
		["actions"] = "extra action elements placed on the right of the channel row",
		["to"] = "mod to send messages to, if not the drawing one",
		["tooltip"] = "tooltip for the channel row",
	},
	styles = {
		[".vci"] = { gap = 2 },
		[".vci-row"] = { padding = { 5, 8 }, radius = 8, gap = 6 },
		[".vci-row:hover"] = { background = "list-hover" },
		[".vci-row-connected"] = { background = "success/12" },
		[".vci-row-connected:hover"] = { background = "success/18" },
		[".vci-row-selected"] = { background = "accent/14" },
		[".vci-row-selected:hover"] = { background = "accent/20" },
		[".vci-main"] = { gap = 7 },
		[".vci-icon"] = { color = "muted-foreground" },
		[".vci-icon-connected"] = { color = "success" },
		[".vci-icon-selected"] = { color = "accent" },
		[".vci-name"] = { color = "foreground" },
		[".vci-name-active"] = { weight = "medium" },
		[".vci-lock"] = { color = "muted-foreground/75", size = "small" },
		[".vci-capacity"] = {
			padding = { 1, 5 },
			radius = 999,
			background = "muted-foreground/12",
			color = "muted-foreground",
			font = "mono",
			size = "small",
		},
		[".vci-capacity-full"] = { background = "warning/16", color = "warning" },
		[".vci-actions"] = { gap = 2 },
		[".vci-participants"] = {
			margin = { left = 18 },
			padding = { left = 10, top = 2, bottom = 2 },
			border = "left",
			border_color = "border",
			gap = 2,
		},
		[".vci-participant"] = { padding = { 3, 6 }, radius = 6, gap = 7 },
		[".vci-participant:hover"] = { background = "list-hover" },
		[".vci-ring"] = {
			padding = 2,
			radius = 999,
			border = "all",
			border_color = "background/0",
		},
		[".vci-ring-speaking"] = {
			border_color = "success",
			background = "success/18",
		},
		[".vci-member-name"] = { size = "small", color = "foreground" },
		[".vci-member-speaking"] = { weight = "medium", color = "foreground" },
		[".vci-member-muted"] = { color = "muted-foreground" },
		[".vci-badges"] = { gap = 4 },
		[".vci-live"] = {
			padding = { 1, 5 },
			radius = 999,
			background = "danger",
			color = "#ffffff",
		},
		[".vci-live-text"] = { size = "small", weight = "bold", color = "#ffffff" },
		[".vci-badge"] = {
			padding = { 2, 4 },
			radius = 5,
			background = "muted-foreground/12",
			color = "muted-foreground",
		},
		[".vci-badge-video"] = { background = "accent/15", color = "accent" },
		[".vci-badge-danger"] = { background = "danger/14", color = "danger" },
	},
	example = {
		name = "Design Critique",
		connected = true,
		capacity = 10,
		msg = "join-design",
		invite_msg = "invite-design",
		settings_msg = "settings-design",
		participants = {
			{ name = "Maya Lin", speaking = true, streaming = true },
			{ name = "Noah Brooks", video = true },
			{ name = "Priya Patel", muted = true, deafened = true },
		},
	},
	usage = [[local voice_channel = use "voice-channel-item"

voice_channel {
	name = "Design Critique",
	connected = state.channel == "design",
	capacity = 10,
	msg = { join = "design" },
	invite_msg = { invite = "design" },
	settings_msg = { settings = "design" },
	participants = {
		{ name = "Maya Lin", speaking = true, streaming = true },
		{ name = "Noah Brooks", video = true },
		{ name = "Priya Patel", muted = true },
	},
}]],

	build = function(props: Props)
		local participants = props.participants or {}
		local count = #participants
		local connected = props.connected == true
		local selected = props.selected == true

		local row_classes: { string } = { "vci-row" }
		local icon_classes: { string } = { "vci-icon" }
		local name_classes: { string } = { "vci-name" }
		if connected then
			table.insert(row_classes, "vci-row-connected")
			table.insert(icon_classes, "vci-icon-connected")
			table.insert(name_classes, "vci-name-active")
		elseif selected then
			table.insert(row_classes, "vci-row-selected")
			table.insert(icon_classes, "vci-icon-selected")
			table.insert(name_classes, "vci-name-active")
		end

		local full = props.capacity ~= nil and count >= props.capacity
		local capacity_badge: Child = false
		if props.capacity ~= nil then
			capacity_badge = ui.row {
				class = if full then { "vci-capacity", "vci-capacity-full" } else "vci-capacity",
				hug = true,
				shrink = false,
				align = "center",
				tooltip = `{count} of {props.capacity} participants`,
				ui.text { `{count} / {props.capacity}`, size = "small" },
			}
		end

		local action_items: { Child } = {}
		if props.invite_msg ~= nil then
			table.insert(action_items, icon_button {
				icon = "user-plus",
				tooltip = "Invite to channel",
				msg = props.invite_msg,
				to = props.to,
				size = "small",
			})
		end
		if props.settings_msg ~= nil then
			table.insert(action_items, icon_button {
				icon = "settings",
				tooltip = "Channel settings",
				msg = props.settings_msg,
				to = props.to,
				size = "small",
			})
		end
		for _, extra in props.actions or {} do
			table.insert(action_items, extra)
		end

		local header = ui.row {
			class = row_classes,
			align = "center",
			selected = selected,
			ui.row {
				class = "vci-main",
				grow = true,
				align = "center",
				msg = props.msg,
				to = props.to,
				tooltip = props.tooltip or (if connected then `Connected to {props.name}` else `Join {props.name}`),
				ui.icon {
					name = (props.icon or "headphones") :: any,
					class = icon_classes,
					size = "normal",
				},
				ui.text { props.name, class = name_classes, truncate = true },
				props.locked and ui.icon { name = "lock", class = "vci-lock", tooltip = "Private channel" },
			},
			capacity_badge,
			#action_items > 0 and ui.row {
				class = "vci-actions",
				hug = true,
				shrink = false,
				align = "center",
				table.unpack(action_items),
			},
		}

		local nested: Child = false
		if not props.collapsed and count > 0 then
			local rows: { Element } = {}
			for index, person in participants do
				local ring_class = if person.speaking
					then { "vci-ring", "vci-ring-speaking" }
					else "vci-ring"
				local member_classes: { string } = { "vci-member-name" }
				if person.speaking then
					table.insert(member_classes, "vci-member-speaking")
				elseif person.deafened or person.muted then
					table.insert(member_classes, "vci-member-muted")
				end
				local badges = participant_badges(person)
				local click_msg = person.msg
				if click_msg == nil and props.participant_msg ~= nil then
					click_msg = with(props.participant_msg, { participant = person.id or person.name })
				end
				rows[index] = ui.row {
					class = "vci-participant",
					align = "center",
					msg = click_msg,
					to = props.to,
					tooltip = person.tooltip or person.name,
					ui.row {
						class = ring_class,
						hug = true,
						shrink = false,
						align = "center",
						justify = "center",
						avatar {
							name = person.name,
							src = person.src,
							color = person.color,
							size = "small",
							shape = "circle",
						},
					},
					ui.row {
						grow = true,
						align = "center",
						ui.text { person.name, class = member_classes, truncate = true },
					},
					#badges > 0 and ui.row {
						class = "vci-badges",
						hug = true,
						shrink = false,
						align = "center",
						table.unpack(badges),
					},
				}
			end
			nested = ui.column {
				class = "vci-participants",
				table.unpack(rows),
			}
		end

		return ui.column {
			class = "vci",
			shrink = false,
			header,
			nested,
		}
	end,
}
