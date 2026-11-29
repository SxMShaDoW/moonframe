-- Interactive in-channel poll card: question heading, subtitle ("Select one" /
-- "Select multiple" / "Anonymous"), option rows with proportional progress bar
-- fill, vote count & percentage, check/radio indicator, voter `avatar-stack`,
-- total votes + time remaining / closed badge, and optional "End poll" /
-- "Show results" actions.

local avatar_stack = use "avatar-stack"

type Voter = {
	name: string,
	src: string?,
}

type Option = {
	id: string?,
	label: string,
	votes: number?,
	voted: boolean?,
	voters: { Voter }?,
	msg: any,
}

type Props = {
	question: string,
	subtitle: string?,
	options: { Option },
	multiple: boolean?,
	anonymous: boolean?,
	closed: boolean?,
	show_results: boolean?,
	total_votes: number?,
	remaining: string?,
	event: string?,
	end_poll: any,
	toggle_results: any,
	width: number?,
	to: string?,
}

local function default_subtitle(props: Props): string
	local mode = if props.multiple then "Select multiple" else "Select one"
	if props.anonymous then
		return `{mode} · Anonymous`
	end
	return mode
end

local function indicator(multiple: boolean, voted: boolean): Element
	if multiple then
		return ui.row {
			class = "poll-card-check",
			width = 16,
			height = 16,
			shrink = false,
			align = "center",
			justify = "center",
			selected = voted,
			voted and ui.icon { name = "check", size = "small" },
		}
	end
	return ui.row {
		class = "poll-card-radio",
		width = 16,
		height = 16,
		shrink = false,
		align = "center",
		justify = "center",
		selected = voted,
		voted and ui.row { class = "poll-card-radio-dot", width = 8, height = 8 },
	}
end

