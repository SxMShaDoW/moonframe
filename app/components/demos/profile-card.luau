-- Rich user profile card shown both inline (as a right-hand inspector) and
-- inside a `ui.popover` anchored to a member chip. Switch teammates or send a
-- quick message with Enter.
local profile_card = use "profile-card"
local segmented = use "segmented"

local PROFILES: { [string]: any } = {
	maya = {
		name = "Maya Lin",
		handle = "@maya",
		pronouns = "she/her",
		title = "Staff Designer",
		department = "Platform",
		bio = "Building expressive desktop UI systems and presence patterns.",
		status = "online",
		status_emoji = "🎧",
		status_text = "Heads down on presence components",
		local_time = "10:42 AM local time",
		location = "San Francisco, CA",
		banner_color = "#6366f1",
		color = "#8b7cf6",
		badge = "Staff",
		roles = {
			{ label = "Core Maintainer", color = "#8b7cf6" },
			{ label = "Design Systems", color = "#22a99a" },
			{ label = "On-call", color = "#e3814f" },
		},
	},
	sam = {
		name = "Sam Okafor",
		handle = "@sam",
		pronouns = "he/him",
		title = "Principal Engineer",
		department = "Realtime",
		bio = "Voice huddles, sync engines and low-latency state replication.",
		status = "in-call",
		status_emoji = "🎙️",
		status_text = "In #architecture huddle",
		local_time = "6:42 PM local time",
		location = "London, UK",
		banner_color = "#0d9488",
		roles = {
			{ label = "Realtime", color = "#22a99a" },
			{ label = "Incident Lead", color = "#d9649a" },
		},
	},
	priya = {
		name = "Priya Patel",
		handle = "@priya",
		pronouns = "she/they",
		title = "Product Lead",
		department = "Messaging",
		bio = "Making team communication calm and fast.",
		status = "dnd",
		local_time = "1:42 PM local time",
		location = "New York, NY",
		banner_color = "#d97706",
		roles = {
			{ label = "Product", color = "#e3814f" },
			"Beta Tester",
		},
	},
}

type State = {
	who: string,
	popover_open: boolean,
	draft: string,
	last_action: string,
}

return mod<<State>> {
	init = function(previous)
		return previous
			or {
				who = "maya",
				popover_open = false,
				draft = "",
				last_action = "Try the action buttons, popover, or quick message input",
			}
	end,

	update = function(state, msg)
		if msg == "toggle-popover" then
			state.popover_open = not state.popover_open
		elseif msg == "close-popover" then
			state.popover_open = false
		elseif msg == "message" then
			state.last_action = `Started DM with {PROFILES[state.who].name}`
			state.popover_open = false
		elseif msg == "call" then
			state.last_action = `Calling {PROFILES[state.who].name}…`
			state.popover_open = false
		elseif msg == "profile" then
			state.last_action = `Opened full profile for {PROFILES[state.who].handle}`
			state.popover_open = false
		elseif type(msg) == "table" then
			if msg.who then
				state.who = msg.who
				state.draft = ""
			elseif msg.msg == "draft" then
				state.draft = msg.value or ""
			elseif msg.msg == "send-quick" then
				local text = msg.value or state.draft
				if text ~= "" then
					state.last_action = `Sent to {PROFILES[state.who].handle}: "{text}"`
					state.draft = ""
				end
			end
		end
	end,

	view = function(state)
		local p = PROFILES[state.who] or PROFILES.maya
		local function card(bordered: boolean)
			return profile_card {
				name = p.name,
				handle = p.handle,
				pronouns = p.pronouns,
				title = p.title,
				department = p.department,
				bio = p.bio,
				status = p.status,
				status_emoji = p.status_emoji,
				status_text = p.status_text,
				local_time = p.local_time,
				location = p.location,
				banner_color = p.banner_color,
				color = p.color,
				badge = p.badge,
				roles = p.roles,
				message_msg = "message",
				call_msg = "call",
				profile_msg = "profile",
				quick_message = true,
				input_value = state.draft,
				input_change = "draft",
				input_submit = "send-quick",
				bordered = bordered,
				width = 310,
			}
		end

		return ui.column {
			gap = "normal",
			ui.row {
				gap = "normal",
				align = "center",
				segmented {
					selected = state.who,
					small = true,
					event = "who",
					options = {
						{ id = "maya", label = "Maya" },
						{ id = "sam", label = "Sam" },
						{ id = "priya", label = "Priya" },
					},
				},
				ui.popover {
					class = "profile-card-popover",
					open = state.popover_open,
					dismiss = "close-popover",
					side = "bottom",
					align = "start",
					gap = 6,
					width = 310,
					content = card(false),
					ui.button { "Open as popover", icon = "circle-user", small = true, variant = "outline", msg = "toggle-popover" },
				},
			},
			card(true),
			ui.text { state.last_action, size = "small", tone = "muted" },
		}
	end,
}
