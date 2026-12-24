-- Rex configuration, migrated from WezTerm (the base), tmux, zellij, Ghostty and kitty.
-- Where sources disagreed on a key, the chosen one is written and the others are left out.

-- WezTerm ---------------------------------------------------------------------
-- Leader: ctrl+space (shared with the tmux prefix below)
rex.bind("f11", "client.window.fullscreen.toggle")
rex.bind("ctrl+space>space", "pane.send_key", { key = "ctrl+space" })
rex.bind("ctrl+space>h", "pane.focus", { direction = "left" })
rex.bind("ctrl+space>l", "pane.focus", { direction = "right" })
rex.bind("ctrl+space>k", "pane.focus", { direction = "up" })
rex.bind("ctrl+space>j", "pane.focus", { direction = "down" })
rex.bind("ctrl+space>shift+h", "pane.resize", { direction = "left", amount = 5 })
rex.bind("ctrl+space>shift+l", "pane.resize", { direction = "right", amount = 5 })
rex.bind("ctrl+space>shift+k", "pane.resize", { direction = "up", amount = 5 })
rex.bind("ctrl+space>shift+j", "pane.resize", { direction = "down", amount = 5 })
rex.bind("ctrl+space>-", "pane.split", { direction = "down" })
rex.bind("ctrl+space>\\", "pane.split", { direction = "right" })
rex.bind("ctrl+space>shift+;", "client.palette.toggle")
rex.bind("ctrl+space>q", "pane.close")
rex.bind("ctrl+space>v", "pane.copy_mode.enter")
rex.bind("ctrl+space>x", "pane.copy_mode.enter")
rex.bind("ctrl+space>f", "client.window.fullscreen.toggle")
rex.bind("ctrl+shift+.", "client.tab.new")
rex.bind("ctrl+shift+,", "client.tab.new")
rex.bind("ctrl+shift+l", "client.tab.next")
rex.bind("ctrl+shift+h", "client.tab.previous")
rex.bind("ctrl+shift+k", "client.tab.move", { direction = "forward" })
rex.bind("ctrl+shift+j", "client.tab.move", { direction = "backward" })
rex.bind("ctrl+shift+q", "client.tab.close")
rex.bind("ctrl+shift+x", "pane.copy_mode.enter")
rex.bind("ctrl+shift+f", "client.window.fullscreen.toggle")
rex.bind("ctrl+-", "client.font.decrease")
rex.bind("ctrl+=", "client.font.increase")
rex.bind("ctrl+0", "client.font.reset")
rex.bind("shift+pageup", "client.scroll.pages", { count = -1 })
rex.bind("shift+pagedown", "client.scroll.pages", { count = 1 })
-- keys.lua passed 1-9 to the zero-based ActivateTab; here each number opens its own tab.
rex.bind("ctrl+shift+1", "client.tab.goto", { index = 1 })
rex.bind("ctrl+shift+2", "client.tab.goto", { index = 2 })
rex.bind("ctrl+shift+3", "client.tab.goto", { index = 3 })
rex.bind("ctrl+shift+4", "client.tab.goto", { index = 4 })
rex.bind("ctrl+shift+5", "client.tab.goto", { index = 5 })
rex.bind("ctrl+shift+6", "client.tab.goto", { index = 6 })
rex.bind("ctrl+shift+7", "client.tab.goto", { index = 7 })
rex.bind("ctrl+shift+8", "client.tab.goto", { index = 8 })
rex.bind("ctrl+shift+9", "client.tab.goto", { index = 9 })

