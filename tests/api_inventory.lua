-- Contract inventory exercised as actual compiled guest source in the factory.
return [[function start(event)
  assert(type(computer.getID)=='function' and type(computer.getLabel)=='function')
  assert(type(computer.setLabel)=='function' and type(computer.getTick)=='function')
  assert(type(computer.getLimits)=='function' and type(computer.getState)=='function')
  assert(type(computer.setState)=='function' and type(computer.deleteState)=='function')
  assert(type(computer.log)=='function' and type(computer.stop)=='function')
  assert(type(computer.on)=='function' and type(computer.off)=='function')
  assert(type(computer.after)=='function' and type(computer.every)=='function' and type(computer.cancelTimer)=='function')
  for _,method in ipairs({'getNames','isPresent','getType','getMethods','describe','wrap','call','find','getName','getWire','setMonitorSyncGroup','getMonitorSyncGroup'}) do
    assert(type(peripheral[method])=='function')
  end
  local expected={
    drone_station={'getLimits','getFleet','getDrone','scan','getTile','inspect','inspectInventory','submit','cancel','getResults','acknowledge'},
    speaker={'getInstruments','getLimits','getNotes','getSounds','playNote','playSound'},
    modem={'open','isOpen','close','closeAll','transmit','isWireless','getLimits'},
    recipe_searcher={'findRecipes','getLimits'},
    factoriopedia_interface={'getItem','getFluid','listItems','listFluids','getLimits'},
    production_statistics={'getTotals','getRates','getHistory','getLimits'},
    dashboard={'setTab','getTab','removeTab','setText','setEnabled','subscribe','unsubscribe','getLimits'},
    kv_database={'get','set','del','exists','type','hget','hset','hdel','hexists','hgetall','hlen','expire','ttl','persist','getLimits'},
    logic_handler={'readSignal','readSignals','getInputStatus','getOutput','setOutput','clearOutput','subscribe','unsubscribe','getLimits'},
    configurator={'getDevices','getDevice','getCapabilities','getConfiguration','setConfiguration','getLimits','getSections','addSection','setSection','removeSection'},
    monitor={'write','blit','clear','clearLine','scroll','getSize','getCursorPos','setCursorPos','getCursorBlink','setCursorBlink',
      'getTextColor','getTextColour','setTextColor','setTextColour','getBackgroundColor','getBackgroundColour',
      'setBackgroundColor','setBackgroundColour','isColor','isColour','setPaletteColor','setPaletteColour',
      'getPaletteColor','getPaletteColour','getTextScale','setTextScale','getLimits',
      'getMode','setMode','drawLine','drawPolygon','drawRectangle','drawCircle','drawArc','drawText','drawSprite','drawLight',
      'set','get','getObjects','destroy','bringToFront','moveToBack'}
  }
  for kind,list in pairs(expected) do
    local device=peripheral.find(kind,'red')
    -- Older factory scenes lack some endpoints. Check them when present.
    if device or (kind~='modem' and kind~='speaker' and kind~='dashboard' and kind~='drone_station') then
      assert(device)
      if kind=='dashboard' and device.appendSample then list[#list+1]='appendSample'; list[#list+1]='setBars'; list[#list+1]='clearChart' end
      local methods=peripheral.getMethods(peripheral.getName(device),'red')
      table.sort(list); assert(#list==#methods)
      for i,name in ipairs(list) do assert(name==methods[i] and type(device[name])=='function') end
    end
  end
  assert(colours==colors and colors.grey==colors.gray and colors.lightGrey==colors.lightGray)
  computer.setState('api_inventory',true)
end]]
