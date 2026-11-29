-- Inline mention chips for users, self-mentions, broadcasts, channels, and
-- message permalinks. Click any chip to see what it targets.
local mention_chip = use "mention-chip"

type State = {
	selected: string?,
}

return mod<<State>> {
	init = function(previous)
		return previous or { selected = nil }
	end,

	update = function(state, msg)
		if type(msg) == "table" and msg.pick then
			state.selected = msg.pick
		end
	end,

	view = function(state)
		return ui.column {
			gap = "normal",
			ui.row {
				gap = "small",
				align = "center",
				wrap = true,
				ui.text { "Looping in", size = "small" },
				mention_chip {
					kind = "user",
					label = "maya",
					avatar = "demos/scan.jpg",
					msg = { pick = "User: @maya" },
					tooltip = "Maya Lin · Staff Engineer",
				},
				ui.text { "and", size = "small" },
				mention_chip {
					kind = "user",
					label = "you",
					highlight = true,
					msg = { pick = "Self mention: @you" },
					tooltip = "Mentioned you",
				},
				ui.text { "about the rollout in", size = "small" },
				mention_chip {
					kind = "channel",
					label = "release-ops",
					msg = { pick = "Channel: #release-ops" },
					tooltip = "Jump to #release-ops",
				},
			},
			ui.row {
				gap = "small",
				align = "center",
				wrap = true,
				mention_chip {
					kind = "broadcast",
					label = "here",
					msg = { pick = "Broadcast: @here" },
					tooltip = "Notifies active members in this channel",
				},
				mention_chip {
					kind = "broadcast",
					label = "channel",
					msg = { pick = "Broadcast: @channel" },
					tooltip = "Notifies everyone in this channel",
				},
				mention_chip {
					kind = "link",
					label = "#design-systems · Yesterday 4:10 PM",
					msg = { pick = "Permalink: #design-systems message" },
					tooltip = "Jump to linked message",
				},
			},
			state.selected and ui.text { `Clicked -> {state.selected}`, size = "small", tone = "muted" },
		}
	end,
}