-- tmux ------------------------------------------------------------------------
rex.bind("ctrl+space>ctrl+space", "pane.send_key", { key = "ctrl+space" })
rex.bind("ctrl+space>c", "client.tab.new")
rex.bind("ctrl+space>a", "client.tab.rename")
rex.bind("ctrl+space>shift+a", "session.rename")
rex.bind("alt+left", "pane.focus", { direction = "left" })
rex.bind("alt+right", "pane.focus", { direction = "right" })
rex.bind("alt+up", "pane.focus", { direction = "up" })
rex.bind("alt+down", "pane.focus", { direction = "down" })
rex.bind("ctrl+space>shift+`", "pane.split", { direction = "down" })
rex.bind("ctrl+space>shift+d", "session.switch")
rex.bind("ctrl+space>shift+-", "pane.split", { direction = "down" })
rex.bind("ctrl+space>shift+\\", "pane.split", { direction = "right" })
rex.bind("ctrl+space>'", "session.switch")
rex.bind("ctrl+space>shift+'", "session.switch")
rex.bind("ctrl+space>shift+c", "client.tab.new")
rex.bind("ctrl+space>shift+r", "client.config.reload")
-- tmux's repeatable (bind -r) keys: enter with ctrl+space then r, leave with enter or escape
rex.mode("repeat", { exclusive = true })
rex.bind("ctrl+space>r", "client.mode.enter", { name = "repeat" })
rex.bind("repeat/enter", "client.mode.exit")
rex.bind("repeat/escape", "client.mode.exit")
rex.bind("repeat/shift+j", "pane.move", { direction = "down" })
rex.bind("repeat/shift+k", "pane.move", { direction = "up" })

-- Ghostty ---------------------------------------------------------------------
rex.bind("ctrl+shift+r", "client.config.reload")
rex.bind("ctrl+shift+backspace", "com.superlogical.terminal.clear")
rex.bind("ctrl+a>n", "client.window.new")
rex.bind("ctrl+a>ctrl+a", "pane.send_key", { key = "ctrl+a" })
rex.bind("ctrl+shift+=", "client.font.increase")
rex.bind("ctrl+shift+0", "client.font.reset")
rex.bind("ctrl+shift+c", "pane.copy")
rex.bind("ctrl+shift+v", "pane.paste")
rex.bind("ctrl+shift+a", "pane.select_all")
rex.bind("ctrl+shift+right", "client.tab.move", { direction = "forward" })
rex.bind("ctrl+shift+left", "client.tab.move", { direction = "backward" })
rex.bind("ctrl+\\", "pane.split", { direction = "right" })

-- kitty -----------------------------------------------------------------------
rex.bind("alt+t", "pane.move_to_new_tab")
rex.bind("ctrl+shift+-", "pane.split", { direction = "down" })
rex.bind("ctrl+shift+\\", "pane.split", { direction = "right" })
rex.bind("cmd+l", "pane.focus", { direction = "right" })
rex.bind("cmd+j", "pane.focus", { direction = "up" })

-- zellij ----------------------------------------------------------------------
rex.action({
	name = "then_normal",
	title = "Run an action and return to normal mode",
	args = { action = "string", args = "object?" },
	run = function(ctx, args)
		rex.client.queue(args.action, args.args or {})
		rex.client.queue("client.mode.exit_all")
	end,
})

-- Rex stacks modes and zellij replaces them. Under locked, a leftover exclusive
-- mode would swallow typing, so leave every mode first.
rex.action({
	name = "lock",
	title = "Enter locked mode",
	run = function(ctx, args)
		rex.client.queue("client.mode.exit_all")
		rex.client.queue("client.mode.enter", { name = "locked" })
	end,
})

local modes = { "pane", "tab", "resize", "move", "scroll", "tmux" }
for _, mode in ipairs(modes) do
	rex.mode(mode, { exclusive = true })
end

