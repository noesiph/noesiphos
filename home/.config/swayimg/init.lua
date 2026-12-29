local light = false
local f = io.open(os.getenv("HOME") .. "/.config/quickshell/settings.json")
if f then light = f:read("*a"):find('"light"%s*:%s*true') ~= nil; f:close() end
local bg    = light and 0xffe6e6e6 or 0xff1c1c1c
local tile  = light and 0xffd6d6d6 or 0xff262626
local ink   = light and 0xff1c1c1c or 0xffe6e6e6
local frame = light and 0xff000000 or 0xffffffff

swayimg.format_conf = { ttf = { enable = false } }
swayimg.imagelist.adjacent = true

swayimg.text.font = "IBM Plex Mono"
swayimg.text.size = 16
swayimg.text.color = ink
swayimg.text.shadow = 0x00000000

local g = swayimg.gallery
g.thumb_size = 220
g.aspect = "fill"
g.padding_size = 8
g.border_size = 2
g.border_color = frame
g.selected_scale = 1.0
g.selected_color = tile
g.unselected_color = tile
g.window_color = bg
g.text = { topleft = { "{name}" }, topright = { "{list.index} / {list.total}" } }

for key, dir in pairs({ h = "left", j = "down", k = "up", l = "right" }) do
  g.on_key(key, function() g.select(dir) end)
end
g.on_key("g", function() g.select("first") end)
g.on_key("Shift+g", function() g.select("last") end)
g.on_key("q", function() swayimg.exit() end)

local v = swayimg.viewer
v.set_window_background(bg)
v.text = { topleft = { "{name}" }, topright = { "{list.index} / {list.total}", "{frame.width}x{frame.height}" } }
for _, key in ipairs({ "left", "h", "k", "up" }) do v.on_key(key, function() v.open("prev") end) end
for _, key in ipairs({ "right", "l", "j", "down" }) do v.on_key(key, function() v.open("next") end) end
v.on_key("Escape", function() swayimg.mode = "gallery" end)
v.on_key("q", function() swayimg.exit() end)
