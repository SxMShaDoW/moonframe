-- A message search results panel usable as a right-hand pane or full view:
-- a header with `search-field`, removable filter token chips (`in:#engineering`,
-- `from:@alex`, `has:file`, `before:2026-11-01`), quick filter controls, total
-- result count, and a Relevant / Newest / Oldest sort control. Result cards
-- are labeled by channel/DM and date, with sender avatar, timestamp, a snippet
-- highlighting query matches, attachment/reaction metadata, and a Jump button.
-- Supports loading, empty-state, and Load more / pagination footers.

local avatar = use "avatar"
local dropdown = use "dropdown"
local empty_state = use "empty-state"
local icon_button = use "icon-button"
local loading = use "loading"
local pagination = use "pagination"
local search_field = use "search-field"
local segmented = use "segmented"

type FilterToken = {
	id: string?,
	key: string?,
	value: string?,
	label: string?,
	icon: string?,
}

type QuickFilter = {
	id: string,
	label: string,
	icon: string?,
	active: boolean?,
	msg: any,
}

type Reaction = {
	emoji: string,
	count: number?,
}

type Attachment = {
	name: string,
	detail: string?,
	kind: string?,
}

type Result = {
	id: any,
	channel: string?,
	channel_kind: string?,
	date: string?,
	author: string,
	avatar: string?,
	color: string?,
	time: string?,
	snippet: string,
	highlight: string?,
	attachments: { Attachment }?,
	reactions: { Reaction }?,
	replies: number?,
	msg: any,
}

type Props = {
	id: string?,
	title: string?,
	query: string?,
	placeholder: string?,
	tokens: { FilterToken }?,
	quick_filters: { QuickFilter }?,
	filter_menu_open: boolean?,
	filter_menu_toggle: any,
	filter_menu_dismiss: any,
	filter_options: { any }?,
	results: { Result }?,
	total: number?,
	sort: string?,
	sort_open: boolean?,
	sort_toggle: any,
	sort_dismiss: any,
	loading: boolean?,
	loading_text: string?,
	has_more: boolean?,
	loading_more: boolean?,
	page: number?,
	per_page: number?,
	change: any,
	submit: any,
	clear: any,
	remove_token: string?,
	add_filter: string?,
	sort_event: string?,
	jump: string?,
	load_more: any,
	page_event: string?,
	close: any,
	empty_title: string?,
	empty_message: string?,
	empty_action: string?,
	empty_msg: any,
	width: number?,
	height: number?,
	grow: boolean?,
	focus: boolean?,
	to: string?,
}

local SORT_OPTIONS: { any } = {
	{ id = "relevant", label = "Relevant" },
	{ id = "newest", label = "Newest" },
	{ id = "oldest", label = "Oldest" },
}

local TOKEN_ICONS: { [string]: string } = {
	-- keep-sorted start
	after = "calendar",
	before = "calendar",
	from = "user",
	has = "paperclip",
	["in"] = "hash",
	-- keep-sorted end
}

local function channel_icon(kind: string?): string
	if kind == "private" then
		return "lock"
	elseif kind == "dm" then
		return "message-square"
	end
	return "hash"
end

local function attachment_icon(kind: string?): string
	if kind == "image" then
		return "image"
	elseif kind == "link" then
		return "link"
	end
	return "paperclip"
end

-- Extract the first plain search term (ignoring `key:value` filter tokens)
-- when highlighting a raw query string.
local function effective_highlight(item: Result, query: string?): string
	local raw = item.highlight
	if raw ~= nil then
		return raw
	end
	if not query or query == "" then
		return ""
	end
	local terms = {}
	for word in string.gmatch(query, "%S+") do
		if not string.find(word, ":", 1, true) then
			table.insert(terms, word)
		end
	end
	return table.concat(terms, " ")
end

