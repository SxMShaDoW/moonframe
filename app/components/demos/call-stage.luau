-- A full team call stage: switch between Grid and Spotlight, click any tile to
-- spotlight them, toggle mic/camera/screen share/raise hand, open chat or
-- participants side panels, or leave and rejoin.
local call_stage = use "call-stage"

type State = {
	in_call: boolean,
	layout: "grid" | "spotlight",
	pinned: string?,
	muted: boolean,
	camera_on: boolean,
	sharing: boolean,
	hand_raised: boolean,
	side: ("chat" | "participants")?,
	unread: number,
	reactions: number,
	note: string,
}

return mod<<State>> {
	init = function(previous)
		return previous
			or {
				in_call = true,
				layout = "grid",
				pinned = nil,
				muted = false,
				camera_on = true,
				sharing = false,
				hand_raised = false,
				side = nil,
				unread = 2,
				reactions = 0,
				note = "Click any participant tile to pin them in Spotlight mode.",
			}
	end,

	update = function(state, msg)
		if typeof(msg) == "table" then
			if msg.msg == "layout" and (msg.layout == "grid" or msg.layout == "spotlight") then
				state.layout = msg.layout
				state.note = `Switched to {msg.layout} layout.`
			elseif msg.msg == "pin" and msg.participant then
				if msg.pinned then
					state.pinned = msg.participant
					state.layout = "spotlight"
					state.note = `Spotlighting {msg.participant}.`
				else
					state.pinned = nil
					state.note = "Unpinned speaker."
				end
			end
			return
		end
		if msg == "mute" then
			state.muted = not state.muted
		elseif msg == "camera" then
			state.camera_on = not state.camera_on
		elseif msg == "share" then
			state.sharing = not state.sharing
			if state.sharing then
				state.pinned = "you"
				state.layout = "spotlight"
			end
		elseif msg == "hand" then
			state.hand_raised = not state.hand_raised
		elseif msg == "react" then
			state.reactions += 1
			state.note = `Sent reaction ({state.reactions}).`
		elseif msg == "chat" then
			state.side = if state.side == "chat" then nil else "chat"
			if state.side == "chat" then
				state.unread = 0
			end
		elseif msg == "participants" then
			state.side = if state.side == "participants" then nil else "participants"
		elseif msg == "invite" then
			state.note = "Invite link copied to clipboard."
		elseif msg == "popout" then
			state.note = "Popped out call into floating window."
		elseif msg == "settings" then
			state.note = "Opened audio & video device settings."
		elseif msg == "leave" then
			state.in_call = false
			state.note = "You left the call."
		elseif msg == "rejoin" then
			state.in_call = true
			state.note = "Rejoined Design Review Huddle."
		end
	end,

	view = function(state)
		if not state.in_call then
			return ui.column {
				gap = "normal",
				align = "center",
				padding = "large",
				ui.icon { name = "headphones", size = "title", tone = "muted" },
				ui.text { "You left Design Review Huddle.", weight = "medium" },
				ui.button { "Rejoin Call", icon = "headphones", variant = "primary", msg = "rejoin" },
			}
		end

		local screen_preview = ui.column {
			grow = true,
			padding = "normal",
			gap = "small",
			justify = "center",
			align = "center",
			style = { background = "background" },
			ui.icon { name = "monitor", size = "title", tone = "accent" },
			ui.text { "Q4 Design System Tokens.fig", weight = "semibold" },
			ui.text { "Shared screen · 1080p 60fps", size = "small", tone = "muted" },
		}

		local participants: { any } = {
			{
				id = "maya",
				name = "Maya Lin",
				speaking = true,
				presenting = true,
				content = if state.layout == "spotlight" then screen_preview else nil,
				subtitle = "Presenting Figma",
			},
			{
				id = "noah",
				name = "Noah Brooks",
				hand_raised = true,
			},
			{
				id = "priya",
				name = "Priya Patel",
				muted = true,
			},
			{
				id = "you",
				name = "Alex Kim",
				is_self = true,
				muted = state.muted,
				hand_raised = state.hand_raised,
				presenting = state.sharing,
				subtitle = if state.camera_on then "Camera on" else "Camera off",
			},
		}

		local side_panel: Element? = nil
		if state.side == "chat" then
			side_panel = ui.column {
				gap = "small",
				ui.text { "In-call Chat", weight = "semibold" },
				ui.text { "Maya: Dropping the token table link in a sec.", size = "small", wrap = true },
				ui.text { "Noah: Looks super crisp in dark mode!", size = "small", wrap = true },
			}
		elseif state.side == "participants" then
			side_panel = ui.column {
				gap = "small",
				ui.text { "Participants (4)", weight = "semibold" },
				ui.text { "Maya Lin · Speaking", size = "small", tone = "success" },
				ui.text { "Noah Brooks · Hand raised", size = "small", tone = "warning" },
				ui.text { "Priya Patel · Muted", size = "small", tone = "muted" },
				ui.text { "Alex Kim (You)", size = "small" },
			}
		end

		return ui.column {
			gap = "small",
			call_stage {
				title = "Design Review Huddle",
				subtitle = "#design-systems",
				duration = "24:18",
				layout = state.layout,
				pinned = state.pinned,
				participants = participants,
				muted = state.muted,
				camera_on = state.camera_on,
				sharing = state.sharing,
				hand_raised = state.hand_raised,
				chat_open = state.side == "chat",
				chat_badge = if state.unread > 0 then state.unread else nil,
				participants_open = state.side == "participants",
				layout_msg = "layout",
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
				side_panel = side_panel,
			},
			ui.text { state.note, tone = "muted", size = "small" },
		}
	end,
}
