-- Rex configuration, migrated from WezTerm (the base), tmux, zellij, Ghostty and kitty.
-- Where sources disagreed on a key, the chosen one is written and the others are left out.

-- Neovim first ----------------------------------------------------------------
-- Keys bound with nvim_first go to Neovim while it is in the focused pane, and
-- run the Rex action everywhere else.
local terminal = "com.superlogical.terminal"
local remote = { ssh = true, ["mosh-client"] = true }

local function nvim_focused(ctx)
	local proc = rex.block.call(terminal, "process", { block_id = ctx.block_id })
	local fg = proc and proc.foreground
	if not fg or (fg.argv0 or ""):sub(1, 1) == "-" then -- "-fish": at the login shell's prompt
		return false
	end
	if fg.name == "nvim" then
		return true
	end
	-- Rex can't see programs on the far side of ssh, so any full-screen one gets the key.
	if remote[fg.name] then
		local modes = rex.block.call(terminal, "modes", { block_id = ctx.block_id })
		return modes ~= nil and modes.screen == "alternate"
	end
	-- "chezmoi edit" and "git commit" are the foreground process while nvim runs under them.
	if ctx.server then
		return false -- the pid belongs to another machine
	end
	local r = rex.exec({ "/usr/bin/pgrep", "-g", tostring(fg.pid), "-x", "nvim" }, { timeout = 1 })
	return r ~= nil and r.ok
end

-- The app that pressed the key, or the connected app if Rex doesn't say.
local function client_id(ctx)
	if ctx.client_id then
		return ctx.client_id
	end
	local list = rex.call("client.list")
	for _, c in ipairs(list and list.clients or {}) do
		if c.info and c.info.kind == "app" then
			return c.client_id
		end
	end
end

local function nvim_first(key, action, args)
	rex.bind(key, function(ctx)
		if nvim_focused(ctx) then
			return false
		end
		-- rex.client.perform from the docs is missing in Rex 1.0.1
		local _, err = rex.call("client.perform", {
			client_id = client_id(ctx),
			session_id = ctx.session_id,
			action = action,
			args = args,
			origin = "key",
		})
		if err ~= nil then
			rex.log("warn", key .. ": " .. tostring(err))
		end
		return true
	end)
end

-- A key that starts a sequence never reaches the terminal, so the two prefixes
-- are modes instead: press the prefix, then a key. Escape cancels.
rex.action({
	name = "prefix_run",
	title = "Leave the prefix and run an action",
	args = { action = "string", args = "object?" },
	run = function(ctx, args)
		rex.client.queue("client.mode.exit_all")
		rex.client.queue(args.action, args.args or {})
	end,
})
rex.mode("leader", { exclusive = true })
rex.mode("ctrl-a", { exclusive = true })
nvim_first("ctrl+space", "client.mode.enter", { name = "leader" })
nvim_first("ctrl+a", "client.mode.enter", { name = "ctrl-a" })

