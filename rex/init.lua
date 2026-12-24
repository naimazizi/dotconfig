-- Disable the default pane creation shortcuts.
for _, direction in ipairs({ "left", "down", "up", "right" }) do
	rex.unbind("cmd+shift+" .. direction)
end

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

	-- Palette and file picker
	rex.bind(mod .. "+shift+p", "client.palette.toggle")
	rex.bind(mod .. "+shift+f", "pane.insert_file")
end

require("rexdiff")
