-- A compact persistent mini-bar pinned at the bottom of a sidebar (Slack Huddle
-- or Discord Voice Connected dock): connection quality and latency, channel name
-- and elapsed duration, connected participants, and quick call controls.

local avatar = use "avatar"
local avatar_stack = use "avatar-stack"
local icon_button = use "icon-button"

type Participant = {
	id: string?,
	name: string,
	src: string?,
	color: string?,
	speaking: boolean?,
}

type Props = {
	channel: string,
	status: ("connected" | "reconnecting" | "connecting")?,
	status_label: string?,
	quality: ("good" | "fair" | "poor")?,
	latency: (number | string)?,
	latency_tooltip: string?,
	duration: string?,
	participants: { Participant }?,
	max_avatars: number?,
	muted: boolean?,
	deafened: boolean?,
	sharing: boolean?,
	video: boolean?,
	mute_msg: any,
	deafen_msg: any,
	share_msg: any,
	video_msg: any,
	expand_msg: any,
	leave_msg: any,
	channel_msg: any,
	actions: { any }?,
	to: string?,
}

local QUALITY_BARS: { [string]: { lit: number, class: string, label: string } } = {
	good = { lit = 3, class = "huddle-bar-sig-good", label = "Good connection" },
	fair = { lit = 2, class = "huddle-bar-sig-fair", label = "Fair connection" },
	poor = { lit = 1, class = "huddle-bar-sig-poor", label = "Poor connection" },
}

local function format_latency(latency: (number | string)?): string?
	if latency == nil then
		return nil
	end
	if type(latency) == "number" then
		return `{latency} ms`
	end
	return latency
end

local function signal_indicator(status: string, quality: string, tooltip: string): Element
	if status == "reconnecting" or status == "connecting" then
		return ui.row {
			hug = true,
			shrink = false,
			align = "center",
			tooltip = tooltip,
			ui.icon {
				name = if status == "reconnecting" then "wifi-off" else "loader-circle",
				spin = status == "connecting",
				class = "huddle-bar-status-warn-icon",
				size = "small",
			},
		}
	end
	local spec = QUALITY_BARS[quality] or QUALITY_BARS.good
	local heights = { 5, 8, 11 }
	local bars: { Element } = {}
	for index, height in heights do
		local active = index <= spec.lit
		bars[index] = ui.row {
			class = if active then { "huddle-bar-sig", spec.class } else "huddle-bar-sig",
			width = 3,
			height = height,
			shrink = false,
		}
	end
	return ui.row {
		class = "huddle-bar-signal",
		hug = true,
		shrink = false,
		align = "end",
		tooltip = tooltip,
		table.unpack(bars),
	}
end

local function participant_strip(participants: { Participant }, most: number): Child
	if #participants == 0 then
		return false
	end
	local has_speaking_state = false
	for _, person in participants do
		if person.speaking ~= nil then
			has_speaking_state = true
			break
		end
	end
	if not has_speaking_state then
		return avatar_stack {
			people = participants,
			most = most,
			size = "small",
		}
	end
	local shown: { Element } = {}
	for index, person in participants do
		if index > most then
			break
		end
		table.insert(shown, ui.row {
			class = if person.speaking
				then { "huddle-bar-avatar-ring", "huddle-bar-avatar-speaking" }
				else "huddle-bar-avatar-ring",
			hug = true,
			shrink = false,
			align = "center",
			justify = "center",
			tooltip = if person.speaking then `{person.name} (speaking)` else person.name,
			avatar {
				name = person.name,
				src = person.src,
				color = person.color,
				size = "small",
				shape = "circle",
			},
		})
	end
	local overflow = #participants - most
	if overflow > 0 then
		table.insert(shown, ui.text { `+{overflow}`, class = "huddle-bar-overflow" })
	end
	return ui.row {
		class = "huddle-bar-avatars",
		hug = true,
		shrink = false,
		align = "center",
		table.unpack(shown),
	}
end

