local running = false
local busy = false
local busyTarget = false
local polling = false

local function render()
  if busy then
    barWidget.setGlyph("loader")
    barWidget.setTooltip(busyTarget and "Hex is starting…" or "Hex is stopping…")
    return
  end

  if running then
    barWidget.setGlyph("microphone")
    barWidget.setTooltip("Hex is on\nLeft click: turn off Hex\nRight click: open Hex")
  else
    barWidget.setGlyph("microphone-off")
    barWidget.setTooltip("Hex is off\nLeft click: turn on Hex\nRight click: open Hex")
  end
end

local function refresh()
  if busy or polling then
    return
  end
  polling = true
  local accepted = noctalia.runAsync({ "hex", "status" }, function(res)
    polling = false
    if busy then
      return
    end
    running = res.exitCode == 0
    render()
  end, 3000)
  if not accepted then
    polling = false
  end
end

function update()
  refresh()
end

function onClick()
  if busy then
    return
  end

  local target = not running
  local action = target and "start" or "quit"
  busy = true
  busyTarget = target
  render()

  local accepted = noctalia.runAsync({ "hex", action }, function(res)
    busy = false
    if res.exitCode == 0 then
      running = target
      render()
    else
      local detail = noctalia.string.trim(res.stderr ~= "" and res.stderr or res.stdout)
      if detail == "" then
        detail = "Could not " .. action .. " Hex"
      end
      noctalia.notifyError("Hex", detail)
      refresh()
    end
  end, 20000)

  if not accepted then
    busy = false
    render()
  end
end

function onRightClick()
  noctalia.runAsync({ "hex" })
end

noctalia.setUpdateInterval(5000)
render()
refresh()