-- Push plain text split into word tokens so inline match spans wrap naturally
-- inside a `wrap = true` row without breaking the whole line.
local function push_plain_words(out: { Element }, segment: string)
	local lead = string.match(segment, "^(%s+)")
	local pos = 1
	if lead then
		out[#out + 1] = ui.text { lead, class = "search-results-snippet-text", wrap = false }
		pos = #lead + 1
	end
	while pos <= #segment do
		local s, e = string.find(segment, "%S+%s*", pos)
		if not s or not e then
			break
		end
		out[#out + 1] = ui.text {
			string.sub(segment, s, e),
			class = "search-results-snippet-text",
			wrap = false,
		}
		pos = e + 1
	end
end

-- Render a snippet with case-insensitive highlighted query match spans.
local function highlighted_snippet(snippet: string, needle: string): Element
	if needle == "" then
		return ui.text { snippet, class = "search-results-snippet-text", lines = 3 }
	end
	local lower_text = string.lower(snippet)
	local lower_needle = string.lower(needle)
	local first = string.find(lower_text, lower_needle, 1, true)
	if not first then
		return ui.text { snippet, class = "search-results-snippet-text", lines = 3 }
	end

	local spans: { Element } = {}
	local cursor = 1
	while cursor <= #snippet do
		local s, e = string.find(lower_text, lower_needle, cursor, true)
		if not s or not e then
			push_plain_words(spans, string.sub(snippet, cursor))
			break
		end
		if s > cursor then
			push_plain_words(spans, string.sub(snippet, cursor, s - 1))
		end
		spans[#spans + 1] = ui.row {
			class = "search-results-highlight",
			hug = true,
			shrink = false,
			ui.text { string.sub(snippet, s, e), class = "search-results-highlight-text", wrap = false },
		}
		cursor = e + 1
	end
	return ui.row {
		class = "search-results-snippet",
		wrap = true,
		align = "center",
		gap = "none",
		table.unpack(spans),
	}
end

local EXAMPLE_TOKENS: { any } = {
	{ id = "in", key = "in", value = "#engineering" },
	{ id = "from", key = "from", value = "@alex" },
	{ id = "has", key = "has", value = "file" },
}

local EXAMPLE_RESULTS: { any } = {
	{
		id = "r1",
		channel = "#engineering",
		channel_kind = "public",
		date = "Today",
		author = "Alex Kim",
		time = "10:42 AM",
		snippet = "Uploaded the rollout benchmark showing search latency dropped below 40ms.",
		attachments = { { name = "rollout-benchmark.pdf", detail = "PDF · 1.4 MB", kind = "file" } },
		reactions = { { emoji = "🚀", count = 4 }, { emoji = "👀", count = 2 } },
		replies = 3,
	},
	{
		id = "r2",
		channel = "#engineering",
		channel_kind = "public",
		date = "Yesterday",
		author = "Alex Kim",
		time = "4:18 PM",
		snippet = "Before we start the rollout, let's verify the index snapshot on staging.",
		reactions = { { emoji = "👍", count = 2 } },
	},
}

return component {
	title = "Search Results",
	category = "Lists",
	icon = "search",
	description = "A message search panel with search-field, removable filter token chips, quick filters, result count, Relevant/Newest/Oldest sort, highlighted snippets, metadata, Jump buttons, and Load more / pagination.",
	when = "Searching messages across channels and DMs in a right-hand pane or full view. For a simple query box over a list use `search-field`; for in-document find use `find-bar`; for running commands use `command-palette`.",
	props = {
		["id"] = "id for the internal search-field (default \"search-results\")",
		["title"] = "optional header title (shown when set or when `close` is set)",
		["query"] = "current search query string; also used to highlight matches in snippets",
		["placeholder"] = "search-field placeholder (default \"Search messages…\")",
		["tokens"] = "removable filter chips: list of { id?, key? (in | from | has | before | after), value?, label?, icon? }",
		["quick_filters"] = "quick-add filter buttons: list of { id, label, icon?, active?, msg? }",
		["filter_menu_open"] = "open state for the Add filter dropdown (when `filter_options` is set)",
		["filter_menu_toggle"] = "message sent when clicking the Add filter dropdown trigger",
		["filter_menu_dismiss"] = "message sent when dismissing the Add filter dropdown",
		["filter_options"] = "dropdown menu items for adding filters",
		["results"] = "list of { id, channel?, channel_kind? (public | private | dm), date?, author, avatar?, color?, time?, snippet, highlight?, attachments?, reactions?, replies?, msg? }",
		["total"] = "total matching count (defaults to `#results`)",
		["sort"] = "\"relevant\" (default), \"newest\", or \"oldest\"",
		["sort_open"] = "open state when using a sort dropdown (`sort_toggle` set)",
		["sort_toggle"] = "when set, renders sort as a dropdown instead of a segmented control",
		["sort_dismiss"] = "dismiss message for the sort dropdown",
		["loading"] = "show loading state instead of results",
		["loading_text"] = "text while loading (default \"Searching messages…\")",
		["has_more"] = "show a \"Load more\" footer when `load_more` is set",
		["loading_more"] = "show an inline spinner in place of \"Load more\"",
		["page"] = "current page (1-based) for numbered pagination footer",
		["per_page"] = "results per page for numbered pagination footer",
		["change"] = "message sent by `search-field` on edit (default \"query\")",
		["submit"] = "message sent by `search-field` on Enter",
		["clear"] = "message sent by `search-field` on Esc",
		["remove_token"] = "key sent when a filter chip × is clicked, default \"remove_token\": { remove_token = id }",
		["add_filter"] = "key sent by quick filters or filter dropdown, default \"add_filter\": { add_filter = id }",
		["sort_event"] = "key sent when sort changes, default \"sort\": { sort = id }",
		["jump"] = "key sent when Jump or a card is clicked (when `item.msg` is unset), default \"jump\": { jump = id }",
		["load_more"] = "message sent by the \"Load more\" footer button",
		["page_event"] = "key sent by pagination buttons (default \"page\")",
		["close"] = "message sent by the header close ×; hidden when unset",
		["empty_title"] = "empty-state heading",
		["empty_message"] = "empty-state subtitle",
		["empty_action"] = "optional empty-state button label",
		["empty_msg"] = "message sent by the empty-state button",
		["width"] = "fixed width in pixels",
		["height"] = "fixed height in pixels",
		["grow"] = "fill available space",
		["focus"] = "focus the search-field on appear",
		["to"] = "mod to send messages to, if not the drawing one",
	},
	styles = {
		[".search-results"] = {
			background = "background",
			border = "all",
			border_color = "border",
			radius = 10,
			gap = 0,
		},
		[".search-results-topbar"] = {
			padding = { 10, 14 },
			gap = 8,
			border = "bottom",
			border_color = "border",
		},
		[".search-results-title"] = { weight = "semibold", size = "large" },
		[".search-results-header"] = {
			padding = { 12, 14 },
			gap = 8,
			border = "bottom",
			border_color = "border",
		},
		[".search-results-tokens"] = { gap = 6 },
		[".search-results-token"] = {
			padding = { 2, 6, 2, 8 },
			gap = 4,
			radius = 999,
			background = "accent/10",
			border = "all",
			border_color = "accent/30",
			size = "small",
		},
		[".search-results-token-icon"] = { color = "accent", size = "small" },
		[".search-results-token-key"] = { color = "muted-foreground", font = "mono", size = "small" },
		[".search-results-token-value"] = { color = "accent", weight = "medium", size = "small" },
		[".search-results-token-remove"] = { padding = 2, radius = 999, color = "muted-foreground" },
		[".search-results-token-remove:hover"] = { background = "accent/20", color = "foreground" },
		[".search-results-quick"] = {
			padding = { 2, 8 },
			gap = 4,
			radius = 999,
			border = "all",
			border_color = "border",
			color = "muted-foreground",
			size = "small",
		},
		[".search-results-quick:hover"] = { background = "list-hover", color = "foreground" },
		[".search-results-quick:selected"] = { background = "accent/12", border_color = "accent/45", color = "accent" },
		[".search-results-meta-bar"] = { padding = { 8, 14 }, gap = 8, border = "bottom", border_color = "border", background = "muted/40" },
		[".search-results-count"] = { size = "small", color = "muted-foreground", weight = "medium" },
		[".search-results-list"] = { padding = 12, gap = 10 },
		[".search-results-card"] = {
			padding = 12,
			gap = 8,
			radius = 9,
			border = "all",
			border_color = "border",
			background = "card",
		},
		[".search-results-card:hover"] = { border_color = "muted-foreground/35" },
		[".search-results-card-head"] = { gap = 6 },
		[".search-results-channel-icon"] = { color = "muted-foreground", size = "small" },
		[".search-results-channel"] = { size = "small", weight = "medium", color = "foreground" },
		[".search-results-date"] = { size = "small", color = "muted-foreground" },
		[".search-results-jump"] = {
			padding = { 2, 8 },
			gap = 4,
			radius = 6,
			border = "all",
			border_color = "border",
			background = "background",
			size = "small",
			color = "muted-foreground",
		},
		[".search-results-jump:hover"] = { background = "list-hover", color = "foreground", border_color = "muted-foreground/35" },
		[".search-results-sender"] = { weight = "semibold", size = "small" },
		[".search-results-time"] = { size = "small", color = "muted-foreground" },
		[".search-results-snippet"] = { gap = 0 },
		[".search-results-snippet-text"] = { size = "small", color = "foreground" },
		[".search-results-highlight"] = {
			background = "accent/18",
			radius = 4,
			padding = { 0, 3 },
		},
		[".search-results-highlight-text"] = { size = "small", weight = "semibold", color = "accent" },
		[".search-results-meta"] = { gap = 6, padding = { 2, 0, 0, 0 } },
		[".search-results-chip"] = {
			padding = { 2, 7 },
			gap = 4,
			radius = 6,
			border = "all",
			border_color = "border",
			background = "background",
			size = "small",
			color = "muted-foreground",
		},
		[".search-results-reaction"] = {
			padding = { 1, 7 },
			gap = 4,
			radius = 999,
			border = "all",
			border_color = "border",
			background = "background",
			size = "small",
			color = "muted-foreground",
		},
		[".search-results-footer"] = {
			padding = { 10, 14 },
			gap = 8,
			border = "top",
			border_color = "border",
		},
	},
	example = {
		title = "Search",
		query = "rollout",
		tokens = EXAMPLE_TOKENS,
		results = EXAMPLE_RESULTS,
		total = 14,
		sort = "relevant",
		has_more = true,
		load_more = "load-more",
	},
	usage = [[local search_results = use "search-results"

search_results {
	title = "Search",
	query = state.query,
	tokens = state.tokens,
	results = state.results,
	total = state.total,
	sort = state.sort,
	has_more = state.has_more,
	load_more = "load-more",
	grow = true,
}
-- update: msg.msg == "query" updates state.query; msg.remove_token drops a chip;
-- msg.add_filter adds a filter; msg.sort changes order; msg.jump opens the message.]],

	build = function(props: Props)
		local results: { Result } = props.results or {}
		local tokens: { FilterToken } = props.tokens or {}
		local quick_filters: { QuickFilter } = props.quick_filters or {}
		local total = props.total or #results
		local sort = props.sort or "relevant"
		local remove_token_key = props.remove_token or "remove_token"
		local add_filter_key = props.add_filter or "add_filter"
		local sort_key = props.sort_event or "sort"
		local jump_key = props.jump or "jump"

		-- Optional title bar
		local topbar: any = false
		if props.title ~= nil or props.close ~= nil then
			topbar = ui.row {
				class = "search-results-topbar",
				align = "center",
				shrink = false,
				ui.icon { name = "search", tone = "muted" },
				ui.text { props.title or "Search", class = "search-results-title", truncate = true },
				ui.spacer(),
				props.close ~= nil and icon_button {
					icon = "close",
					tooltip = "Close",
					size = "small",
					msg = props.close,
					to = props.to,
				},
			}
		end

		-- Token chips & quick filter buttons
		local chip_nodes: { Element } = {}
		for index, token in tokens do
			local token_id = token.id or token.label or `{token.key or "filter"}-{index}`
			local icon = token.icon or (if token.key then TOKEN_ICONS[token.key] else nil)
			chip_nodes[#chip_nodes + 1] = ui.row {
				class = "search-results-token",
				align = "center",
				hug = true,
				shrink = false,
				icon and ui.icon { name = icon :: any, class = "search-results-token-icon" },
				if token.label ~= nil
					then ui.text { token.label, class = "search-results-token-value" }
					else ui.row {
						gap = "none",
						align = "center",
						token.key ~= nil and ui.text { `{token.key}:`, class = "search-results-token-key" },
						token.value ~= nil and ui.text { token.value, class = "search-results-token-value" },
					},
				ui.row {
					class = "search-results-token-remove",
					tooltip = "Remove filter",
					msg = { [remove_token_key] = token_id },
					to = props.to,
					ui.icon { name = "close", size = "small" },
				},
			}
		end

		if props.filter_options and #props.filter_options > 0 then
			chip_nodes[#chip_nodes + 1] = dropdown {
				icon = "filter",
				value = "Filter",
				open = props.filter_menu_open,
				toggle = props.filter_menu_toggle,
				dismiss = props.filter_menu_dismiss,
				event = add_filter_key,
				options = props.filter_options,
				width = 210,
				to = props.to,
			}
		end

		for _, qf in quick_filters do
			chip_nodes[#chip_nodes + 1] = ui.row {
				class = "search-results-quick",
				align = "center",
				hug = true,
				shrink = false,
				selected = qf.active == true,
				msg = if qf.msg ~= nil then qf.msg else { [add_filter_key] = qf.id },
				to = props.to,
				qf.icon and ui.icon { name = qf.icon :: any, size = "small" },
				ui.text { qf.label },
			}
		end

		local header = ui.column {
			class = "search-results-header",
			shrink = false,
			search_field {
				id = props.id or "search-results",
				value = props.query,
				placeholder = props.placeholder or "Search messages…",
				icon = true,
				grow = true,
				focus = props.focus,
				change = if props.change ~= nil then props.change else "query",
				submit = props.submit,
				cancel = props.clear,
				to = props.to,
			},
			#chip_nodes > 0 and ui.row {
				class = "search-results-tokens",
				align = "center",
				wrap = true,
				table.unpack(chip_nodes),
			},
		}

		-- Result count & sort control
		local count_label = if props.loading
			then "Searching…"
			elseif total == 0 then "No results"
			elseif total == 1 then "1 result"
			else `{total} results`

		local sort_control = if props.sort_toggle ~= nil
			then dropdown {
				icon = "sort-descending",
				selected = sort,
				options = SORT_OPTIONS,
				open = props.sort_open,
				toggle = props.sort_toggle,
				dismiss = props.sort_dismiss,
				event = sort_key,
				align = "end",
				width = 160,
				to = props.to,
			}
			else segmented {
				selected = sort,
				small = true,
				event = sort_key,
				options = SORT_OPTIONS,
				to = props.to,
			}

		local meta_bar = ui.row {
			class = "search-results-meta-bar",
			align = "center",
			wrap = true,
			shrink = false,
			ui.text { count_label, class = "search-results-count" },
			ui.spacer(),
			sort_control,
		}

		-- Body: loading, empty, or result cards
		local body: Element
		if props.loading then
			body = ui.column {
				grow = true,
				justify = "center",
				loading { block = true, text = props.loading_text or "Searching messages…" },
			}
		elseif #results == 0 then
			body = ui.column {
				grow = true,
				justify = "center",
				empty_state {
					icon = "search",
					title = props.empty_title or "No matching messages",
					message = props.empty_message or "Try different keywords or remove a filter token.",
					action = props.empty_action,
					msg = props.empty_msg,
					to = props.to,
				},
			}
		else
			local cards: { Element } = {}
			for _, item in results do
				local jump_msg = if item.msg ~= nil then item.msg else { [jump_key] = item.id }
				local needle = effective_highlight(item, props.query)

				local meta_nodes: { Element } = {}
				for _, att in item.attachments or {} do
					meta_nodes[#meta_nodes + 1] = ui.row {
						class = "search-results-chip",
						align = "center",
						hug = true,
						shrink = false,
						ui.icon { name = attachment_icon(att.kind) :: any, size = "small" },
						ui.text { att.name, truncate = true },
						att.detail ~= nil and ui.text { `· {att.detail}`, tone = "muted", wrap = false },
					}
				end
				for _, rxn in item.reactions or {} do
					meta_nodes[#meta_nodes + 1] = ui.row {
						class = "search-results-reaction",
						align = "center",
						hug = true,
						shrink = false,
						ui.text { rxn.emoji },
						ui.text { tostring(rxn.count or 1) },
					}
				end
				if item.replies and item.replies > 0 then
					meta_nodes[#meta_nodes + 1] = ui.row {
						class = "search-results-chip",
						align = "center",
						hug = true,
						shrink = false,
						ui.icon { name = "messages-square", size = "small" },
						ui.text { if item.replies == 1 then "1 reply" else `{item.replies} replies` },
					}
				end

				local channel_label = if item.channel ~= nil
					and (item.channel_kind == nil or item.channel_kind == "public" or item.channel_kind == "private")
					and string.sub(item.channel, 1, 1) == "#"
					then string.sub(item.channel, 2)
					else item.channel

				cards[#cards + 1] = ui.column {
					class = "search-results-card",
					shrink = false,
					msg = jump_msg,
					to = props.to,
					ui.row {
						class = "search-results-card-head",
						align = "center",
						item.channel ~= nil and ui.icon {
							name = channel_icon(item.channel_kind) :: any,
							class = "search-results-channel-icon",
						},
						channel_label ~= nil and ui.text { channel_label, class = "search-results-channel", truncate = true },
						item.date ~= nil and ui.text {
							if item.channel ~= nil then `· {item.date}` else item.date,
							class = "search-results-date",
							wrap = false,
						},
						ui.spacer(),
						ui.row {
							class = "search-results-jump",
							align = "center",
							shrink = false,
							msg = jump_msg,
							to = props.to,
							tooltip = "Jump to message",
							ui.text { "Jump" },
							ui.icon { name = "arrow-up-right", size = "small" },
						},
					},
					ui.row {
						align = "start",
						gap = "normal",
						avatar {
							name = item.author,
							src = item.avatar,
							color = item.color,
							size = "normal",
							shape = "circle",
							letters = 2,
						},
						ui.column {
							grow = true,
							gap = "small",
							ui.row {
								align = "center",
								gap = "small",
								ui.text { item.author, class = "search-results-sender", truncate = true },
								item.time ~= nil and ui.text { item.time, class = "search-results-time", wrap = false },
							},
							highlighted_snippet(item.snippet, needle),
							#meta_nodes > 0 and ui.row {
								class = "search-results-meta",
								align = "center",
								wrap = true,
								table.unpack(meta_nodes),
							},
						},
					},
				}
			end

			body = ui.column {
				class = "search-results-list",
				grow = true,
				scroll = true,
				table.unpack(cards),
			}
		end

		-- Optional footer: Load more or Pagination
		local footer: any = false
		if not props.loading and #results > 0 then
			if props.has_more and props.load_more ~= nil then
				footer = ui.row {
					class = "search-results-footer",
					align = "center",
					justify = "between",
					shrink = false,
					ui.text { `Showing {#results} of {total}`, class = "search-results-count" },
					if props.loading_more
						then loading { text = "Loading more…" }
						else ui.button {
							"Load more",
							small = true,
							variant = "outline",
							msg = props.load_more,
							to = props.to,
						},
				}
			elseif props.page ~= nil and props.per_page ~= nil and total > props.per_page then
				footer = ui.row {
					class = "search-results-footer",
					align = "center",
					shrink = false,
					pagination {
						page = props.page,
						total = total,
						per_page = props.per_page,
						noun = "results",
						summary = false,
						window = 5,
						event = props.page_event or "page",
						to = props.to,
					},
				}
			end
		end

		return ui.column {
			class = "search-results",
			width = props.width,
			height = props.height,
			grow = props.grow,
			topbar,
			header,
			meta_bar,
			body,
			footer,
		}
	end,
}