return component {
	title = "Huddle Bar",
	category = "Controls",
	icon = "wifi",
	description = "A compact persistent voice/huddle dock for a sidebar footer: signal quality with latency tooltip, channel name and elapsed timer, connected avatars, and mute/deafen/share/expand/leave controls.",
	when = "Pinned at the bottom of a chat sidebar while the user is in a voice channel or huddle so they can monitor connection quality and toggle audio, video, screen sharing or leave without leaving their current text channel. Pair with `voice-channel-item` and `call-stage`.",
	props = {
		["channel"] = "name of the active voice channel or huddle",
		["status"] = "\"connected\" (default), \"reconnecting\" or \"connecting\"",
		["status_label"] = "custom connection status text instead of \"Voice Connected\" / \"Reconnecting…\"",
		["quality"] = "signal quality: \"good\" (default), \"fair\" or \"poor\"",
		["latency"] = "latency shown in the signal tooltip (number in ms or text such as \"24 ms\")",
		["latency_tooltip"] = "full custom tooltip for the connection status indicator",
		["duration"] = "elapsed call duration text (e.g. \"14:32\")",
		["participants"] = "list of { id?, name, src?, color?, speaking? } shown as mini speaking avatars or an `avatar-stack`",
		["max_avatars"] = "maximum avatars displayed (default 3)",
		["muted"] = "microphone is muted",
		["deafened"] = "audio output is deafened",
		["sharing"] = "screen share is active",
		["video"] = "camera is enabled",
		["mute_msg"] = "message sent by the Mute/Unmute button",
		["deafen_msg"] = "message sent by the Deafen/Undeafen button",
		["share_msg"] = "message sent by the Screen Share button",
		["video_msg"] = "message sent by the Video/Camera button",
		["expand_msg"] = "message sent by the Expand to Stage button",
		["leave_msg"] = "message sent by the red Leave/Disconnect button",
		["channel_msg"] = "message sent when clicking the channel name",
		["actions"] = "extra action elements added to the controls row",
		["to"] = "mod to send messages to, if not the drawing one",
	},
	styles = {
		[".huddle-bar"] = {
			background = "secondary",
			border = "all",
			border_color = "border",
			radius = 10,
			padding = { 8, 10 },
			gap = 7,
		},
		[".huddle-bar-connected"] = { border_color = "success/35" },
		[".huddle-bar-reconnecting"] = { border_color = "warning/45" },
		[".huddle-bar-top"] = { gap = 6 },
		[".huddle-bar-status"] = { gap = 6 },
		[".huddle-bar-status-connected"] = { size = "small", weight = "semibold", color = "success" },
		[".huddle-bar-status-warn"] = { size = "small", weight = "semibold", color = "warning" },
		[".huddle-bar-status-warn-icon"] = { color = "warning" },
		[".huddle-bar-signal"] = { gap = 2, padding = { 1, 0 } },
		[".huddle-bar-sig"] = { radius = 1, background = "muted-foreground/25" },
		[".huddle-bar-sig-good"] = { background = "success" },
		[".huddle-bar-sig-fair"] = { background = "warning" },
		[".huddle-bar-sig-poor"] = { background = "danger" },
		[".huddle-bar-top-actions"] = { gap = 4 },
		[".huddle-bar-leave"] = {
			radius = 6,
			background = "danger",
			color = "#ffffff",
		},
		[".huddle-bar-leave:hover"] = { background = "danger/85", color = "#ffffff" },
		[".huddle-bar-channel-row"] = { gap = 6 },
		[".huddle-bar-channel-link"] = { gap = 5, radius = 6, padding = { 1, 2 } },
		[".huddle-bar-channel-link:hover"] = { background = "list-hover" },
		[".huddle-bar-channel-icon"] = { color = "muted-foreground", size = "small" },
		[".huddle-bar-channel-name"] = { size = "small", weight = "medium", color = "foreground" },
		[".huddle-bar-duration"] = { size = "small", font = "mono", color = "muted-foreground" },
		[".huddle-bar-avatars"] = { gap = 3 },
		[".huddle-bar-avatar-ring"] = {
			padding = 1,
			radius = 999,
			border = "all",
			border_color = "background/0",
		},
		[".huddle-bar-avatar-speaking"] = {
			border_color = "success",
			background = "success/18",
		},
		[".huddle-bar-overflow"] = { size = "small", color = "muted-foreground" },
		[".huddle-bar-controls"] = {
			gap = 4,
			padding = { top = 5 },
			border = "top",
			border_color = "border",
		},
		[".huddle-bar-ctrl"] = {
			radius = 7,
			padding = { 5, 8 },
			background = "background",
			border = "all",
			border_color = "border",
			color = "foreground",
			gap = 4,
		},
		[".huddle-bar-ctrl:hover"] = { background = "list-hover" },
		[".huddle-bar-ctrl-active"] = {
			background = "accent/15",
			border_color = "accent/45",
			color = "accent",
		},
		[".huddle-bar-ctrl-live"] = {
			background = "success/15",
			border_color = "success/45",
			color = "success",
		},
		[".huddle-bar-ctrl-danger"] = {
			background = "danger/15",
			border_color = "danger/45",
			color = "danger",
		},
	},
	example = {
		channel = "Design Critique",
		status = "connected",
		quality = "good",
		latency = 24,
		duration = "14:32",
		participants = {
			{ name = "Maya Lin", speaking = true },
			{ name = "Noah Brooks", speaking = false },
			{ name = "Priya Patel", speaking = false },
			{ name = "Sam Rivera", speaking = false },
		},
		muted = false,
		deafened = false,
		sharing = true,
		video = false,
		mute_msg = "toggle-mute",
		deafen_msg = "toggle-deafen",
		share_msg = "toggle-share",
		video_msg = "toggle-video",
		expand_msg = "expand",
		leave_msg = "leave",
	},
	usage = [[local huddle_bar = use "huddle-bar"

huddle_bar {
	channel = "Design Critique",
	status = state.status,
	quality = state.quality,
	latency = 24,
	duration = "14:32",
	participants = state.participants,
	muted = state.muted,
	deafened = state.deafened,
	sharing = state.sharing,
	video = state.video,
	mute_msg = "mute",
	deafen_msg = "deafen",
	share_msg = "share",
	video_msg = "video",
	expand_msg = "expand",
	leave_msg = "leave",
}]],

	build = function(props: Props)
		local status = props.status or "connected"
		local quality = props.quality or "good"
		local quality_spec = QUALITY_BARS[quality] or QUALITY_BARS.good
		local latency_text = format_latency(props.latency)

		local status_text: string = if props.status_label ~= nil
			then props.status_label
			elseif status == "reconnecting" then "Reconnecting…"
			elseif status == "connecting" then "Connecting…"
			else "Voice Connected"

		local signal_tooltip: string = if props.latency_tooltip ~= nil
			then props.latency_tooltip
			elseif status == "reconnecting" then "Connection interrupted, reconnecting…"
			elseif status == "connecting" then "Connecting to voice server…"
			elseif latency_text then `{quality_spec.label} · {latency_text}`
			else quality_spec.label

		local root_classes = if status == "connected"
			then { "huddle-bar", "huddle-bar-connected" }
			else { "huddle-bar", "huddle-bar-reconnecting" }
		local status_class = if status == "connected"
			then "huddle-bar-status-connected"
			else "huddle-bar-status-warn"

		local controls: { Child } = {}
		local function control_btn(icon: string, tooltip: string, state_class: string?, msg: any)
			local cls: any = if state_class then { "huddle-bar-ctrl", state_class } else "huddle-bar-ctrl"
			table.insert(controls, ui.row {
				class = cls,
				grow = true,
				align = "center",
				justify = "center",
				tooltip = tooltip,
				msg = msg,
				to = props.to,
				ui.icon { name = icon :: any, size = "small" },
			})
		end

		if props.mute_msg ~= nil or props.muted ~= nil then
			local muted = props.muted == true
			control_btn(
				"mic",
				if muted then "Unmute microphone" else "Mute microphone",
				if muted then "huddle-bar-ctrl-danger" else nil,
				props.mute_msg
			)
		end
		if props.deafen_msg ~= nil or props.deafened ~= nil then
			local deafened = props.deafened == true
			control_btn(
				if deafened then "bell-off" else "headphones",
				if deafened then "Undeafen audio" else "Deafen audio",
				if deafened then "huddle-bar-ctrl-danger" else nil,
				props.deafen_msg
			)
		end
		if props.share_msg ~= nil or props.sharing ~= nil then
			local sharing = props.sharing == true
			control_btn(
				"monitor",
				if sharing then "Stop screen share" else "Share screen",
				if sharing then "huddle-bar-ctrl-live" else nil,
				props.share_msg
			)
		end
		if props.video_msg ~= nil or props.video ~= nil then
			local video = props.video == true
			control_btn(
				if video then "eye" else "eye-off",
				if video then "Turn off camera" else "Turn on camera",
				if video then "huddle-bar-ctrl-active" else nil,
				props.video_msg
			)
		end
		for _, extra in props.actions or {} do
			table.insert(controls, extra)
		end

		local participants = props.participants or {}

		return ui.column {
			class = root_classes,
			shrink = false,
			ui.row {
				class = "huddle-bar-top",
				align = "center",
				ui.row {
					class = "huddle-bar-status",
					grow = true,
					align = "center",
					tooltip = signal_tooltip,
					signal_indicator(status, quality, signal_tooltip),
					ui.text { status_text, class = status_class, truncate = true },
				},
				ui.row {
					class = "huddle-bar-top-actions",
					hug = true,
					shrink = false,
					align = "center",
					props.expand_msg ~= nil and icon_button {
						icon = "maximize-2",
						tooltip = "Expand to full stage",
						msg = props.expand_msg,
						to = props.to,
						size = "small",
					},
					props.leave_msg ~= nil and ui.row {
						class = "huddle-bar-leave",
						width = 26,
						height = 26,
						shrink = false,
						align = "center",
						justify = "center",
						tooltip = "Disconnect",
						msg = props.leave_msg,
						to = props.to,
						ui.icon { name = "log-out", size = "small" },
					},
				},
			},
			ui.row {
				class = "huddle-bar-channel-row",
				align = "center",
				ui.row {
					class = "huddle-bar-channel-link",
					grow = true,
					align = "center",
					msg = props.channel_msg,
					to = props.to,
					tooltip = props.channel,
					ui.icon { name = "headphones", class = "huddle-bar-channel-icon" },
					ui.text { props.channel, class = "huddle-bar-channel-name", truncate = true },
					props.duration ~= nil and ui.text { props.duration, class = "huddle-bar-duration" },
				},
				participant_strip(participants, props.max_avatars or 3),
			},
			#controls > 0 and ui.row {
				class = "huddle-bar-controls",
				align = "center",
				table.unpack(controls),
			},
		}
	end,
}
