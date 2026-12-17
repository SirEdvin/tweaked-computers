local function increment(value)
  return value + 1
end

local config = {interval = 60}

function start(event)
  local total = sample()
  print("Initial sample count:", total)
  computer.every(config.interval, "sample")
end

function sample(event)
  local total = increment(computer.getState("samples") or 0)
  computer.setState("samples", total)
  return total
end
