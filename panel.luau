--!nonstrict
-- Details panel: ring gauge with a tick scale, stat tiles (download / upload /
-- ping), connection info. Pure renderer of the service's "snapshot" state;
-- test requests bump the nonce in "refresh_request". Announces itself through
-- "panel_open" so the service knows whether a result needs a notification.

local STATE_KEY = "snapshot"
local REQUEST_KEY = "refresh_request"
local PANEL_OPEN_KEY = "panel_open"

local snapshot = noctalia.state.get(STATE_KEY)
local spin = 0
local refreshHovered = false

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

local function gaugeMax()
    local value = tonumber(noctalia.getConfig("gauge_max"))
    if value == nil then
        return 500
    end
    return math.clamp(math.floor(value), 50, 5000)
end

local function tickStep()
    local value = tonumber(noctalia.getConfig("tick_step"))
    if value == nil then
        return 100
    end
    return math.clamp(math.floor(value), 5, 1000)
end

-- Color of the refresh glyph while a test runs (palette role or custom hex);
-- shared with the bar widget via the spin_color module.
local spinColor = require("./spin_color.luau")

local function muted(text, key)
    return ui.label({ key = key, text = text, color = "on_surface_variant", maxLines = 4 })
end

-- "Label / value" pair used for the connection info.
local function statRow(label, value)
    return ui.row({ justify = "space_between", gap = 8 }, {
        muted(label),
        ui.label({ text = value, color = "on_surface", maxLines = 2 }),
    })
end

-- Stat tile: the card from the sibling plugin, on a palette-role fill so it
-- follows the system theme.
local function statTile(label, value, unit, color)
    return ui.column({
        gap = 2,
        flexGrow = 1,
        align = "center",
        padding = 10,
        radius = 10,
        fill = "surface_container/0.5",
    }, {
        ui.label({ text = label, fontSize = 12, color = "on_surface_variant" }),
        ui.label({ text = value, fontSize = 22, fontWeight = "bold", color = color }),
        ui.label({ text = unit, fontSize = 11, color = "on_surface_variant" }),
    })
end

-- The ring has no native tick marks, so the scale is assembled from paint
-- transforms. Every tick/label sits in its own fixed-height wrapper; the
-- wrappers stack in the column, so each one's translateY compensates for its
-- cumulative layout offset and places the content on the circle. The tick
-- itself is rotated to point along the radius.
local GAUGE_BOX = 160
local RING_SIZE = 130
local TICK_RADIUS = 70
local LABEL_RADIUS = 52

-- Minimum angular spacing (degrees) between neighbouring scale labels: closer
-- than this and the numbers visually collide.
local MIN_LABEL_SPACING = 30

