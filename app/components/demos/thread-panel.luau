-- Interactive right-hand thread panel: send new replies with the composer,
-- toggle "Also send to #design-systems", and toggle typing or close/reopen.
local composer = use "composer"
local message_row = use "message-row"
local thread_panel = use "thread-panel"

type Reply = {
	author: string,
	time: string,
	body: string,
	compact: boolean?,
}

type State = {
	open: boolean,
	also_send: boolean,
	draft: string,
	typing: boolean,
	replies: { Reply },
}

return mod<<State>> {
	init = function(previous)
		return previous
			or {
				open = true,
				also_send = false,
				draft = "",
				typing = true,
				replies = {
					{
						author = "Sam Lee",
						time = "2:16 PM",
						body = "Subtle in the gutter and brighter on hover reads well in dense channels.",
					},
					{
						author = "Sam Lee",
						time = "2:16 PM",
						compact = true,
						body = "Also keeps multi-paragraph updates visually tight.",
					},
					{
						author = "Alex Kim",
						time = "2:18 PM",
						body = "Agreed — let's ship it with `follow = true` so new replies stay pinned at the bottom.",
					},
				},
			}
	end,

	update = function(state, msg)
		if msg == "close" then
			state.open = false
		elseif msg == "reopen" then
			state.open = true
		elseif msg == "toggle-also" then
			state.also_send = not state.also_send
		elseif msg == "toggle-typing" then
			state.typing = not state.typing
		elseif type(msg) == "table" and msg.draft then
			state.draft = msg.value or ""
		elseif msg == "send" or (type(msg) == "table" and msg.send) then
			local text = if type(msg) == "table" and msg.value ~= nil then msg.value else state.draft
			if string.match(text, "%S") then
				local prev = state.replies[#state.replies]
				table.insert(state.replies, {
					author = "You",
					time = "Just now",
					body = text,
					compact = prev ~= nil and prev.author == "You",
				})
				state.draft = ""
			end
		end
	end,

	view = function(state)
		if not state.open then
			return ui.row {
				padding = "normal",
				ui.button { "Reopen thread", icon = "panel-right-open", variant = "outline", msg = "reopen" },
			}
		end

		local rows: { Element } = {}
		for index, reply in state.replies do
			rows[index] = message_row {
				id = `reply-{index}`,
				author = reply.author,
				time = reply.time,
				compact = reply.compact,
				body = reply.body,
			}
		end

		return ui.column {
			gap = "small",
			thread_panel {
				channel = "#design-systems",
				close = "close",
				height = 420,
				parent = {
					author = "Priya Shah",
					color = "#8b7cf6",
					badge = "maintainer",
					time = "2:14 PM",
					body = "Should we keep compact message timestamps visible on hover only, or subtly dimmed in the gutter?",
					reactions = { { emoji = "👍", count = 3, mine = true } },
				},
				also_send = state.also_send,
				also_send_msg = "toggle-also",
				typing = if state.typing then { "Priya" } else nil,
				composer = composer {
					id = "demo-thread-composer",
					value = state.draft,
					placeholder = "Reply in thread…",
					change = { draft = true },
					submit = { send = true },
					send = "send",
				},
				table.unpack(rows),
			},
			ui.row {
				gap = "small",
				ui.button {
					if state.typing then "Hide typing indicator" else "Show typing indicator",
					variant = "ghost",
					small = true,
					msg = "toggle-typing",
				},
			},
		}
	end,
}
