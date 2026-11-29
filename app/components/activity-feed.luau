-- A Slack/Teams-style Activity & Mentions inbox panel: a header with unread
-- count and "Mark all read", filter tabs (All, Mentions, Threads, Reactions,
-- Unread) with per-tab unread counts, and activity rows showing an avatar with
-- an overlaid event badge, channel/DM breadcrumb, actor, action, snippet,
-- quoted context, timestamp, unread dot, and mark-read / dismiss controls.
--
-- Distinct from `notification-drawer` (system error/success/info alerts): this
-- is an inline or side-pane inbox for conversation activity. It keeps no state
-- itself; the mod owns items and the active filter.

local avatar = use "avatar"
local empty_state = use "empty-state"
local icon_button = use "icon-button"

type Item = {
	id: any,
	kind: string?,
	emoji: string?,
	icon: string?,
	actor: string,
	avatar: string?,
	color: string?,
	channel: string?,
	context: string?,
	action: string?,
	snippet: string?,
	quote: string?,
	time: string?,
	unread: boolean?,
	msg: any,
}

type Filter = {
	id: string,
	label: string,
	kinds: { string }?,
	unread_only: boolean?,
	count: number?,
}

type Props = {
	title: string?,
	items: { Item }?,
	filter: string?,
	filters: { Filter }?,
	selected: any,
	event: string?,
	jump: string?,
	mark_read: any,
	mark_read_label: string?,
	read: any,
	dismiss: any,
	close: any,
	empty_title: string?,
	empty_message: string?,
	empty_action: string?,
	empty_msg: any,
	width: number?,
	height: number?,
	grow: boolean?,
	to: string?,
}

type KindLook = { icon: string, tone: string, action: string }

local KINDS: { [string]: KindLook } = {
	-- keep-sorted start
	dm = { icon = "message-square", tone = "accent", action = "sent a message" },
	invite = { icon = "user-plus", tone = "success", action = "invited you" },
	mention = { icon = "at-sign", tone = "accent", action = "mentioned you" },
	pin = { icon = "pin", tone = "warning", action = "pinned a message" },
	reaction = { icon = "smile-plus", tone = "warning", action = "reacted to your message" },
	thread = { icon = "messages-square", tone = "accent", action = "replied in a thread" },
	-- keep-sorted end
}

local DEFAULT_FILTERS: { Filter } = {
	{ id = "all", label = "All" },
	{ id = "mentions", label = "Mentions", kinds = { "mention" } },
	{ id = "threads", label = "Threads", kinds = { "thread" } },
	{ id = "reactions", label = "Reactions", kinds = { "reaction" } },
	{ id = "unread", label = "Unread", unread_only = true },
}

local function matches_filter(filter: Filter?, item: Item): boolean
	if filter == nil then
		return true
	end
	if filter.unread_only and not item.unread then
		return false
	end
	if filter.kinds == nil then
		return true
	end
	local kind = item.kind or "mention"
	for _, allowed in filter.kinds do
		if kind == allowed then
			return true
		end
	end
	return false
end

local function unread_for(filter: Filter, items: { Item }): number
	if filter.count ~= nil then
		return filter.count
	end
	local total = 0
	for _, item in items do
		if item.unread and matches_filter(filter, item) then
			total += 1
		end
	end
	return total
end

local EXAMPLE_ITEMS: { any } = {
	{
		id = "a1",
		kind = "mention",
		actor = "Maya Patel",
		channel = "#engineering",
		context = "Mention",
		action = "mentioned you",
		snippet = "@you can you take a look at the rollout checklist before we flip the feature flag?",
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
		snippet = "Confirmed the p99 latency dropped from 180ms to 42ms after warming the cache.",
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
		time = "1h",
		unread = false,
	},
	{
		id = "a4",
		kind = "pin",
		actor = "Priya Shah",
		channel = "#design-systems",
		context = "Pinned",
		action = "pinned a message",
		snippet = "Updated color token guidelines for dark mode elevation and focus rings.",
		time = "3h",
		unread = false,
	},
}

