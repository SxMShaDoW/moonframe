-- A bottom-left current-user account strip (Discord/Slack style): avatar with
-- overlaid `presence-dot`, display name and custom status or @handle (clickable
-- to open a `status-editor`), and quick icon buttons for mute, deafen, settings,
-- and any custom `actions`.

local avatar = use "avatar"
local icon_button = use "icon-button"
local presence_dot = use "presence-dot"

type Props = {
	name: string,
	handle: string?,
	src: string?,
	avatar_color: string?,
	avatar_shape: string?,
	status: string?,
	emoji: string?,
	status_text: string?,
	status_active: boolean?,
	status_msg: any,
	status_tooltip: string?,
	msg: any,
	muted: boolean?,
	mute_msg: any,
	deafened: boolean?,
	deafen_msg: any,
	settings_msg: any,
	actions: { any }?,
	ring_color: string?,
	width: number?,
	grow: boolean?,
	to: string?,
}

local STATUS_LABELS: { [string]: string } = {
	online = "Online",
	away = "Away",
	idle = "Idle",
	dnd = "Do Not Disturb",
	offline = "Offline",
	invisible = "Invisible",
	["in-call"] = "In a call",
	presenting = "Presenting",
}

return component {
	title = "Self Dock",
	category = "Navigation",
	icon = "circle-user",
	description = "A bottom-left current-user account strip: avatar + presence-dot, clickable name and status/handle, plus quick mic mute, headphones deafen, settings and custom icon buttons.",
	when = "Pin to the bottom of a chat workspace sidebar to show the signed-in user's presence and audio/settings controls. Pair the identity click with a `status-editor` in a `ui.popover`.",
	props = {
		["name"] = "current user's display name",
		["handle"] = "optional @handle shown when no custom status text is set",
		["src"] = "avatar image path",
		["avatar_color"] = "explicit avatar background colour",
		["avatar_shape"] = "\"circle\" (default) or \"square\"",
		["status"] = "presence-dot status (default \"online\")",
		["emoji"] = "custom status emoji",
		["status_text"] = "custom status text shown under the name",
		["status_active"] = "highlight the identity button (e.g. while `status-editor` is open)",
		["status_msg"] = "message sent when clicking the avatar/name area to open status settings",
		["status_tooltip"] = "tooltip for the identity area (default \"Set status\")",
		["msg"] = "alias for `status_msg`",
		["muted"] = "true shows the microphone button muted in danger tone",
		["mute_msg"] = "message sent when clicking the microphone button; omit to hide",
		["deafened"] = "true shows the headphones button deafened in danger tone",
		["deafen_msg"] = "message sent when clicking the headphones button; omit to hide",
		["settings_msg"] = "message sent when clicking the settings button; omit to hide",
		["actions"] = "extra trailing elements (icon buttons or custom controls)",
		["ring_color"] = "cutout ring colour for the presence dot (default \"sidebar\")",
		["width"] = "strip width in pixels (fills parent when unset or `grow = true`)",
		["grow"] = "fill the parent's width",
		["to"] = "mod to send messages to, if not the drawing one",
	},
	styles = {
		[".self-dock"] = {
			background = "sidebar",
			border = "top",
			border_color = "border",
			padding = { 6, 8 },
			gap = 6,
		},
		[".self-dock-identity"] = {
			padding = { 4, 6 },
			radius = 8,
			gap = 8,
		},
		[".self-dock-identity:hover"] = {
			background = "list-hover",
		},
		[".self-dock-identity:selected"] = {
			background = "accent/12",
		},
		[".self-dock-name"] = {
			weight = "semibold",
			size = "small",
		},
		[".self-dock-subtext"] = {
			size = "small",
			color = "muted-foreground",
		},
		[".self-dock-emoji"] = {
			size = "small",
		},
		[".self-dock-controls"] = {
			gap = 2,
		},
	},
	example = {
		name = "Alex Rivera",
		handle = "@arivera",
		status = "online",
		emoji = "🎧",
		status_text = "Focus mode",
		status_msg = "open-status",
		muted = false,
		mute_msg = "toggle-mute",
		deafened = false,
		deafen_msg = "toggle-deafen",
		settings_msg = "open-settings",
		width = 260,
	},
	usage = [[local self_dock = use "self-dock"

self_dock {
	name = state.me.name, handle = state.me.handle,
	status = state.me.status, emoji = state.me.emoji, status_text = state.me.status_text,
	status_active = state.status_open, status_msg = "toggle-status",
	muted = state.muted, mute_msg = "toggle-mute",
	deafened = state.deafened, deafen_msg = "toggle-deafen",
	settings_msg = "open-settings",
}]],

	build = function(props: Props)
		local status = props.status or "online"
		local ring_color = props.ring_color or "sidebar"
		local identity_msg = if props.status_msg ~= nil then props.status_msg else props.msg
		local subtext = if props.status_text ~= nil and props.status_text ~= ""
			then props.status_text
			elseif props.handle ~= nil and props.handle ~= "" then props.handle
			else STATUS_LABELS[status] or "Online"

		local avatar_box = ui.row {
			hug = true,
			shrink = false,
			align = "center",
			justify = "center",
			avatar {
				name = props.name,
				src = props.src,
				color = props.avatar_color,
				size = "large",
				shape = props.avatar_shape or "circle",
				letters = 2,
			},
			ui.row {
				hug = true,
				shrink = false,
				float = { right = -2, bottom = -2 },
				presence_dot {
					status = status,
					size = "small",
					ring = true,
					ring_color = ring_color,
				},
			},
		}

		local controls: { Element } = {}
		if props.mute_msg ~= nil then
			local muted = props.muted == true
			table.insert(controls, icon_button {
				icon = "mic",
				size = "small",
				active = muted,
				tone = if muted then "danger" else nil,
				tooltip = if muted then "Unmute" else "Mute",
				msg = props.mute_msg,
				to = props.to,
			})
		end
		if props.deafen_msg ~= nil then
			local deafened = props.deafened == true
			table.insert(controls, icon_button {
				icon = "headphones",
				size = "small",
				active = deafened,
				tone = if deafened then "danger" else nil,
				tooltip = if deafened then "Undeafen" else "Deafen",
				msg = props.deafen_msg,
				to = props.to,
			})
		end
		if props.settings_msg ~= nil then
			table.insert(controls, icon_button {
				icon = "settings",
				size = "small",
				tooltip = "User settings",
				msg = props.settings_msg,
				to = props.to,
			})
		end
		for _, extra in props.actions or {} do
			table.insert(controls, extra)
		end

		return ui.row {
			class = "self-dock",
			align = "center",
			width = if props.grow then nil else props.width,
			grow = props.grow,
			shrink = false,
			ui.row {
				class = "self-dock-identity",
				grow = true,
				align = "center",
				selected = props.status_active == true,
				msg = identity_msg,
				to = props.to,
				tooltip = props.status_tooltip or "Set status",
				avatar_box,
				ui.column {
					grow = true,
					gap = "none",
					ui.text { props.name, class = "self-dock-name", truncate = true },
					ui.row {
						gap = "small",
						align = "center",
						props.emoji ~= nil and props.emoji ~= "" and ui.text { props.emoji, class = "self-dock-emoji" },
						ui.text { subtext, class = "self-dock-subtext", truncate = true },
					},
				},
			},
			#controls > 0 and ui.row {
				class = "self-dock-controls",
				align = "center",
				shrink = false,
				table.unpack(controls),
			},
		}
	end,
}
