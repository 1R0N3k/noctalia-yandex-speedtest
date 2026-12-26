--!nonstrict
-- Bar capsule: a single glyph, no speed text. The glyph spins while a test
-- runs; the numbers live in the tooltip and the panel. Left-click opens the
-- panel, right-click runs a fresh test (result arrives as a notification or
-- in this tooltip when the panel is closed).

local STATE_KEY = "snapshot"
local REQUEST_KEY = "refresh_request"
local PANEL_ID = "1R0N3k/yandex-speedtest:panel"
local GLYPH_SIZE = 16
local SPIN_STEP = 30
local RUN_INTERVAL = 80
local IDLE_INTERVAL = 1000

local snapshot = noctalia.state.get(STATE_KEY)
local spin = 0

local function tr(key, args)
    return noctalia.tr(key, args)
end

local function request()
    local prev = noctalia.state.get(REQUEST_KEY)
    local nonce = (type(prev) == "table" and tonumber(prev.nonce) or 0) + 1
    noctalia.state.set(REQUEST_KEY, { nonce = nonce })
end

-- Compact Mbps formatting: whole numbers for fast links, decimals when small.
local function fmt(value)
    local number = tonumber(value)
    if number == nil then
        return "?"
    end
    if number >= 100 then
        return string.format("%.0f", number)
    elseif number >= 10 then
        return string.format("%.1f", number)
    end
    return string.format("%.2f", number)
end

local function configuredGlyph()
    local value = noctalia.getConfig("glyph")
    if type(value) == "string" and value ~= "" then
        return value
    end
    return "gauge"
end

-- Color of the spinning glyph while a test runs (palette role or custom hex);
-- shared with the details panel via the spin_color module.
local spinColor = require("./spin_color.luau")

local function state()
    return snapshot ~= nil and snapshot.state or nil
end

local function hintsRow()
    return { key = "", value = tr("widget.tooltip.hints") }
end

local function row(key, value)
    return { key = key, value = value }
end

local function tooltipRows()
    local current = state()
    if current == nil then
        return { hintsRow() }
    end
    if current == "ok" then
        local rows = {
            row(tr("widget.tooltip.download"), fmt(snapshot.download) .. " " .. tr("unit.mbps")),
            row(tr("widget.tooltip.upload"), fmt(snapshot.upload) .. " " .. tr("unit.mbps")),
        }
        if snapshot.ping ~= nil then
            table.insert(rows, row(tr("widget.tooltip.ping"), tostring(snapshot.ping) .. " " .. tr("unit.ms")))
        end
        if snapshot.isp ~= nil and snapshot.isp ~= "" then
            table.insert(rows, row(tr("widget.tooltip.isp"), tostring(snapshot.isp)))
        end
        if snapshot.at ~= nil then
            table.insert(rows, row(tr("widget.tooltip.updated"), os.date("%H:%M:%S", snapshot.at)))
        end
        table.insert(rows, hintsRow())
        return rows
    end
    local rows = { row(tr("state." .. current .. ".title"), tr("state." .. current .. ".hint")) }
    if current == "error" and snapshot.error ~= nil then
        table.insert(rows, row(tr("widget.tooltip.last_refresh_failed"), tostring(snapshot.error)))
    end
    table.insert(rows, hintsRow())
    return rows
end

local function render()
    local current = state()
    local name, color
    if current == "running" then
        name, color = "refresh", spinColor.runningColor()
    elseif current == "error" or current == "missing_dependency" then
        name, color = "alert-triangle", "error"
    else
        -- "ok", "idle", unknown, or not published yet: the neutral palette
        -- role every other bar widget renders with; the accent colour is
        -- reserved for the running state.
        name, color = configuredGlyph(), "on_surface"
    end
    barWidget.render(ui.glyph({
        name = name,
        size = GLYPH_SIZE,
        color = color,
        rotation = current == "running" and spin or 0,
    }))
    barWidget.setTooltip(tooltipRows())
end

noctalia.state.watch(STATE_KEY, function(value)
    if type(value) == "table" then
        snapshot = value
        -- The bar has no frame-tick API: spin via fast update ticks while a
        -- test runs, otherwise stay quiet.
        noctalia.setUpdateInterval(value.state == "running" and RUN_INTERVAL or IDLE_INTERVAL)
        render()
    end
end)

function update()
    if state() == "running" then
        spin = (spin + SPIN_STEP) % 360
    end
    render()
end

function onClick()
    noctalia.togglePanel(PANEL_ID)
end

function onRightClick()
    request()
end

-- The widget may be (re)loaded while a test is already running.
noctalia.setUpdateInterval(state() == "running" and RUN_INTERVAL or IDLE_INTERVAL)
render()