local config = os.getenv("XDG_CONFIG_HOME") or (os.getenv("HOME") .. "/.config")

hl.monitor({
    output = "eDP-1",
    disabled = true
})
hl.monitor({
    output = "DP-1",
    mode = "2560x1440@143.97",
    position = "0x0",
    scale = 1,
    vrr = 0
})

-- Ctrl+Alt+T 打开 Ghostty
hl.bind("CTRL + ALT + T", function()
    hl.exec_cmd("ghostty")
end)

-- 单独松开左或右 Super 时搜索应用
local function toggle_app_search()
    hl.exec_cmd('sh "' .. config .. '/hypr/script/toggle-app-search.sh"')
end

hl.bind("SUPER + Super_L", toggle_app_search, { release = true })
hl.bind("SUPER + Super_R", toggle_app_search, { release = true })

hl.bind("SUPER + L", function()
    hl.exec_cmd("hyprlock")
end)

-- Ctrl+Esc 打开电源菜单
hl.bind("CTRL + Escape", function()
    hl.exec_cmd('sh "' .. config .. '/hypr/script/power-menu.sh"')
end)

-- 显示或隐藏 Waybar
hl.bind("CTRL + SUPER + ALT + B", function()
    hl.exec_cmd("pkill -USR1 -x waybar")
end)

-- 登录 Hyprland 时启动 Waybar 和动态壁纸
hl.on("hyprland.start", function()
    hl.exec_cmd("fcitx5 -d")
    local bar = config .. "/hypr/waybar/"
    hl.exec_cmd('waybar -c "' .. bar .. 'config.jsonc" -s "' .. bar .. 'style.css"')
    hl.exec_cmd('"' .. os.getenv("HOME") .. '/.local/bin/wallpaper.sh"')
end)