return component {
	title = "Activity Feed",
	category = "Lists",
	icon = "bell",
	description = "A Slack/Teams-style Activity & Mentions inbox panel with filter tabs, unread counts, Mark all read, event kind badges, channel breadcrumbs, and an empty state.",
	when = "An inbox of conversation activity (mentions, thread replies, reactions, invites, pins) in a chat or workspace app. For system error/success/info alerts use `notification-drawer`; for email rows use `mail-row`; for chronological audit events use `timeline`.",
	props = {
		["title"] = "panel heading (default \"Activity\")",
		["items"] = "list of { id, kind? (mention | thread | reaction | invite | pin | dm), emoji?, icon?, actor, avatar?, color?, channel?, context?, action?, snippet?, quote?, time?, unread?, msg? }",
		["filter"] = "id of the active filter tab (default the first tab)",
		["filters"] = "custom tabs: { id, label, kinds?, unread_only?, count? }; default All / Mentions / Threads / Reactions / Unread",
		["selected"] = "id of the currently selected/open activity item",
		["event"] = "key of the message a filter tab sends, default \"filter\": { filter = id }",
		["jump"] = "key of the message an item click sends when `item.msg` is unset, default \"jump\": { jump = id }",
		["mark_read"] = "message sent by the \"Mark all read\" button; hidden when unset",
		["mark_read_label"] = "label of the mark-all-read button (default \"Mark all read\")",
		["read"] = "key of the message an item's mark-read toggle sends, default \"read\": { read = id }; false hides it",
		["dismiss"] = "key of the message an item's dismiss × sends, default \"dismiss\": { dismiss = id }; false hides it",
		["close"] = "message sent by the header close ×; hidden when unset",
		["empty_title"] = "empty-state heading (default \"You're all caught up\")",
		["empty_message"] = "empty-state subtitle",
		["empty_action"] = "optional empty-state button label",
		["empty_msg"] = "message sent by the empty-state button",
		["width"] = "fixed width in pixels",
		["height"] = "fixed height in pixels",
		["grow"] = "fill available space",
		["to"] = "mod to send messages to, if not the drawing one",
	},
	styles = {
		[".activity-feed"] = {
			background = "background",
			border = "all",
			border_color = "border",
			radius = 10,
			gap = 0,
		},
		[".activity-feed-header"] = {
			padding = { 12, 14 },
			gap = 8,
			border = "bottom",
			border_color = "border",
		},
		[".activity-feed-title"] = { weight = "semibold", size = "large" },
		[".activity-feed-header-icon"] = { color = "muted-foreground" },
		[".activity-feed-unread-pill"] = {
			background = "accent/15",
			color = "accent",
			radius = 999,
			padding = { 1, 7 },
			size = "small",
			weight = "semibold",
		},
		[".activity-feed-mark-all"] = {
			padding = { 4, 8 },
			gap = 4,
			radius = 6,
			size = "small",
			color = "muted-foreground",
		},
		[".activity-feed-mark-all:hover"] = { background = "list-hover", color = "foreground" },
		[".activity-feed-mark-all-disabled"] = { opacity = 0.45 },
		[".activity-feed-tabs"] = {
			padding = { 8, 12 },
			gap = 4,
			border = "bottom",
			border_color = "border",
		},
		[".activity-feed-tab"] = {
			padding = { 4, 9 },
			gap = 5,
			radius = 999,
			size = "small",
			color = "muted-foreground",
		},
		[".activity-feed-tab:hover"] = { background = "list-hover", color = "foreground" },
		[".activity-feed-tab:selected"] = { background = "accent/14", color = "accent", weight = "medium" },
		[".activity-feed-tab-count"] = {
			padding = { 0, 5 },
			radius = 999,
			background = "muted-foreground/15",
			color = "muted-foreground",
			size = "small",
			weight = "medium",
		},
		[".activity-feed-tab-count:selected"] = { background = "accent/20", color = "accent" },
		[".activity-feed-list"] = { padding = 8, gap = 4 },
		[".activity-feed-row"] = {
			padding = { 10, 12 },
			gap = 12,
			radius = 8,
			border = "all",
			border_color = "#00000000",
			background = "background",
		},
		[".activity-feed-row:hover"] = { background = "list-hover" },
		[".activity-feed-row:selected"] = { background = "accent/10", border_color = "accent/35" },
		[".activity-feed-row-unread"] = { background = "accent/6" },
		[".activity-feed-row-unread:hover"] = { background = "accent/10" },
		[".activity-feed-badge"] = {
			radius = 999,
			border = "all",
			border_color = "background",
			background = "card",
		},
		[".activity-feed-badge-accent"] = { background = "accent", color = "accent-foreground" },
		[".activity-feed-badge-warning"] = { background = "warning", color = "background" },
		[".activity-feed-badge-success"] = { background = "success", color = "background" },
		[".activity-feed-badge-emoji"] = { background = "card", border_color = "border" },
		[".activity-feed-body"] = { gap = 3 },
		[".activity-feed-crumb"] = { size = "small", color = "muted-foreground" },
		[".activity-feed-time"] = { size = "small", color = "muted-foreground" },
		[".activity-feed-dot"] = { background = "accent", radius = 999 },
		[".activity-feed-actor"] = { weight = "medium", size = "small" },
		[".activity-feed-actor-unread"] = { weight = "bold", size = "small" },
		[".activity-feed-action"] = { size = "small", color = "muted-foreground" },
		[".activity-feed-snippet"] = { size = "small", color = "foreground" },
		[".activity-feed-snippet-read"] = { size = "small", color = "muted-foreground" },
		[".activity-feed-quote"] = {
			padding = { 2, 0, 2, 8 },
			border = "left",
			border_color = "border",
			margin = { top = 2 },
		},
		[".activity-feed-quote-text"] = { size = "small", color = "muted-foreground" },
		[".activity-feed-row-action"] = { padding = 3, radius = 5, color = "muted-foreground" },
		[".activity-feed-row-action:hover"] = { background = "muted-foreground/15", color = "foreground" },
	},
	example = {
		title = "Activity",
		filter = "all",
		mark_read = "read-all",
		items = EXAMPLE_ITEMS,
	},
	usage = [[local activity_feed = use "activity-feed"

activity_feed {
	filter = state.filter,
	items = state.items,
	selected = state.selected,
	mark_read = "mark-all-read",
	grow = true,
}
-- update: msg.filter changes tab, msg.jump opens the message,
-- msg.read toggles read, msg.dismiss removes an item, "mark-all-read" clears unread.]],

	build = function(props: Props)
		local filters = props.filters or DEFAULT_FILTERS
		local items: { Item } = props.items or {}
		local event = props.event or "filter"
		local jump_key = props.jump or "jump"
		local read_key = if props.read == nil then "read" else props.read
		local dismiss_key = if props.dismiss == nil then "dismiss" else props.dismiss

		local total_unread = 0
		for _, item in items do
			if item.unread then
				total_unread += 1
			end
		end

		local active_filter = filters[1]
		for _, candidate in filters do
			if candidate.id == props.filter then
				active_filter = candidate
				break
			end
		end

		-- Header
		local header = ui.row {
			class = "activity-feed-header",
			align = "center",
			shrink = false,
			ui.icon { name = "bell", class = "activity-feed-header-icon" },
			ui.text { props.title or "Activity", class = "activity-feed-title", truncate = true },
			total_unread > 0 and ui.row {
				class = "activity-feed-unread-pill",
				hug = true,
				shrink = false,
				ui.text { tostring(total_unread) },
			},
			ui.spacer(),
			props.mark_read ~= nil and ui.row {
				class = if total_unread > 0
					then "activity-feed-mark-all"
					else { "activity-feed-mark-all", "activity-feed-mark-all-disabled" } :: any,
				align = "center",
				shrink = false,
				msg = if total_unread > 0 then props.mark_read else nil,
				to = props.to,
				tooltip = props.mark_read_label or "Mark all read",
				ui.icon { name = "check", size = "small" },
				ui.text { props.mark_read_label or "Mark all read" },
			},
			props.close ~= nil and icon_button {
				icon = "close",
				tooltip = "Close",
				size = "small",
				msg = props.close,
				to = props.to,
			},
		}

		-- Filter tab strip
		local tab_nodes: { Element } = {}
		for _, filter in filters do
			local on = active_filter ~= nil and filter.id == active_filter.id
			local count = unread_for(filter, items)
			tab_nodes[#tab_nodes + 1] = ui.row {
				class = "activity-feed-tab",
				align = "center",
				shrink = false,
				selected = on,
				msg = { [event] = filter.id },
				to = props.to,
				ui.text { filter.label, wrap = false },
				count > 0 and ui.row {
					class = "activity-feed-tab-count",
					selected = on,
					hug = true,
					ui.text { tostring(count) },
				},
			}
		end
		local tab_strip = ui.row {
			class = "activity-feed-tabs",
			align = "center",
			scroll = "x",
			scrollbar = false,
			shrink = false,
			table.unpack(tab_nodes),
		}

		-- Activity rows
		local rows: { Element } = {}
		for _, item in items do
			if not matches_filter(active_filter, item) then
				continue
			end
			local kind = item.kind or "mention"
			local look = KINDS[kind] or KINDS.mention
			local unread = item.unread == true
			local selected = props.selected ~= nil and props.selected == item.id

			local badge: Element
			if item.emoji then
				badge = ui.row {
					class = { "activity-feed-badge", "activity-feed-badge-emoji" },
					width = 18,
					height = 18,
					align = "center",
					justify = "center",
					float = { right = -3, bottom = -3 },
					ui.text { item.emoji, size = "small" },
				}
			else
				badge = ui.row {
					class = { "activity-feed-badge", `activity-feed-badge-{look.tone}` },
					width = 18,
					height = 18,
					align = "center",
					justify = "center",
					float = { right = -3, bottom = -3 },
					ui.icon { name = (item.icon or look.icon) :: any, size = "small" },
				}
			end

			local breadcrumb = item.channel or ""
			if item.context and item.context ~= "" then
				breadcrumb = if breadcrumb ~= "" then `{breadcrumb} · {item.context}` else item.context
			end

			local row_class: any = if unread
				then { "activity-feed-row", "activity-feed-row-unread" }
				else "activity-feed-row"

			rows[#rows + 1] = ui.row {
				class = row_class,
				align = "start",
				shrink = false,
				selected = selected,
				msg = if item.msg ~= nil then item.msg else { [jump_key] = item.id },
				to = props.to,
				ui.row {
					gap = "none",
					shrink = false,
					avatar {
						name = item.actor,
						src = item.avatar,
						color = item.color,
						size = "large",
						shape = "circle",
						letters = 2,
					},
					badge,
				},
				ui.column {
					class = "activity-feed-body",
					grow = true,
					ui.row {
						align = "center",
						gap = "small",
						breadcrumb ~= "" and ui.text { breadcrumb, class = "activity-feed-crumb", truncate = true },
						ui.spacer(),
						item.time ~= nil and ui.text { item.time, class = "activity-feed-time", wrap = false },
						unread and ui.row {
							class = "activity-feed-dot",
							width = 7,
							height = 7,
							shrink = false,
							tooltip = "Unread",
						},
						read_key ~= false and ui.row {
							class = "activity-feed-row-action",
							shrink = false,
							tooltip = if unread then "Mark as read" else "Mark as unread",
							msg = { [read_key :: string] = item.id },
							to = props.to,
							ui.icon { name = (if unread then "check" else "circle-dot") :: any, size = "small" },
						},
						dismiss_key ~= false and ui.row {
							class = "activity-feed-row-action",
							shrink = false,
							tooltip = "Dismiss",
							msg = { [dismiss_key :: string] = item.id },
							to = props.to,
							ui.icon { name = "close", size = "small" },
						},
					},
					ui.row {
						align = "center",
						gap = "small",
						wrap = true,
						ui.text {
							item.actor,
							class = if unread then "activity-feed-actor-unread" else "activity-feed-actor",
						},
						ui.text {
							item.action or look.action,
							class = "activity-feed-action",
							truncate = true,
						},
					},
					item.snippet ~= nil and ui.text {
						item.snippet,
						class = if unread then "activity-feed-snippet" else "activity-feed-snippet-read",
						lines = 2,
					},
					item.quote ~= nil and ui.row {
						class = "activity-feed-quote",
						ui.text { item.quote, class = "activity-feed-quote-text", truncate = true },
					},
				},
			}
		end

		local body: Element
		if #rows == 0 then
			local unread_tab = active_filter ~= nil and active_filter.unread_only == true
			body = ui.column {
				grow = true,
				justify = "center",
				empty_state {
					icon = if unread_tab then "bell-off" else "inbox",
					title = props.empty_title or "You're all caught up",
					message = props.empty_message
						or (if unread_tab then "No unread activity right now." else "New mentions, replies, and reactions will appear here."),
					action = props.empty_action,
					msg = props.empty_msg,
					to = props.to,
				},
			}
		else
			body = ui.column {
				class = "activity-feed-list",
				grow = true,
				scroll = true,
				table.unpack(rows),
			}
		end

		return ui.column {
			class = "activity-feed",
			width = props.width,
			height = props.height,
			grow = props.grow,
			header,
			tab_strip,
			body,
		}
	end,
}
