//! A chat's "latest message" button: the column says when it leaves or
//! reaches its end, and goes back to its end each time it is asked.

use super::*;

const CHAT: &str = r##"
return mod {
	init = function()
		return { log = "", seq = 0 }
	end,
	update = function(state, msg)
		if msg == "latest" then
			state.seq += 1
			state.jump = { seq = state.seq }
		else
			logged(state, `{msg.msg} {msg.at_end}`)
		end
	end,
	view = function(state)
		local lines = {}
		for i = 1, 30 do
			table.insert(lines, ui.row { height = 40, shrink = false, ui.text { `message {i}` } })
		end
		return shell(state, ui.column {
			ui.row { class = "latest", msg = "latest", ui.text { "Latest" } },
			ui.column { class = "chat", height = 200, gap = "none", scroll = true,
				at_end = "end", scroll_end = state.jump, table.unpack(lines) },
		})
	end,
}
"##;

#[gpui_kit::test]
fn a_column_says_when_it_leaves_its_end_and_goes_back_when_asked(cx: &mut TestAppContext) {
    let mut window = open(cx, CHAT);
    assert_eq!(window.log(), "|end false");
    window.wheel("chat", 2000.0);
    assert_eq!(window.log(), "|end false|end true");
    window.wheel("chat", -300.0);
    assert_eq!(window.log(), "|end false|end true|end false");
    window.click("latest");
    assert_eq!(window.log(), "|end false|end true|end false|end true");
    // Asked again, with a new value, after scrolling up once more.
    window.wheel("chat", -300.0);
    window.click("latest");
    assert_eq!(
        window.log(),
        "|end false|end true|end false|end true|end false|end true"
    );
}

/// A button that asks with `scroll_end = 1` and clears it once there.
const CLEARS: &str = r##"
return mod {
	init = function()
		return { log = "" }
	end,
	update = function(state, msg)
		if msg == "latest" then
			state.jump = 1
		elseif msg.at_end then
			state.jump = nil
			logged(state, "end")
		else
			logged(state, "up")
		end
	end,
	view = function(state)
		local lines = {}
		for i = 1, 30 do
			table.insert(lines, ui.row { height = 40, shrink = false, ui.text { `message {i}` } })
		end
		return shell(state, ui.column {
			ui.row { class = "latest", msg = "latest", ui.text { "Latest" } },
			ui.column { class = "chat", height = 200, gap = "none", scroll = true,
				at_end = "end", scroll_end = state.jump, table.unpack(lines) },
		})
	end,
}
"##;

#[gpui_kit::test]
fn a_request_cleared_and_made_again_goes_again(cx: &mut TestAppContext) {
    let mut window = open(cx, CLEARS);
    window.click("latest");
    assert_eq!(window.log(), "|up|end");
    window.wheel("chat", -300.0);
    window.click("latest");
    assert_eq!(window.log(), "|up|end|up|end");
}

const LIST_CHAT: &str = r##"
return mod {
	init = function()
		return { log = "", seq = 0, count = 40 }
	end,
	update = function(state, msg)
		if msg == "latest" then
			state.seq += 1
			state.jump = { seq = state.seq }
		elseif msg == "add" then
			state.count += 1
		else
			logged(state, `{msg.msg} {msg.at_end}`)
		end
	end,
	view = function(state)
		return shell(state, ui.column {
			ui.row {
				ui.row { class = "latest", msg = "latest", ui.text { "Latest" } },
				ui.row { class = "add", msg = "add", ui.text { "Add" } },
			},
			ui.column {
				class = "chat-list",
				height = 200,
				ui.list {
					count = state.count,
					row_height = 40,
					follow = true,
					at_end = "end",
					scroll_end = state.jump,
					row = function(i)
						return ui.row { height = 40, ui.text { `message {i}` } }
					end,
				},
			},
		})
	end,
}
"##;

#[gpui_kit::test]
fn a_list_follows_new_rows_and_reports_at_end_and_scroll_end(cx: &mut TestAppContext) {
    let mut window = open(cx, LIST_CHAT);
    // `follow = true` starts at the bottom and stays there as rows arrive.
    assert_eq!(window.log(), "|end true");
    window.click("add");
    assert_eq!(window.log(), "|end true");
    // Scrolling up leaves the end and stops following.
    window.wheel("chat-list", -400.0);
    assert_eq!(window.log(), "|end true|end false");
    window.click("add");
    assert_eq!(window.log(), "|end true|end false");
    // `scroll_end` jumps back to the bottom.
    window.click("latest");
    assert_eq!(window.log(), "|end true|end false|end true");
}

const LIST_HISTORY: &str = r##"
return mod {
	init = function()
		local items = {}
		for i = 1, 40 do
			items[i] = `m{i}`
		end
		return { log = "", items = items, next_old = 0 }
	end,
	update = function(state, msg)
		if msg == "prepend" then
			local older = {}
			for i = 1, 50 do
				state.next_old += 1
				older[i] = `old{state.next_old}`
			end
			for _, id in state.items do
				table.insert(older, id)
			end
			state.items = older
		else
			logged(state, `{msg.msg} {msg.at_end}`)
		end
	end,
	view = function(state)
		return shell(state, ui.column {
			ui.row { class = "prepend", msg = "prepend", ui.text { "Load older" } },
			ui.column {
				class = "chat-list",
				height = 200,
				ui.list {
					count = #state.items,
					row_height = 40,
					follow = true,
					at_end = "end",
					row = function(i)
						local id = state.items[i]
						return ui.row { key = id, height = 40, ui.text { id } }
					end,
				},
			},
		})
	end,
}
"##;

#[gpui_kit::test]
fn prepending_history_while_scrolled_up_does_not_jump_to_bottom(cx: &mut TestAppContext) {
    let mut window = open(cx, LIST_HISTORY);
    assert_eq!(window.log(), "|end true");
    // Scroll up above the bottom, then prepend a large page of older keyed
    // messages (2000 px > previous max_offset 1400 px).
    window.wheel("chat-list", -400.0);
    assert_eq!(window.log(), "|end true|end false");
    window.click("prepend");
    // Reader stays above the bottom instead of jumping to the newest message.
    assert_eq!(window.log(), "|end true|end false");
}