-- Normal mode
rex.bind("ctrl+g", "client.mode.enter", { name = "locked" })
rex.bind("ctrl+p", "client.mode.enter", { name = "pane" })
rex.bind("ctrl+t", "client.mode.enter", { name = "tab" })
rex.bind("ctrl+n", "client.mode.enter", { name = "resize" })
rex.bind("ctrl+h", "client.mode.enter", { name = "move" })
rex.bind("ctrl+s", "client.mode.enter", { name = "scroll" })
rex.bind("ctrl+b", "client.mode.enter", { name = "tmux" })
rex.bind("alt+i", "client.tab.move", { direction = "backward" })
rex.bind("alt+n", "pane.split", { direction = "auto" })
rex.bind("alt+o", "client.tab.move", { direction = "forward" })
rex.bind("alt+h", "pane.focus", { direction = "left" })
rex.bind("alt+j", "pane.focus", { direction = "down" })
rex.bind("alt+k", "pane.focus", { direction = "up" })
rex.bind("alt+l", "pane.focus", { direction = "right" })

-- Locked mode: zellij's own keys go to the program. Not exclusive, or typing would stop.
rex.bind("locked/ctrl+g", "client.mode.exit_all")
for _, key in ipairs({
	"esc",
	"ctrl+p",
	"ctrl+t",
	"ctrl+n",
	"ctrl+h",
	"ctrl+s",
	"ctrl+b",
	"alt+i",
	"alt+n",
	"alt+o",
	"alt+h",
	"alt+j",
	"alt+k",
	"alt+l",
	"alt+left",
	"alt+down",
	"alt+up",
	"alt+right",
}) do
	rex.bind("locked/" .. key, "pane.send_key", { key = key })
end

-- shared_except blocks
local enter = {
	["ctrl+p"] = "pane",
	["ctrl+t"] = "tab",
	["ctrl+n"] = "resize",
	["ctrl+h"] = "move",
	["ctrl+s"] = "scroll",
	["ctrl+b"] = "tmux",
}
local focus = {
	["alt+left"] = "left",
	["alt+down"] = "down",
	["alt+up"] = "up",
	["alt+right"] = "right",
	["alt+h"] = "left",
	["alt+j"] = "down",
	["alt+k"] = "up",
	["alt+l"] = "right",
}
for _, mode in ipairs(modes) do
	rex.bind(mode .. "/enter", "client.mode.exit_all")
	rex.bind(mode .. "/esc", "client.mode.exit_all")
	rex.bind(mode .. "/ctrl+g", "lock")
	rex.bind(mode .. "/alt+i", "client.tab.move", { direction = "backward" })
	rex.bind(mode .. "/alt+n", "pane.split", { direction = "auto" })
	rex.bind(mode .. "/alt+o", "client.tab.move", { direction = "forward" })
	for key, target in pairs(enter) do
		-- scroll/ctrl+b pages up instead
		if target ~= mode and not (mode == "scroll" and target == "tmux") then
			rex.bind(mode .. "/" .. key, "client.mode.enter", { name = target })
		end
	end
	if mode ~= "scroll" then
		for key, direction in pairs(focus) do
			rex.bind(mode .. "/" .. key, "pane.focus", { direction = direction })
		end
	end
end

-- Pane mode
rex.bind("pane/ctrl+p", "client.mode.exit_all")
rex.bind("pane/c", "then_normal", { action = "pane.rename" })
rex.bind("pane/d", "then_normal", { action = "pane.split", args = { direction = "down" } })
rex.bind("pane/f", "then_normal", { action = "pane.zoom" })
rex.bind("pane/h", "pane.focus", { direction = "left" })
rex.bind("pane/j", "pane.focus", { direction = "down" })
rex.bind("pane/k", "pane.focus", { direction = "up" })
rex.bind("pane/l", "pane.focus", { direction = "right" })
rex.bind("pane/n", "then_normal", { action = "pane.split", args = { direction = "auto" } })
rex.bind("pane/p", "pane.focus_next")
rex.bind("pane/r", "then_normal", { action = "pane.split", args = { direction = "right" } })
rex.bind("pane/x", "then_normal", { action = "pane.close" })

-- Tab mode
rex.bind("tab/ctrl+t", "client.mode.exit_all")
for i = 1, 9 do
	rex.bind("tab/" .. i, "then_normal", { action = "client.tab.goto", args = { index = i } })