-- Build the tick scale: multiples of the step plus the gauge maximum. The
-- maximum replaces a crowding final step tick, and any tick whose label would
-- sit too close to the previous kept one is dropped, so a step that does not
-- divide the maximum evenly (e.g. max 500 / step 70) never produces
-- overlapping numbers.
local function tickValues()
    local max = gaugeMax()
    local step = tickStep()
    local values = {}
    local value = step
    while value <= max do
        table.insert(values, value)
        value += step
    end
    if #values == 0 then
        table.insert(values, max)
    elseif max % step ~= 0 then
        local last = values[#values]
        if (max - last) / max * 360 < MIN_LABEL_SPACING then
            -- The maximum matters more than the crowding step tick.
            table.remove(values)
        end
        table.insert(values, max)
    end
    local kept = {}
    local prevAngle = nil
    for _, v in ipairs(values) do
        local angle = v / max * 360
        if prevAngle == nil or angle - prevAngle >= MIN_LABEL_SPACING then
            table.insert(kept, v)
            prevAngle = angle
        end
    end
    -- The first tick sits just right of 12 o'clock and the maximum on it, so
    -- with a very small step they collide across the top; drop the first then.
    if #kept > 1 then
        local firstAngle = kept[1] / max * 360
        local lastAngle = kept[#kept] / max * 360
        if firstAngle + (360 - lastAngle) < MIN_LABEL_SPACING then
            table.remove(kept, 1)
        end
    end
    return kept
end

local function gaugeSection()
    local max = gaugeMax()
    local progress = 0
    if snapshot.download ~= nil then
        progress = math.clamp(tonumber(snapshot.download) / max, 0, 1)
    end
    local children = {}
    local slot = 0
    -- Place `child` with its centre at (dx, dy) inside the gauge box.
    local function place(child, dx, dy)
        slot += 1
        table.insert(children, ui.column({
            width = GAUGE_BOX,
            height = GAUGE_BOX,
            align = "center",
            justify = "center",
            translateX = dx - GAUGE_BOX / 2,
            translateY = dy - slot * GAUGE_BOX + GAUGE_BOX / 2,
        }, { child }))
    end
    place(ui.ring({
        progress = progress,
        fill = "primary",
        track = "surface_container/0.4",
        thickness = 3,
        width = RING_SIZE,
        height = RING_SIZE,
    }), GAUGE_BOX / 2, GAUGE_BOX / 2)
    for _, value in ipairs(tickValues()) do
        local angle = value / max * 360
        local radians = math.rad(angle)
        local sine = math.sin(radians)
        local cosine = math.cos(radians)
        local isMax = value == max
        place(ui.box({
            width = 2,
            height = 6,
            radius = 1,
            fill = isMax and "on_surface_variant" or "on_surface_variant/0.7",
            rotation = angle,
        }), GAUGE_BOX / 2 + TICK_RADIUS * sine, GAUGE_BOX / 2 - TICK_RADIUS * cosine)
        place(ui.label({
            text = tostring(value),
            width = 36,
            fontSize = 10,
            textAlign = "center",
            color = "on_surface_variant",
        }), GAUGE_BOX / 2 + LABEL_RADIUS * sine, GAUGE_BOX / 2 - LABEL_RADIUS * cosine)
    end
    return ui.column({ width = GAUGE_BOX, height = GAUGE_BOX }, children)
end

local function tilesSection()
    local mbps = tr("unit.mbps")
    return ui.row({ gap = 8 }, {
        statTile("↓ " .. tr("panel.download"), fmt(snapshot.download), mbps, "primary"),
        statTile("↑ " .. tr("panel.upload"), fmt(snapshot.upload), mbps, "tertiary"),
        statTile(tr("panel.ping"), snapshot.ping ~= nil and tostring(snapshot.ping) or "—", tr("unit.ms"), "on_surface"),
    })
end

-- True when an address looks like a routable public IPv4. The Yandex IP echo
-- can answer with loopback (server-side quirk), and such values carry no
-- information about the connection, so the panel hides them.
local function isPublicIp(value)
    local text = tostring(value)
    if text == "" then
        return false
    end
    if text:find("^127%.") or text:find("^10%.") or text:find("^192%.168%.") then
        return false
    end
    if text:find("^172%.") then
        local second = tonumber(text:match("^172%.([0-9]+)%."))
        if second ~= nil and second >= 16 and second <= 31 then
            return false
        end
    end
    if text:find("^100%.") then
        local second = tonumber(text:match("^100%.([0-9]+)%."))
        if second ~= nil and second >= 64 and second <= 127 then
            return false
        end
    end
    -- IPv6 loopback, unique-local and link-local.
    if text == "::1" or text:find("^f[cd]") or text:find("^fe80") then
        return false
    end
    return true
end

local function infoSection()
    local rows = {}
    if snapshot.isp ~= nil and snapshot.isp ~= "" then
        table.insert(rows, statRow(tr("panel.isp"), tostring(snapshot.isp)))
    end
    if snapshot.region ~= nil and snapshot.region ~= "" then
        table.insert(rows, statRow(tr("panel.region"), tostring(snapshot.region)))
    end
    if snapshot.ipv4 ~= nil and isPublicIp(snapshot.ipv4) then
        table.insert(rows, statRow(tr("panel.ipv4"), tostring(snapshot.ipv4)))
    end
    if snapshot.at ~= nil then
        table.insert(rows, statRow(tr("widget.tooltip.updated"), os.date("%d.%m %H:%M", snapshot.at)))
    end
    if #rows == 0 then
        return nil
    end
    return ui.column({ gap = 6, flexGrow = 1 }, rows)
end

local function stateView(state, detail)
    local children = {
        ui.label({
            text = tr("state." .. state .. ".title"),
            fontWeight = "bold",
            color = state == "error" and "error" or "on_surface",
        }),
        muted(tr("state." .. state .. ".hint")),
    }
    if detail ~= nil and detail ~= "" then
        table.insert(children, ui.label({ text = tostring(detail), color = "on_surface", maxLines = 4 }))
    end
    if state == "idle" then
        table.insert(children, ui.button({
            key = "test-now",
            text = tr("panel.test_now"),
            glyph = "refresh",
            variant = "primary",
            onClick = request,
        }))
    end
    return ui.column({ key = "state-" .. state, gap = 8 }, children)
end

local function body()
    if snapshot == nil then
        return {}
    end
    local state = snapshot.state
    if state == "ok" then
        return {
            ui.row({ gap = 16, align = "center" }, {
                gaugeSection(),
                infoSection(),
            }),
            tilesSection(),
        }
    elseif state == "running" then
        return { stateView("running") }
    end
    return { stateView(state, state == "error" and snapshot.error or nil) }
end

local function render()
    local running = snapshot ~= nil and snapshot.state == "running"
    panel.render(ui.column({ flexGrow = 1, gap = 16 }, {
        ui.row({ align = "center", justify = "space_between", gap = 8 }, {
            ui.label({ text = tr("title"), fontSize = 16, fontWeight = "bold", color = "on_surface", flexGrow = 1 }),
            -- The refresh control is a clickable container around a glyph (not a
            -- `ui.button`): buttons cannot carry a glyph color, and object glyphs
            -- in buttons need a newer plugin API. The container keeps the ghost
            -- look (transparent at rest, `hover` fill on hover) and lets the
            -- spinning glyph take the configured running color. The rotation sits
            -- on the glyph, NOT on the container: the container carries the
            -- tooltip, and a rotated node drags its tooltip around the circle.
            ui.row({
                key = "refresh",
                width = 34,
                height = 34,
                align = "center",
                justify = "center",
                radius = 9,
                fill = refreshHovered and "hover/0.5" or nil,
                tooltip = tr("panel.refresh"),
                onClick = request,
                onHover = "onRefreshHover",
            }, {
                ui.glyph({
                    name = "refresh",
                    size = 16,
                    color = running and spinColor.runningColor() or "on_surface_variant",
                    rotation = running and spin or 0,
                }),
            }),
            ui.button({
                glyph = "close",
                variant = "ghost",
                tooltip = tr("panel.close"),
                onClick = function()
                    panel.close()
                end,
            }),
        }),
        ui.scroll({ flexGrow = 1, gap = 12 }, body()),
    }))
end

noctalia.state.watch(STATE_KEY, function(value)
    if type(value) ~= "table" then
        return
    end
    snapshot = value
    -- Spin smoothly through frame ticks only while a test runs.
    panel.setNeedsFrameTick(value.state == "running")
    render()
end)

function onFrameTick(deltaMs)
    if snapshot ~= nil and snapshot.state == "running" then
        spin = (spin + deltaMs * 0.36) % 360
        render()
    end
end

function onRefreshHover(state, _key)
    refreshHovered = (state == "true")
    render()
end

function onOpen(_ctx)
    snapshot = noctalia.state.get(STATE_KEY)
    panel.setNeedsFrameTick(snapshot ~= nil and snapshot.state == "running")
    render()
    noctalia.state.set(PANEL_OPEN_KEY, true)
    -- Kick off the first test automatically when there are no results yet.
    if snapshot == nil or snapshot.state == "idle" then
        request()
    end
end

function onClose()
    noctalia.state.set(PANEL_OPEN_KEY, false)
end