-- WezTerm ---------------------------------------------------------------------
-- Leader: ctrl+space (shared with the tmux prefix below), as the mode "leader"
nvim_first("f11", "client.window.fullscreen.toggle")
rex.bind("leader/space", "prefix_run", { action = "pane.send_key", args = { key = "ctrl+space" } })
rex.bind("leader/h", "prefix_run", { action = "pane.focus", args = { direction = "left" } })
rex.bind("leader/l", "prefix_run", { action = "pane.focus", args = { direction = "right" } })
rex.bind("leader/k", "prefix_run", { action = "pane.focus", args = { direction = "up" } })
rex.bind("leader/j", "prefix_run", { action = "pane.focus", args = { direction = "down" } })
rex.bind("leader/shift+h", "prefix_run", { action = "pane.resize", args = { direction = "left", amount = 5 } })
rex.bind("leader/shift+l", "prefix_run", { action = "pane.resize", args = { direction = "right", amount = 5 } })
rex.bind("leader/shift+k", "prefix_run", { action = "pane.resize", args = { direction = "up", amount = 5 } })
rex.bind("leader/shift+j", "prefix_run", { action = "pane.resize", args = { direction = "down", amount = 5 } })
rex.bind("leader/-", "prefix_run", { action = "pane.split", args = { direction = "down" } })
rex.bind("leader/\\", "prefix_run", { action = "pane.split", args = { direction = "right" } })
rex.bind("leader/shift+;", "prefix_run", { action = "client.palette.toggle" })
rex.bind("leader/q", "prefix_run", { action = "pane.close" })
rex.bind("leader/v", "prefix_run", { action = "pane.copy_mode.enter" })
rex.bind("leader/x", "prefix_run", { action = "pane.copy_mode.enter" })
rex.bind("leader/f", "prefix_run", { action = "client.window.fullscreen.toggle" })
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
nvim_first("shift+pageup", "client.scroll.pages", { count = -1 })
nvim_first("shift+pagedown", "client.scroll.pages", { count = 1 })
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
rex.bind("leader/ctrl+space", "prefix_run", { action = "pane.send_key", args = { key = "ctrl+space" } })
rex.bind("leader/c", "prefix_run", { action = "client.tab.new" })
rex.bind("leader/a", "prefix_run", { action = "client.tab.rename" })
rex.bind("leader/shift+a", "prefix_run", { action = "session.rename" })
nvim_first("alt+left", "pane.focus", { direction = "left" })
nvim_first("alt+right", "pane.focus", { direction = "right" })
nvim_first("alt+up", "pane.focus", { direction = "up" })
nvim_first("alt+down", "pane.focus", { direction = "down" })
rex.bind("leader/shift+`", "prefix_run", { action = "pane.split", args = { direction = "down" } })
rex.bind("leader/shift+d", "prefix_run", { action = "session.switch" })
rex.bind("leader/shift+-", "prefix_run", { action = "pane.split", args = { direction = "down" } })
rex.bind("leader/shift+\\", "prefix_run", { action = "pane.split", args = { direction = "right" } })
rex.bind("leader/'", "prefix_run", { action = "session.switch" })
rex.bind("leader/shift+'", "prefix_run", { action = "session.switch" })
rex.bind("leader/shift+c", "prefix_run", { action = "client.tab.new" })
rex.bind("leader/shift+r", "prefix_run", { action = "client.config.reload" })
-- tmux's repeatable (bind -r) keys: enter with ctrl+space then r, leave with enter or escape
rex.mode("repeat", { exclusive = true })
rex.bind("leader/r", "prefix_run", { action = "client.mode.enter", args = { name = "repeat" } })
rex.bind("repeat/enter", "client.mode.exit")
rex.bind("repeat/escape", "client.mode.exit")
rex.bind("repeat/shift+j", "pane.move", { direction = "down" })
rex.bind("repeat/shift+k", "pane.move", { direction = "up" })

-- Ghostty ---------------------------------------------------------------------
rex.bind("ctrl+shift+r", "client.config.reload")
rex.bind("ctrl+shift+backspace", "com.superlogical.terminal.clear")
rex.bind("ctrl-a/n", "prefix_run", { action = "client.window.new" })
rex.bind("ctrl-a/ctrl+a", "prefix_run", { action = "pane.send_key", args = { key = "ctrl+a" } })
rex.bind("ctrl+shift+=", "client.font.increase")
rex.bind("ctrl+shift+0", "client.font.reset")
rex.bind("ctrl+shift+c", "pane.copy")
rex.bind("ctrl+shift+v", "pane.paste")
rex.bind("ctrl+shift+a", "pane.select_all")
nvim_first("ctrl+shift+right", "client.tab.move", { direction = "forward" })
-- Rex defaults, bound here only so that Neovim (multi-cursor) gets them first
nvim_first("ctrl+shift+up", "client.tab.move", { direction = "backward" })
nvim_first("ctrl+shift+down", "client.tab.move", { direction = "forward" })
nvim_first("ctrl+shift+left", "client.tab.move", { direction = "backward" })
nvim_first("ctrl+\\", "pane.split", { direction = "right" })

-- kitty -----------------------------------------------------------------------
nvim_first("alt+t", "pane.move_to_new_tab")
rex.bind("ctrl+shift+-", "pane.split", { direction = "down" })
rex.bind("ctrl+shift+\\", "pane.split", { direction = "right" })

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
nvim_first("ctrl+g", "client.mode.enter", { name = "locked" })
nvim_first("ctrl+p", "client.mode.enter", { name = "pane" })
nvim_first("ctrl+t", "client.mode.enter", { name = "tab" })
nvim_first("ctrl+n", "client.mode.enter", { name = "resize" })
nvim_first("ctrl+h", "client.mode.enter", { name = "move" })
nvim_first("ctrl+s", "client.mode.enter", { name = "scroll" })
nvim_first("ctrl+b", "client.mode.enter", { name = "tmux" })
nvim_first("alt+i", "client.tab.move", { direction = "backward" })
nvim_first("alt+n", "pane.split", { direction = "auto" })
nvim_first("alt+o", "client.tab.move", { direction = "forward" })
nvim_first("alt+h", "pane.focus", { direction = "left" })
nvim_first("alt+j", "pane.focus", { direction = "down" })
nvim_first("alt+k", "pane.focus", { direction = "up" })
nvim_first("alt+l", "pane.focus", { direction = "right" })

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

-- rex-nvim begin
require("rex-nvim").setup{ root = "/Users/annieehler/.config/rex-nvim" }
rex.bind("cmd+e", "rex_nvim_toggle", {})
rex.bind("cmd+o", "rex_nvim_pick", {})
-- rex-nvim end