end
rex.bind("tab/b", "then_normal", { action = "pane.move_to_new_tab" })
rex.bind("tab/h", "client.tab.previous")
rex.bind("tab/j", "client.tab.next")
rex.bind("tab/k", "client.tab.previous")
rex.bind("tab/l", "client.tab.next")
rex.bind("tab/n", "then_normal", { action = "client.tab.new" })
rex.bind("tab/r", "then_normal", { action = "client.tab.rename" })
rex.bind("tab/x", "then_normal", { action = "client.tab.close" })

-- Resize mode
rex.bind("resize/ctrl+n", "client.mode.exit_all")
rex.bind("resize/h", "pane.resize", { direction = "left" })
rex.bind("resize/j", "pane.resize", { direction = "down" })
rex.bind("resize/k", "pane.resize", { direction = "up" })
rex.bind("resize/l", "pane.resize", { direction = "right" })

-- Move mode
rex.bind("move/ctrl+h", "client.mode.exit_all")
rex.bind("move/h", "pane.move", { direction = "left" })
rex.bind("move/j", "pane.move", { direction = "down" })
rex.bind("move/k", "pane.move", { direction = "up" })
rex.bind("move/l", "pane.move", { direction = "right" })

-- Scroll mode
rex.bind("scroll/ctrl+s", "client.mode.exit_all")
rex.bind("scroll/alt+h", "then_normal", { action = "pane.focus", args = { direction = "left" } })
rex.bind("scroll/alt+j", "then_normal", { action = "pane.focus", args = { direction = "down" } })
rex.bind("scroll/alt+k", "then_normal", { action = "pane.focus", args = { direction = "up" } })
rex.bind("scroll/alt+l", "then_normal", { action = "pane.focus", args = { direction = "right" } })
rex.bind("scroll/pagedown", "client.scroll.page_down")
rex.bind("scroll/pageup", "client.scroll.page_up")
rex.bind("scroll/ctrl+b", "client.scroll.page_up")
rex.bind("scroll/ctrl+f", "client.scroll.page_down")
rex.bind("scroll/h", "client.scroll.page_up")
rex.bind("scroll/l", "client.scroll.page_down")
rex.bind("scroll/j", "client.scroll.lines", { count = 1 })
rex.bind("scroll/k", "client.scroll.lines", { count = -1 })
rex.bind("scroll/d", "client.scroll.pages", { count = 0.5 })
rex.bind("scroll/u", "client.scroll.pages", { count = -0.5 })
rex.bind("scroll/ctrl+c", "then_normal", { action = "client.scroll.bottom" })

-- Tmux mode
rex.bind("tmux/ctrl+b", "then_normal", { action = "pane.send_key", args = { key = "ctrl+b" } })
rex.bind("tmux/shift+'", "then_normal", { action = "pane.split", args = { direction = "down" } })
rex.bind("tmux/shift+5", "then_normal", { action = "pane.split", args = { direction = "right" } })
rex.bind("tmux/,", "then_normal", { action = "client.tab.rename" })
rex.bind("tmux/[", "client.mode.enter", { name = "scroll" })
rex.bind("tmux/c", "then_normal", { action = "client.tab.new" })
rex.bind("tmux/h", "then_normal", { action = "pane.focus", args = { direction = "left" } })
rex.bind("tmux/j", "then_normal", { action = "pane.focus", args = { direction = "down" } })
rex.bind("tmux/k", "then_normal", { action = "pane.focus", args = { direction = "up" } })
rex.bind("tmux/l", "then_normal", { action = "pane.focus", args = { direction = "right" } })
rex.bind("tmux/n", "then_normal", { action = "client.tab.next" })
rex.bind("tmux/o", "pane.focus_next")
rex.bind("tmux/p", "then_normal", { action = "client.tab.previous" })
rex.bind("tmux/x", "then_normal", { action = "pane.close" })
rex.bind("tmux/z", "then_normal", { action = "pane.zoom" })
