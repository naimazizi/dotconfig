-- Match the split and tab shortcuts in kitty/kitty.conf.
for _, mod in ipairs({ "cmd", "alt" }) do
	rex.bind(mod .. "+[Backslash]", "pane.split.down")
	rex.bind(mod .. "+shift+[Backslash]", "pane.split.right")
	rex.bind(mod .. "+shift+h", "pane.focus.left")
	rex.bind(mod .. "+shift+j", "pane.focus.down")
	rex.bind(mod .. "+shift+k", "pane.focus.up")
	rex.bind(mod .. "+shift+l", "pane.focus.right")
	rex.bind(mod .. "+shift+enter", "pane.zoom")
	rex.bind(mod .. "+[", "client.tab.previous")
	rex.bind(mod .. "+]", "client.tab.next")
	rex.bind(mod .. "+t", "client.tab.new")
	rex.bind(mod .. "+shift+p", "client.palette.toggle")
	rex.bind(mod .. "+shift+f", "pane.insert_file")
	for index = 1, 9 do
		rex.bind(mod .. "+" .. index, "client.tab.goto", { index = index })
	end
end
