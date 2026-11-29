-- Activity & Mentions inbox demo: switch tabs (All, Mentions, Threads,
-- Reactions, Unread), click a row to jump & mark read, toggle read, dismiss
-- items, Mark all read, or Reset to restore samples.

local activity_feed = use "activity-feed"

type ActivityItem = {
	id: string,
	kind: string,
	emoji: string?,
	actor: string,
	channel: string,
	context: string,
	action: string,
	snippet: string,
	quote: string?,
	time: string,
	unread: boolean,
}

local function sample_items(): { ActivityItem }
	return {
		{
			id = "a1",
			kind = "mention",
			actor = "Maya Patel",
			channel = "#engineering",
			context = "Mention",
			action = "mentioned you",
			snippet = "@you can you double-check the rollout checklist before we flip the feature flag?",
			time = "3m",
			unread = true,
		},
		{
			id = "a2",
			kind = "thread",
			actor = "Alex Kim",
			channel = "#engineering",
			context = "Thread",
			action = "replied in a thread",
			snippet = "Confirmed p99 latency dropped from 180ms to 42ms after warming the cache.",
			quote = "Let's benchmark the new index path on staging first.",
			time = "18m",
			unread = true,
		},
		{
			id = "a3",
			kind = "reaction",
			emoji = "🚀",
			actor = "Sam Lee",
			channel = "#releases",
			context = "Reaction",
			action = "reacted 🚀 to your message",
			snippet = "v2.4.0 desktop build is live on the release channel.",
			time = "45m",
			unread = true,
		},
		{
			id = "a4",
			kind = "invite",
			actor = "Priya Shah",
			channel = "#design-systems",
			context = "Invite",
			action = "invited you to #design-systems",
			snippet = "We're standardizing the dark mode tokens and inspector layouts here.",
			time = "2h",
			unread = false,
		},
		{
			id = "a5",
			kind = "pin",
			actor = "Jordan Rivera",
			channel = "#incidents",
			context = "Pinned",
			action = "pinned a message",
			snippet = "Q4 on-call rotation and escalation runbook updated.",
			time = "Yesterday",
			unread = false,
		},
	}
end

type State = {
	filter: string,
	selected: string?,
	status: string?,
	items: { ActivityItem },
}

return mod<<State>> {
	init = function(previous)
		return previous or {
			filter = "all",
			selected = nil,
			status = nil,
			items = sample_items(),
		}
	end,

	update = function(state, msg)
		if msg == "read-all" then
			for _, item in state.items do
				item.unread = false
			end
			state.status = "Marked all activity as read"
		elseif msg == "reset" then
			state.items = sample_items()
			state.filter = "all"
			state.selected = nil
			state.status = nil
		elseif type(msg) == "table" and msg.filter then
			state.filter = msg.filter
		elseif type(msg) == "table" and msg.jump then
			state.selected = msg.jump
			for _, item in state.items do
				if item.id == msg.jump then
					item.unread = false
					state.status = `Jumped to {item.channel} ({item.actor})`
					break
				end
			end
		elseif type(msg) == "table" and msg.read then
			for _, item in state.items do
				if item.id == msg.read then
					item.unread = not item.unread
					break
				end
			end
		elseif type(msg) == "table" and msg.dismiss then
			for index, item in state.items do
				if item.id == msg.dismiss then
					table.remove(state.items, index)
					if state.selected == msg.dismiss then
						state.selected = nil
					end
					break
				end
			end
		end
	end,

	view = function(state)
		return ui.column {
			gap = "small",
			ui.row {
				align = "center",
				gap = "small",
				ui.button { "Reset samples", small = true, variant = "outline", msg = "reset" },
				state.status ~= nil and ui.text { state.status, size = "small", tone = "muted", truncate = true },
			},
			activity_feed {
				title = "Activity",
				filter = state.filter,
				selected = state.selected,
				items = state.items,
				mark_read = "read-all",
				empty_action = "Restore samples",
				empty_msg = "reset",
				width = 440,
				height = 460,
			},
		}
	end,
}
