-- A rich user profile card suitable for both a `ui.popover` (on avatar/name
-- click) and a right-hand inspector: optional banner header, large avatar with
-- `presence-dot`, display name, @handle, pronouns, title/department, custom
-- status pill, local time, coloured role chips, primary/secondary actions, and
-- an optional Discord-style quick-message `ui.input`.

local avatar = use "avatar"
local presence_dot = use "presence-dot"

type Role = string | { label: string, color: string? }

type Props = {
	name: string,
	handle: string?,
	pronouns: string?,
	title: string?,
	department: string?,
	bio: string?,
	src: string?,
	avatar_color: string?,
	color: string?,
	badge: string?,
	badge_tone: string?,
	status: string?,
	status_emoji: string?,
	status_text: string?,
	local_time: string?,
	location: string?,
	email: string?,
	banner: boolean?,
	banner_color: string?,
	banner_src: string?,
	banner_height: number?,
	roles: { Role }?,
	actions: { any }?,
	message_msg: any,
	call_msg: any,
	profile_msg: any,
	quick_message: boolean?,
	input_id: string?,
	input_value: string?,
	input_placeholder: string?,
	input_change: any,
	input_submit: any,
	bordered: boolean?,
	width: number?,
	grow: boolean?,
	to: string?,
}

local function role_chip(role: Role): Element
	if type(role) == "string" then
		return ui.row {
			class = "profile-card-role",
			hug = true,
			shrink = false,
			align = "center",
			ui.row { class = "profile-card-role-dot", width = 7, height = 7, shrink = false },
			ui.text { role, class = "profile-card-role-label" },
		}
	end
	local color = role.color
	return ui.row {
		class = "profile-card-role",
		hug = true,
		shrink = false,
		align = "center",
		style = if color then { border_color = color .. "/40", background = color .. "/12" } else nil,
		ui.row {
			class = "profile-card-role-dot",
			width = 7,
			height = 7,
			shrink = false,
			style = if color then { background = color } else nil,
		},
		ui.text { role.label, class = "profile-card-role-label" },
	}
end

local function meta_line(icon_name: IconName, text: string): Element
	return ui.row {
		class = "profile-card-meta-row",
		align = "center",
		ui.icon { name = icon_name, class = "profile-card-meta-icon", size = "small" },
		ui.text { text, class = "profile-card-meta-text", truncate = true },
	}
end

local EXAMPLE_ROLES: { any } = {
	{ label = "Core Maintainer", color = "#8b7cf6" },
	{ label = "Design Systems", color = "#22a99a" },
	{ label = "On-call", color = "#e3814f" },
}

