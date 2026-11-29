-- Interactive embed cards: a link unfurl with fields, thumbnail, dismiss
-- button and actions, plus a hero-image embed. Click links or buttons to see
-- what messages fire.
local embed_card = use "embed-card"

type State = {
	dismissed: boolean,
	last: string?,
}

return mod<<State>> {
	init = function(previous)
		return previous or { dismissed = false, last = nil }
	end,

	update = function(state, msg)
		if msg == "dismiss" then
			state.dismissed = true
			state.last = "Dismissed unfurl"
		elseif msg == "restore" then
			state.dismissed = false
			state.last = "Restored unfurl"
		elseif msg == "approve" then
			state.last = "Clicked: Approve PR"
		elseif msg == "diff" then
			state.last = "Clicked: View diff"
		elseif type(msg) == "table" and msg.url then
			state.last = `Opened {msg.url}`
		end
	end,

	view = function(state)
		return ui.column {
			gap = "normal",
			if state.dismissed
				then ui.row {
					align = "center",
					gap = "small",
					ui.text { "Link preview hidden.", size = "small", tone = "muted" },
					ui.button { "Restore", small = true, variant = "outline", msg = "restore" },
				}
				else embed_card {
					color = "#6366f1",
					site = { name = "GitHub", icon = "github" },
					author = { name = "Elena Vance" },
					title = "feat(embeds): rich link unfurls and inline media grids (#284)",
					url = "https://github.com/moonframehq/moonframe/pull/284",
					description = "Adds left-accent embed cards, adaptive 1-4+ media grids, scrubbable audio clips, interactive polls, and mention chips.",
					thumbnail = "demos/scan.jpg",
					fields = {
						{ name = "Status", value = "Checks passing", inline = true },
						{ name = "Reviewers", value = "2 approved", inline = true },
						{ name = "Diff", value = "+640 / -18", inline = true },
					},
					footer = "moonframehq/moonframe",
					timestamp = "Today at 14:22",
					dismiss = "dismiss",
					ui.button { "Approve", small = true, variant = "primary", msg = "approve" },
					ui.button { "View diff", small = true, variant = "outline", msg = "diff" },
				},
			embed_card {
				color = "#10b981",
				site = { name = "Design Review", icon = "sparkles" },
				title = "Q4 Mobile Navigation Exploration",
				url = "https://design.example.com/q4-nav",
				description = "Updated motion curves and light/dark token contrast for the bottom sheet.",
				image = "demos/scan.jpg",
				image_height = 120,
				footer = "Figma · Shared in #design-systems",
				timestamp = "12m ago",
			},
			state.last and ui.text { state.last, size = "small", tone = "muted" },
		}
	end,
}
