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

hl.config({
    misc = {
        disable_hyprland_logo = true,
        disable_splash_rendering = true,
    },
})

-- 光标主题和大小
hl.env("HYPRCURSOR_THEME", "Bibata-Modern-Ice")
hl.env("HYPRCURSOR_SIZE", "24")
hl.env("XCURSOR_THEME", "Bibata-Modern-Ice")
hl.env("XCURSOR_SIZE", "24")

-- 窗口圆角、边框、间距，以及拖动边缘调整大小
hl.config({
    general = {
        border_size = 1,
        gaps_in = 4,
        gaps_out = 6,
        resize_on_border = true,
    },
    decoration = {
        rounding = 10,
    },
    ecosystem = {
        no_donation_nag = true,
        no_update_news = true,
    },
})

-- Super + 左键拖动：移动窗口
hl.bind("SUPER + mouse:272",  hl.dsp.window.drag(),   { mouse = true })

hl.bind("SUPER + SHIFT + F", hl.dsp.window.float({
    action = "toggle"
}))

-- Super + 方向键：切换到相邻窗口
hl.bind("SUPER + Left",  hl.dsp.focus({ direction = "left" }))
hl.bind("SUPER + Right", hl.dsp.focus({ direction = "right" }))
hl.bind("SUPER + Up",    hl.dsp.focus({ direction = "up" }))
hl.bind("SUPER + Down",  hl.dsp.focus({ direction = "down" }))

local function is_first_workspace()
    local current = hl.get_active_workspace()

    for _, ws in ipairs(hl.get_workspaces()) do
        if ws.id > 0 and ws.id < current.id then
            return false
        end
    end

    return true
end

local function is_last_workspace()
    local current = hl.get_active_workspace()

    for _, ws in ipairs(hl.get_workspaces()) do
        if ws.id > current.id then
            return false
        end
    end

    return true
end

-- Ctrl + Alt + 左右：切换到相邻工作区,右边最多只存在一个空白工作区
hl.bind("CTRL + ALT + right", function()
    local ws = hl.get_active_workspace()
    if not ws then return end

    if not is_last_workspace() then
        hl.dispatch(hl.dsp.focus({ workspace = "m+1" }))
    elseif #hl.get_workspace_windows(ws) > 0 then
        hl.dispatch(hl.dsp.focus({ workspace = "r+1" }))
    end
end)

hl.bind("CTRL + ALT + left", function()
    if not is_first_workspace() then
        hl.dispatch(hl.dsp.focus({ workspace = "m-1" }))
    end
end)

-- Ctrl + Alt + 数字：1–9 对应工作区 1–9，0 对应工作区 10
for workspace = 1, 10 do
    local key = workspace % 10
    hl.bind("CTRL + ALT + " .. key, hl.dsp.focus({ workspace = workspace }))
end

-- Ctrl + Alt + Shift + 左右：移动当前窗口，并跟随到目标工作区
hl.bind("CTRL + ALT + SHIFT + Left",  hl.dsp.window.move({ workspace = "-1", follow = true }))
hl.bind("CTRL + ALT + SHIFT + Right", hl.dsp.window.move({ workspace = "+1", follow = true }))

-- Super + Return 打开 Ghostty
hl.bind("SUPER + RETURN", hl.dsp.exec_cmd("ghostty"))

-- 单独松开左或右 Super 时搜索应用
local function toggle_app_search()
    hl.exec_cmd('sh "' .. config .. '/hypr/scripts/toggle-app-search.sh"')
end

hl.bind("SUPER + Super_L", toggle_app_search, { release = true })
hl.bind("SUPER + Super_R", toggle_app_search, { release = true })

-- SUPER + L 锁屏
hl.bind("SUPER + L", hl.dsp.exec_cmd("hyprlock"))

-- SUPER + L 蓝牙
hl.bind("SUPER + B",
    hl.dsp.exec_cmd('sh "' .. config .. '/hypr/scripts/bluetooth.sh"'))

-- SUPER + T 时间
hl.bind("SUPER + T",
    hl.dsp.exec_cmd('sh "' .. config .. '/hypr/scripts/show-time.sh"'))

-- SUPER + C 日历
hl.bind("SUPER + C",
    hl.dsp.exec_cmd('guile "' .. config .. '/hypr/scripts/calendar/calendar.scm"'))

-- SUPER + N network
-- hl.bind("SUPER + N", hl.dsp.exec_cmd("ghostty -e nmtui connect"))
-- hl.bind("SUPER + N", hl.dsp.exec_cmd("nm-connection-editor"))
hl.bind("SUPER + N",
    hl.dsp.exec_cmd('python "' .. config .. '/hypr/scripts/nm-menu"'))

-- Ctrl+Esc 打开电源菜单
hl.bind("CTRL + Escape",
    hl.dsp.exec_cmd('sh "' .. config .. '/hypr/scripts/power-menu.sh"'))

-- 显示或隐藏 Waybar
hl.bind("CTRL + SUPER + ALT + B",
        hl.dsp.exec_cmd("pkill -USR1 -x waybar"))

-- Screenshot
hl.bind("Print", hl.dsp.exec_cmd(
    [[region=$(slurp) && grim -g "$region" - | swappy -f -]]
))

hl.bind("SHIFT + Print", hl.dsp.exec_cmd(
    "grim - | swappy -f -"
))

hl.bind("CTRL + Print", hl.dsp.exec_cmd(
    [[region=$(slurp) && grim -g "$region" - | wl-copy]]
))

-- 登录 Hyprland 时启动 Waybar 和动态壁纸
hl.on("hyprland.start", function()
    hl.exec_cmd('"' .. os.getenv("HOME") .. '/.local/bin/wallpaper.sh"')
    hl.exec_cmd("fcitx5 -d")
    local bar = config .. "/hypr/waybar/"
    hl.exec_cmd("waybar -c " .. bar .. "config.jsonc -s " .. bar .. "style.css")
end)
