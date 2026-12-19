-- Isolated asset registration fixture ONLY; not a production data entry point.
local art = require("assets.sprites")
local directions = {"north", "east", "south", "west"}
local count = 0
local function register(name, sprite, frame)
  local copy = table.deepcopy(sprite)
  copy.type, copy.name = "sprite", name
  copy.frame_count, copy.line_length, copy.animation_speed = nil, nil, nil
  if frame then copy.x = frame * copy.width end
  data:extend({copy})
  count = count + 1
end
register("tc-art-drone-icon", {filename = art.drone_icon, width = 64, height = 64})
for i=0,7 do
  register('tc-art-drone-body-'..i, art.drone_body, i)
  register('tc-art-drone-shadow-'..i, art.drone_shadow, i)
end
for kind, device in pairs(art.devices) do
  register("tc-art-" .. kind .. "-icon", {filename = device.icon, width = 64, height = 64})
  for _, direction in ipairs(directions) do
    local images = device[direction]
    local name = "tc-art-" .. kind .. "-" .. direction
    register(name .. "-body", images.body)
    register(name .. "-shadow", images.shadow)
    for state, image in pairs(images.states) do
      for frame = 0, (image.frame_count or 1) - 1 do
        register(name .. "-" .. state .. "-" .. frame, image, frame)
      end
    end
  end
end
for byte = 0, 255 do register("tc-art-glyph-" .. byte, art.glyphs[byte]) end
assert(count == 660, "complete artwork fixture inventory")
log("TC_ART_DATA_OK " .. count)
