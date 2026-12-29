-- Disable the default pane creation shortcuts.
for _, direction in ipairs({ "left", "down", "up", "right" }) do
	rex.unbind("cmd+shift+" .. direction)
end

-- Open btm in a floating pane.
rex.action({
	name = "open_btm",
	title = "Open btm",
	run = function()
		local _, err = rex.session.new_layer({
			bounds = { 0.1, 0.1, 0.8, 0.8 },
			focus = true,
			layout = rex.layout.block({
				flavor = "com.superlogical.terminal.shell",
				options = { command = { "btm" } },
			}),
		})
		if err then
			error(err, 0)
		end
	end,
})

-- Open lazygit in a floating pane at the focused terminal's directory.
rex.action({
	name = "open_lazygit",
	title = "Open lazygit",
	run = function()
		local process, err = rex.block.call("com.superlogical.terminal", "process", {})
		if err then
			error(err, 0)
		end
		local cwd = process.foreground and process.foreground.cwd
		if not cwd then
			error("lazygit: cannot determine the focused terminal's working directory", 0)
		end
		local _, layer_err = rex.session.new_layer({
			bounds = { 0.1, 0.1, 0.8, 0.8 },
			focus = true,
			layout = rex.layout.block({
				flavor = "com.superlogical.terminal.shell",
				options = { command = { "lazygit" }, cwd = cwd },
			}),
		})
		if layer_err then
			error(layer_err, 0)
		end
	end,
})

-- Match the pane and tab shortcuts in kitty/kitty.conf.
for _, mod in ipairs({ "cmd", "alt" }) do
	-- Panes
	rex.bind(mod .. "+[Backslash]", "pane.split.down")
	rex.bind(mod .. "+shift+[Backslash]", "pane.split.right")
	rex.bind(mod .. "+shift+h", "pane.focus.left")
	rex.bind(mod .. "+shift+j", "pane.focus.down")
	rex.bind(mod .. "+shift+k", "pane.focus.up")
	rex.bind(mod .. "+shift+l", "pane.focus.right")
	rex.bind(mod .. "+shift+enter", "pane.zoom")

	-- Tabs
	rex.bind(mod .. "+[", "client.tab.previous")
	rex.bind(mod .. "+]", "client.tab.next")
	rex.bind(mod .. "+t", "client.tab.new")
	for index = 1, 9 do
		rex.bind(mod .. "+" .. index, "client.tab.goto", { index = index })
	end

	-- Tools, palette and file picker
	rex.bind(mod .. "+shift+b", "open_btm")
	rex.bind(mod .. "+shift+g", "open_lazygit")
	rex.bind(mod .. "+shift+e", "pane.go_to_directory")
	rex.bind(mod .. "+shift+p", "client.palette.toggle")
	rex.bind(mod .. "+shift+f", "pane.insert_file")
end

require("rexdiff")
