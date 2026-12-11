local art=require('assets.sprites')
local sprites={{type='sprite',name='tc-monitor-fill',
  filename='__tweaked-computers__/assets/glyphs/pixel.png',width=1,height=1}}
for byte=0,255 do
  local sprite=table.deepcopy(art.glyphs[byte]); sprite.type='sprite'; sprite.name='tc-glyph-'..byte
  sprites[#sprites+1]=sprite
end
data:extend(sprites)
-- Row text and graphics text: 6x9 pixels per byte, scale = 0.125 * text scale.
data:extend{{type='font',name='tc-term',from='tc-term',size=36,filtered=false}}
