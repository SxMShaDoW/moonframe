-- A right-side people directory panel grouping `member-row` entries into
-- collapsible sections by role or status (e.g. "Online — 12", "Offline — 34",
-- or "Admins", "Members"), with an optional `search-field` filter and an
-- "Invite people" action button.

local member_row = use "member-row"
local search_field = use "search-field"

type Member = {
	id: string?,
	name: string,
	handle: string?,
	src: string?,
	avatar_color: string?,
	avatar_shape: string?,
	status: string?,
	color: string?,
	badge: string?,
	badge_tone: string?,
	emoji: string?,
	status_text: string?,
	activity: string?,
	group: string?,
	msg: any,
	context: any,
	actions: { any }?,
}

type Group = {
	id: string?,
	title: string,
	count: number?,
	collapsed: boolean?,
	members: { Member },
}

type Props = {
	title: string?,
	groups: { Group }?,
	members: { Member }?,
	collapsed: { [string]: boolean }?,
	selected: string?,
	query: string?,
	search: any,
	search_cancel: any,
	search_id: string?,
	search_placeholder: string?,
	select_event: string?,
	context_event: string?,
	toggle_event: string?,
	invite: any,
	invite_label: string?,
	compact: boolean?,
	ring_color: string?,
	width: number?,
	grow: boolean?,
	to: string?,
}

local function is_offline(status: string?): boolean
	return status == nil or status == "offline" or status == "invisible"
end

local function matches_query(member: Member, query: string): boolean
	if query == "" then
		return true
	end
	local haystack = string.lower(
		`{member.name} {member.handle or ""} {member.badge or ""} {member.status_text or ""} {member.activity or ""}`
	)
	return string.find(haystack, query, 1, true) ~= nil
end

-- Build groups from either explicit `groups` or a flat `members` list.
local function build_groups(props: Props): { Group }
	if props.groups ~= nil then
		return props.groups
	end
	local members: { Member } = props.members or {}
	local has_named_group = false
	for _, m in members do
		if m.group ~= nil and m.group ~= "" then
			has_named_group = true
			break
		end
	end
	if has_named_group then
		local order: { string } = {}
		local titles: { [string]: string } = {}
		local buckets: { [string]: { Member } } = {}
		for _, m in members do
			local title = if m.group and m.group ~= "" then m.group else "Members"
			local key = string.lower(title)
			if buckets[key] == nil then
				buckets[key] = {}
				titles[key] = title
				table.insert(order, key)
			end
			table.insert(buckets[key], m)
		end
		local result: { Group } = {}
		for _, key in order do
			table.insert(result, { id = key, title = titles[key], members = buckets[key] })
		end
		return result
	end
	local online: { Member } = {}
	local offline: { Member } = {}
	for _, m in members do
		if is_offline(m.status) then
			table.insert(offline, m)
		else
			table.insert(online, m)
		end
	end
	local result: { Group } = {}
	if #online > 0 then
		table.insert(result, { id = "online", title = "Online", members = online })
	end
	if #offline > 0 then
		table.insert(result, { id = "offline", title = "Offline", members = offline })
	end
	return result
end

local EXAMPLE_GROUPS: { any } = {
	{
		id = "admins",
		title = "Admins",
		members = {
			{ id = "maya", name = "Maya Lin", status = "online", color = "#8b7cf6", badge = "Admin", emoji = "🎨", status_text = "Design review" },
		},
	},
	{
		id = "online",
		title = "Online",
		members = {
			{ id = "sam", name = "Sam Okafor", status = "in-call", activity = "In #standup huddle" },
			{ id = "priya", name = "Priya Patel", status = "away", status_text = "Grabbing coffee" },
			{ id = "bot", name = "Deploy Bot", status = "online", badge = "BOT", badge_tone = "muted" },
		},
	},
	{
		id = "offline",
		title = "Offline",
		members = {
			{ id = "dan", name = "Daniel Reyes", status = "offline", handle = "@dreyes" },
		},
	},
}