return component {
	title = "Profile Card",
	category = "Data",
	icon = "circle-user",
	description = "A rich user profile card for popovers and right-hand inspectors: banner, large avatar with presence-dot, identity, title/department, custom status pill, local time, coloured role chips, actions and optional quick-message input.",
	when = "Inspect a person on avatar/name click inside a `ui.popover` (with `class = \"profile-card-popover\"` and `bordered = false`) or in a right-hand detail inspector. Use `member-row` for list items and `self-dock` for the current user's footer bar.",
	props = {
		["name"] = "display name",
		["handle"] = "user handle (e.g. \"@maya\")",
		["pronouns"] = "optional pronouns (e.g. \"she/her\")",
		["title"] = "job title or role subtitle",
		["department"] = "department or team, joined after `title` with a middot",
		["bio"] = "optional short bio paragraph",
		["src"] = "avatar image path",
		["avatar_color"] = "explicit avatar background colour",
		["color"] = "optional Discord-style colour for the display name",
		["badge"] = "optional badge beside the name (e.g. \"Staff\", \"BOT\")",
		["badge_tone"] = "badge tone (default \"accent\")",
		["status"] = "presence-dot status (online | away | idle | dnd | offline | invisible | in-call | presenting)",
		["status_emoji"] = "custom status emoji",
		["status_text"] = "custom status message shown in a pill",
		["local_time"] = "local time string (e.g. \"10:42 AM local time\")",
		["location"] = "optional location string (e.g. \"San Francisco, CA\")",
		["email"] = "optional email string",
		["banner"] = "show the top banner header (default true)",
		["banner_color"] = "solid colour for the banner (defaults to a soft accent tint)",
		["banner_src"] = "image file path for the banner header",
		["banner_height"] = "banner height in pixels (default 68)",
		["roles"] = "role pills: strings or `{ label, color? }`",
		["actions"] = "custom action elements replacing the default Message / Call / View profile buttons",
		["message_msg"] = "message sent by the primary \"Message\" button",
		["call_msg"] = "message sent by the secondary \"Call\" button",
		["profile_msg"] = "message sent by the \"View profile\" button",
		["quick_message"] = "show a Discord-style quick-message `ui.input` at the bottom",
		["input_id"] = "id for the quick-message input (default \"profile-quick-msg\")",
		["input_value"] = "controlled value of the quick-message input",
		["input_placeholder"] = "placeholder for the quick-message input (defaults to \"Message @handle\")",
		["input_change"] = "message sent when typing in the quick-message input",
		["input_submit"] = "message sent on Enter in the quick-message input",
		["bordered"] = "draw a card border and radius (default true; pass false inside a `ui.popover`)",
		["width"] = "card width in pixels (default 300 when `grow` is unset)",
		["grow"] = "fill its container's width (useful in an inspector pane)",
		["to"] = "mod to send messages to, if not the drawing one",
	},
	styles = {
		[".profile-card"] = {
			background = "card",
			radius = 12,
			clip = true,
			gap = 0,
		},
		[".profile-card-bordered"] = {
			border = "all",
			border_color = "border",
		},
		[".profile-card-popover"] = {
			padding = 0,
			radius = 12,
			clip = true,
		},
		[".profile-card-banner"] = {
			background = "accent/25",
			radius = { 12, 12, 0, 0 },
			clip = true,
		},
		[".profile-card-body"] = {
			padding = { 12, 16, 16, 16 },
			gap = 12,
		},
		[".profile-card-avatar-ring"] = {
			background = "card",
			padding = 4,
			radius = 999,
		},
		[".profile-card-name"] = {
			size = "large",
			weight = "semibold",
		},
		[".profile-card-handle"] = {
			size = "small",
			color = "muted-foreground",
		},
		[".profile-card-pronouns"] = {
			size = "small",
			color = "muted-foreground",
			background = "muted-foreground/10",
			padding = { 1, 6 },
			radius = 999,
		},
		[".profile-card-subtitle"] = {
			size = "small",
			color = "muted-foreground",
		},
		[".profile-card-bio"] = {
			size = "small",
			color = "foreground",
		},
		[".profile-card-section-label"] = {
			size = "small",
			weight = "semibold",
			color = "muted-foreground",
		},
		[".profile-card-meta-row"] = {
			gap = 6,
		},
		[".profile-card-meta-icon"] = {
			color = "muted-foreground",
		},
		[".profile-card-meta-text"] = {
			size = "small",
			color = "muted-foreground",
		},
		[".profile-card-role"] = {
			background = "muted-foreground/10",
			border = "all",
			border_color = "border",
			radius = 999,
			padding = { 2, 8 },
			gap = 5,
		},
		[".profile-card-role-dot"] = {
			background = "accent",
			radius = 999,
		},
		[".profile-card-role-label"] = {
			size = "small",
			weight = "medium",
		},
		[".profile-card-footer"] = {
			padding = { 10, 16, 14, 16 },
			border = "top",
			border_color = "border",
			gap = 8,
		},
	},
	example = {
		name = "Maya Lin",
		handle = "@maya",
		pronouns = "she/her",
		title = "Staff Designer",
		department = "Platform",
		status = "online",
		status_emoji = "🎧",
		status_text = "Heads down on presence components",
		local_time = "10:42 AM local time",
		banner_color = "#6366f1",
		roles = EXAMPLE_ROLES,
		message_msg = "message",
		call_msg = "call",
		profile_msg = "profile",
		quick_message = true,
	},
	usage = [[local profile_card = use "profile-card"

profile_card {
	name = "Maya Lin", handle = "@maya", pronouns = "she/her",
	title = "Staff Designer", department = "Platform",
	status = "online", status_emoji = "🎧", status_text = "Focus time",
	local_time = "10:42 AM local time",
	roles = { { label = "Admin", color = "#8b7cf6" }, "Design" },
	message_msg = { dm = "maya" }, call_msg = { call = "maya" },
	profile_msg = { inspect = "maya" },
	quick_message = true, input_value = state.draft,
	input_change = "draft", input_submit = "send-quick",
}]],

	build = function(props: Props)
		local show_banner = props.banner ~= false
		local banner_height = props.banner_height or 68
		local classes = { "profile-card" }
		if props.bordered ~= false then
			table.insert(classes, "profile-card-bordered")
		end

		local card_width = if props.grow then props.width else props.width or 300
		local banner: Element | false = false
		if show_banner then
			banner = ui.column {
				class = "profile-card-banner",
				height = banner_height,
				float = { top = 0, left = 0, right = 0 },
				style = if props.banner_color then { background = props.banner_color } else nil,
				props.banner_src ~= nil and ui.image {
					src = props.banner_src,
					width = card_width,
					height = banner_height,
					fit = "cover",
				},
			}
		end

		local avatar_block = ui.row {
			class = "profile-card-avatar-ring",
			hug = true,
			shrink = false,
			align = "center",
			justify = "center",
			avatar {
				name = props.name,
				src = props.src,
				color = props.avatar_color,
				size = "xlarge",
				shape = "circle",
				letters = 2,
			},
			props.status ~= nil and ui.row {
				hug = true,
				shrink = false,
				float = { right = 0, bottom = 0 },
				presence_dot {
					status = props.status,
					size = "large",
					ring = true,
					ring_color = "card",
				},
			},
		}

		local role_title = if props.title and props.department
			then `{props.title} · {props.department}`
			else props.title or props.department

		local has_custom_status = (props.status_emoji ~= nil and props.status_emoji ~= "")
			or (props.status_text ~= nil and props.status_text ~= "")

		local meta_items: { Element } = {}
		if props.local_time ~= nil and props.local_time ~= "" then
			table.insert(meta_items, meta_line("clock", props.local_time))
		end
		if props.location ~= nil and props.location ~= "" then
			table.insert(meta_items, meta_line("globe", props.location))
		end
		if props.email ~= nil and props.email ~= "" then
			table.insert(meta_items, meta_line("mail", props.email))
		end

		local role_chips: { Element } = {}
		for _, role in props.roles or {} do
			table.insert(role_chips, role_chip(role))
		end

		local action_row: Element | false = false
		if props.actions ~= nil and #props.actions > 0 then
			action_row = ui.row { gap = "small", align = "center", wrap = true, table.unpack(props.actions) }
		else
			local buttons: { Element } = {}
			if props.message_msg ~= nil then
				table.insert(buttons, ui.button {
					"Message",
					icon = "message-square",
					variant = "primary",
					small = true,
					msg = props.message_msg,
					to = props.to,
				})
			end
			if props.call_msg ~= nil then
				table.insert(buttons, ui.button {
					"Call",
					icon = "headphones",
					variant = "outline",
					small = true,
					msg = props.call_msg,
					to = props.to,
				})
			end
			if props.profile_msg ~= nil then
				table.insert(buttons, ui.button {
					"View profile",
					icon = "user",
					variant = "ghost",
					small = true,
					msg = props.profile_msg,
					to = props.to,
				})
			end
			if #buttons > 0 then
				action_row = ui.row { gap = "small", align = "center", wrap = true, table.unpack(buttons) }
			end
		end

		local show_quick = props.quick_message == true
			or props.input_change ~= nil
			or props.input_submit ~= nil
		local quick_placeholder = props.input_placeholder
			or (if props.handle then `Message {props.handle}` else `Message {props.name}`)

		return ui.column {
			class = classes,
			width = if props.grow then nil else props.width or 300,
			grow = props.grow,
			banner,
			ui.column {
				class = "profile-card-body",
				style = if show_banner then { padding = { top = math.max(12, banner_height - 26), right = 16, bottom = 14, left = 16 } } else nil,
				ui.row {
					align = "end",
					justify = "between",
					avatar_block,
					props.status ~= nil and not has_custom_status and presence_dot {
						status = props.status,
						size = "small",
						chip = true,
					},
				},
				ui.column {
					gap = "none",
					ui.row {
						gap = "small",
						align = "center",
						ui.text {
							props.name,
							class = "profile-card-name",
							truncate = true,
							style = if props.color then { color = props.color } else nil,
						},
						props.badge ~= nil and ui.badge {
							props.badge,
							tone = (props.badge_tone or "accent") :: any,
						},
					},
					(props.handle ~= nil or props.pronouns ~= nil) and ui.row {
						gap = "small",
						align = "center",
						props.handle ~= nil and ui.text { props.handle, class = "profile-card-handle", truncate = true },
						props.pronouns ~= nil and ui.row {
							class = "profile-card-pronouns",
							hug = true,
							shrink = false,
							ui.text { props.pronouns, size = "small" },
						},
					},
					role_title ~= nil and ui.text { role_title, class = "profile-card-subtitle", truncate = true },
				},
				has_custom_status and presence_dot {
					status = props.status or "online",
					size = "small",
					chip = true,
					emoji = props.status_emoji,
					text = props.status_text,
				},
				props.bio ~= nil and props.bio ~= "" and ui.text {
					props.bio,
					class = "profile-card-bio",
					wrap = true,
				},
				#meta_items > 0 and ui.column {
					gap = "small",
					table.unpack(meta_items),
				},
				#role_chips > 0 and ui.column {
					gap = "small",
					ui.text { "ROLES", class = "profile-card-section-label" },
					ui.row {
						gap = "small",
						wrap = true,
						table.unpack(role_chips),
					},
				},
				action_row,
			},
			show_quick and ui.row {
				class = "profile-card-footer",
				align = "center",
				ui.input {
					id = props.input_id or "profile-quick-msg",
					value = props.input_value,
					placeholder = quick_placeholder,
					change = props.input_change,
					submit = props.input_submit,
					grow = true,
					to = props.to,
				},
			},
		}
	end,
}