return component {
	title = "Poll Card",
	category = "Data",
	icon = "list-checks",
	description = "Interactive in-channel poll card with proportional vote bars, single or multiple choice indicators, voter avatar stacks, and results/end controls.",
	when = "In-channel voting or quick team decisions inside a chat message. For a form setting with one choice use `radio-group`; for independent form toggles use `checkbox`.",
	props = {
		["question"] = "the poll question heading",
		["subtitle"] = "muted line under the question (defaults to \"Select one\" / \"Select multiple\", plus \"· Anonymous\" when `anonymous` is true)",
		["options"] = "list of { id?, label, votes?, voted?, voters? ({ name, src? }), msg? }",
		["multiple"] = "true allows multiple selections (checkbox indicator); false uses radio buttons",
		["anonymous"] = "hides voter avatar stacks and marks the default subtitle anonymous",
		["closed"] = "true ends voting, shows a \"Closed\" badge, and highlights the leading option(s)",
		["show_results"] = "explicitly show (`true`) or hide (`false`) proportional bars and percentages while open; nil shows them automatically once the user has voted",
		["total_votes"] = "override the displayed total vote count (defaults to the sum of option votes)",
		["remaining"] = "time remaining label in the footer, e.g. \"2h left\"",
		["event"] = "message key sent when an option is clicked (default \"vote\": { vote = id })",
		["end_poll"] = "message sent by the optional \"End poll\" button",
		["toggle_results"] = "message sent by the optional \"Show results\" / \"Hide results\" button",
		["width"] = "card width in pixels (default 380)",
		["to"] = "mod to send messages to, if not the drawing one",
	},
	styles = {
		[".poll-card"] = {
			background = "background",
			border = "all",
			border_color = "border",
			radius = 12,
			padding = 14,
			gap = 10,
		},
		[".poll-card-question"] = { weight = "semibold", color = "foreground" },
		[".poll-card-subtitle"] = { size = "small", color = "muted-foreground" },
		[".poll-card-options"] = { gap = 6 },
		[".poll-card-option"] = {
			radius = 8,
			border = "all",
			border_color = "border",
			background = "background",
			clip = true,
		},
		[".poll-card-option:hover"] = { border_color = "muted-foreground/45" },
		[".poll-card-option:selected"] = { border_color = "accent/60" },
		[".poll-card-option-closed"] = { border_color = "border" },
		[".poll-card-option-inner"] = { padding = { 8, 10 }, gap = 8 },
		[".poll-card-fill"] = {
			background = "muted-foreground/12",
			transition = "fade fast ease-out",
		},
		[".poll-card-fill-voted"] = {
			background = "accent/16",
			transition = "fade fast ease-out",
		},
		[".poll-card-radio"] = {
			radius = 999,
			border = "all",
			border_color = "muted-foreground/50",
			background = "background",
		},
		[".poll-card-radio:selected"] = { border_color = "accent" },
		[".poll-card-radio-dot"] = { radius = 999, background = "accent" },
		[".poll-card-check"] = {
			radius = 4,
			border = "all",
			border_color = "muted-foreground/50",
			background = "background",
			color = "accent-foreground",
		},
		[".poll-card-check:selected"] = { background = "accent", border_color = "accent" },
		[".poll-card-label"] = { size = "small", color = "foreground" },
		[".poll-card-label-voted"] = { weight = "semibold" },
		[".poll-card-count"] = { size = "small", color = "muted-foreground" },
		[".poll-card-pct"] = { size = "small", font = "mono", weight = "medium", color = "foreground" },
		[".poll-card-footer"] = { padding = { top = 2 }, gap = 8 },
		[".poll-card-meta"] = { size = "small", color = "muted-foreground" },
	},
	example = {
		question = "Where should we host Friday's design review?",
		multiple = false,
		remaining = "3h left",
		options = {
			{
				id = "huddle",
				label = "Main voice huddle",
				votes = 7,
				voted = true,
				voters = { { name = "Maya Lin" }, { name = "Devon Park" }, { name = "Samir Patel" } },
			},
			{
				id = "room",
				label = "Studio B conference room",
				votes = 4,
				voters = { { name = "Elena Vance" }, { name = "Noah Brooks" } },
			},
			{
				id = "async",
				label = "Async Loom + thread",
				votes = 2,
				voters = { { name = "Aria Chen" } },
			},
		},
		toggle_results = "toggle-results",
		end_poll = "end-poll",
	},
	usage = [[local poll_card = use "poll-card"

poll_card {
	question = "Ship v1.8 on Thursday?",
	multiple = false,
	closed = state.closed,
	show_results = state.show_results,
	remaining = "2h left",
	options = state.options,
	event = "vote",
	toggle_results = "toggle-results",
	end_poll = "end-poll",
}]],

	build = function(props: Props)
		local width = props.width or 380
		local event = props.event or "vote"
		local closed = props.closed == true
		local multiple = props.multiple == true
		local anonymous = props.anonymous == true

		local sum_votes = 0
		local max_votes = 0
		local has_voted = false
		for _, option in props.options do
			local votes = math.max(0, option.votes or 0)
			sum_votes += votes
			if votes > max_votes then
				max_votes = votes
			end
			if option.voted then
				has_voted = true
			end
		end

		local reveal = closed or (if props.show_results ~= nil then props.show_results else has_voted)
		local total = if props.total_votes ~= nil then props.total_votes else sum_votes
		local vote_word = if total == 1 then "vote" else "votes"

		local rows: { Element } = {}
		for index, option in props.options do
			local id = option.id or option.label
			local votes = math.max(0, option.votes or 0)
			local voted = option.voted == true
			local fraction = if sum_votes > 0 then math.clamp(votes / sum_votes, 0, 1) else 0
			local pct = if sum_votes > 0 then math.floor(fraction * 100 + 0.5) else 0
			local winner = closed and max_votes > 0 and votes == max_votes
			local highlight_bar = voted or winner

			local show_avatars = reveal and not anonymous and option.voters ~= nil and #option.voters > 0
			local option_msg = if closed then nil else (option.msg or { [event] = id })

			local option_classes = { "poll-card-option" }
			if closed then
				table.insert(option_classes, "poll-card-option-closed")
			end

			rows[index] = ui.row {
				class = option_classes,
				selected = voted,
				msg = option_msg,
				to = props.to,
				cursor = if option_msg ~= nil then "pointer" else nil,
				(reveal and fraction > 0) and ui.row {
					class = if highlight_bar then "poll-card-fill-voted" else "poll-card-fill",
					area = { left = 0, top = 0, width = fraction, height = 1 },
				},
				ui.row {
					class = "poll-card-option-inner",
					grow = true,
					align = "center",
					indicator(multiple, voted),
					ui.row {
						grow = true,
						ui.text {
							option.label,
							class = if highlight_bar then { "poll-card-label", "poll-card-label-voted" } else "poll-card-label",
							wrap = true,
						},
					},
					show_avatars and avatar_stack {
						people = option.voters :: { any },
						count = votes,
						most = 3,
						size = "small",
					},
					(reveal and not show_avatars) and ui.text { tostring(votes), class = "poll-card-count" },
					reveal and ui.text { `{pct}%`, class = "poll-card-pct" },
				},
			}
		end

		local footer_meta = `{total} {vote_word}`
		if closed then
			footer_meta ..= " · Poll closed"
		elseif props.remaining then
			footer_meta ..= ` · {props.remaining}`
		end

		return ui.column {
			class = "poll-card",
			width = width,
			hug = true,
			shrink = false,
			ui.column {
				gap = "none",
				ui.row {
					align = "start",
					gap = "small",
					ui.row { grow = true, ui.text { props.question, class = "poll-card-question", wrap = true } },
					closed and ui.badge { "Closed", tone = "muted" },
				},
				ui.text { props.subtitle or default_subtitle(props), class = "poll-card-subtitle" },
			},
			ui.column {
				class = "poll-card-options",
				table.unpack(rows),
			},
			ui.row {
				class = "poll-card-footer",
				align = "center",
				ui.text { footer_meta, class = "poll-card-meta" },
				ui.spacer(),
				(not closed and props.toggle_results ~= nil) and ui.button {
					if reveal then "Hide results" else "Show results",
					small = true,
					variant = "ghost",
					msg = props.toggle_results,
					to = props.to,
				},
				(not closed and props.end_poll ~= nil) and ui.button {
					"End poll",
					small = true,
					variant = "outline",
					msg = props.end_poll,
					to = props.to,
				},
			},
		}
	end,
}