return component {
	title = "Member List",
	category = "Lists",
	icon = "users",
	description = "A right-side people directory grouping member rows into collapsible sections by role or status, with optional live search and an Invite people action.",
	when = "Show who is in a channel, workspace or team alongside a conversation. Pass `groups` for role sections (Admins, Members) or flat `members` to auto-group into Online and Offline. Use `member-row` for a standalone row.",
	props = {
		["title"] = "optional header title (e.g. \"Members\")",
		["groups"] = "collapsible sections: { { id?, title, count?, collapsed?, members = { Member } } }",
		["members"] = "flat member list, auto-grouped by each member's `group` field or into Online / Offline when `groups` is omitted",
		["collapsed"] = "map of `{ [group_id] = true }` for collapsed sections",
		["selected"] = "id (or name) of the selected member",
		["query"] = "current search filter text; filters displayed members client-side",
		["search"] = "message sent by the search field on edit (with `value`); omit to hide the search box",
		["search_cancel"] = "message sent on Escape in the search box",
		["search_id"] = "input id for the search field (default \"member-list-search\")",
		["search_placeholder"] = "placeholder for the search box (default \"Search members…\")",
		["select_event"] = "message key sent when a member is clicked (default \"select\": `{ select = id }`)",
		["context_event"] = "message key sent on right-click (default \"context\": `{ context = id }`)",
		["toggle_event"] = "message key sent when a section heading is clicked (default \"toggle\": `{ toggle = id }`)",
		["invite"] = "message sent by the Invite people button; omit to hide the button",
		["invite_label"] = "label on the invite button (default \"Invite people\")",
		["compact"] = "use compact 24px member rows",
		["ring_color"] = "cutout ring colour passed to each member row (default \"sidebar\")",
		["width"] = "panel width in pixels (default 260 when `grow` is unset)",
		["grow"] = "fill the parent's width instead of using a fixed width",
		["to"] = "mod to send messages to, if not the drawing one",
	},
	styles = {
		[".member-list"] = {
			background = "sidebar",
			border = "left",
			border_color = "border",
			gap = 0,
		},
		[".member-list-header"] = {
			padding = { 10, 12, 6, 12 },
			gap = 8,
		},
		[".member-list-title"] = {
			weight = "semibold",
		},
		[".member-list-total"] = {
			size = "small",
			color = "muted-foreground",
		},
		[".member-list-search"] = {
			padding = { 4, 10, 8, 10 },
		},
		[".member-list-body"] = {
			padding = { 4, 6, 10, 6 },
			gap = 8,
		},
		[".member-list-section-head"] = {
			padding = { 4, 6 },
			radius = 6,
			gap = 4,
			color = "muted-foreground",
		},
		[".member-list-section-head:hover"] = {
			color = "foreground",
			background = "list-hover",
		},
		[".member-list-section-title"] = {
			size = "small",
			weight = "semibold",
			color = "muted-foreground",
		},
		[".member-list-section-chevron"] = {
			size = "small",
			color = "muted-foreground/70",
		},
		[".member-list-empty"] = {
			padding = { 20, 12 },
			size = "small",
			color = "muted-foreground",
		},
		[".member-list-footer"] = {
			padding = { 8, 10 },
			border = "top",
			border_color = "border",
		},
	},
	example = {
		title = "Members",
		groups = EXAMPLE_GROUPS,
		selected = "maya",
		search = "search",
		invite = "invite",
	},
	usage = [[local member_list = use "member-list"

member_list {
	title = "Members",
	groups = state.groups,
	collapsed = state.collapsed,
	selected = state.selected,
	query = state.query,
	search = "search",
	search_cancel = "clear-search",
	invite = "invite",
}]],

	build = function(props: Props)
		local groups = build_groups(props)
		local query = string.lower(props.query or "")
		local collapsed_map: { [string]: boolean } = props.collapsed or {}
		local select_event = props.select_event or "select"
		local context_event = props.context_event or "context"
		local toggle_event = props.toggle_event or "toggle"
		local ring_color = props.ring_color or "sidebar"

		local total_members = 0
		local shown_members = 0
		local sections: { Element } = {}

		for _, group in groups do
			local group_id = group.id or group.title
			total_members += group.count or #group.members

			local visible: { Member } = {}
			for _, member in group.members do
				if matches_query(member, query) then
					table.insert(visible, member)
				end
			end

			if query == "" or #visible > 0 then
				shown_members += #visible
				local is_collapsed = (if collapsed_map[group_id] ~= nil
					then collapsed_map[group_id] == true
					else group.collapsed == true) and query == ""
				local display_count = if query == "" and group.count ~= nil then group.count else #visible
				local heading_text = `{string.upper(group.title)} — {display_count}`

				local rows: { Element } = {}
				if not is_collapsed then
					for _, member in visible do
						local key = member.id or member.name
						table.insert(
							rows,
							member_row {
								name = member.name,
								handle = member.handle,
								src = member.src,
								avatar_color = member.avatar_color,
								avatar_shape = member.avatar_shape,
								status = member.status,
								color = member.color,
								badge = member.badge,
								badge_tone = member.badge_tone,
								emoji = member.emoji,
								status_text = member.status_text,
								activity = member.activity,
								size = if props.compact then "compact" else "normal",
								selected = props.selected ~= nil and props.selected == key,
								ring_color = ring_color,
								msg = if member.msg ~= nil then member.msg else { [select_event] = key },
								context = if member.context ~= nil then member.context else { [context_event] = key },
								to = props.to,
								actions = member.actions,
							}
						)
					end
				end

				table.insert(
					sections,
					ui.column {
						gap = "none",
						shrink = false,
						ui.row {
							class = "member-list-section-head",
							align = "center",
							msg = { [toggle_event] = group_id },
							to = props.to,
							ui.icon {
								name = (if is_collapsed then "chevron-right" else "chevron-down") :: any,
								class = "member-list-section-chevron",
							},
							ui.text { heading_text, class = "member-list-section-title", truncate = true },
						},
						not is_collapsed and #rows > 0 and ui.column {
							gap = "none",
							shrink = false,
							table.unpack(rows),
						},
					}
				)
			end
		end

		if shown_members == 0 then
			table.insert(
				sections,
				ui.row {
					justify = "center",
					ui.text {
						if query ~= "" then "No members match" else "No members yet",
						class = "member-list-empty",
					},
				}
			)
		end

		return ui.column {
			class = "member-list",
			width = if props.grow then nil else props.width or 260,
			grow = props.grow,
			props.title ~= nil and ui.row {
				class = "member-list-header",
				align = "center",
				shrink = false,
				ui.text { props.title, class = "member-list-title", truncate = true },
				ui.text { tostring(total_members), class = "member-list-total" },
			},
			props.search ~= nil and ui.row {
				class = "member-list-search",
				shrink = false,
				search_field {
					id = props.search_id or "member-list-search",
					value = props.query,
					placeholder = props.search_placeholder or "Search members…",
					change = props.search,
					cancel = props.search_cancel,
					icon = true,
					grow = true,
					to = props.to,
				},
			},
			ui.column {
				class = "member-list-body",
				grow = true,
				scroll = true,
				table.unpack(sections),
			},
			props.invite ~= nil and ui.row {
				class = "member-list-footer",
				shrink = false,
				ui.button {
					props.invite_label or "Invite people",
					icon = "user-plus",
					variant = "outline",
					small = true,
					msg = props.invite,
					to = props.to,
				},
			},
		}
	end,
}
