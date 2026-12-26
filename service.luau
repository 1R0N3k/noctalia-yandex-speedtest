--!nonstrict
-- Headless engine. The only entry that runs `internetometer`: it executes
-- `internetometer -all -json` on demand, normalizes the result, and publishes
-- it as the "snapshot" state. The widget and panel only render that snapshot.
-- A test is requested by bumping the nonce in "refresh_request" or by the
-- IPC event "refresh". The last result is persisted as a single record.

local STATE_KEY = "snapshot"
local REQUEST_KEY = "refresh_request"
local PANEL_OPEN_KEY = "panel_open"
local LAST_FILE = "last.json"

local inFlight = false
local lastNonce = 0

local function tr(key, args)
    return noctalia.tr(key, args)
end

local function command()
    local value = noctalia.getConfig("command")
    if type(value) ~= "string" or value == "" then
        return "internetometer"
    end
    return value
end

local function timeoutSec()
    local value = tonumber(noctalia.getConfig("timeout_sec"))
    if value == nil then
        return 30
    end
    return math.clamp(math.floor(value), 10, 300)
end

-- The CLI reports latency as fractional milliseconds; show whole ones.
local function roundPing(value)
    local number = tonumber(value)
    if number == nil then
        return nil
    end
    return math.round(number)
end

local function publish(state, extra)
    extra = extra or {}
    noctalia.state.set(STATE_KEY, {
        state = state,
        error = extra.error,
        at = extra.at,
        download = extra.download,
        upload = extra.upload,
        ping = extra.ping,
        isp = extra.isp,
        region = extra.region,
        ipv4 = extra.ipv4,
    })
end

-- The single persisted record: the last completed test.
local function lastPath()
    local dir = noctalia.pluginDataDir()
    if dir == nil then
        return nil
    end
    return dir .. "/" .. LAST_FILE
end

local function loadLast()
    local path = lastPath()
    if path == nil then
        return nil
    end
    local raw = noctalia.readFile(path)
    if raw == nil then
        return nil
    end
    local ok, decoded = pcall(function()
        return noctalia.json.decode(raw)
    end)
    if ok and type(decoded) == "table" then
        return decoded
    end
    return nil
end

local function saveLast(entry)
    local path = lastPath()
    if path == nil then
        return
    end
    local encoded = noctalia.json.encode(entry)
    if encoded ~= nil then
        noctalia.writeFile(path, encoded)
    end
end

local function fail(message)
    publish("error", { error = message })
end

-- Notify only when the details panel is closed: with the panel open the user
-- watches the result arrive in it, and a toast would be noise.
local function notifyDone(entry)
    if noctalia.state.get(PANEL_OPEN_KEY) == true then
        return
    end
    noctalia.notify(tr("notify.test_done"), tr("notify.test_body", {
        download = string.format("%.0f", entry.download),
        upload = string.format("%.0f", entry.upload),
        ping = tostring(entry.ping ~= nil and entry.ping or "?"),
    }))
end

local function runTest()
    if inFlight then
        return
    end
    local cmd = command()
    if not noctalia.commandExists(cmd) then
        publish("missing_dependency", nil)
        return
    end
    inFlight = true
    publish("running", nil)
    local seconds = timeoutSec()
    local started = noctalia.runAsync({ cmd, "-all", "-json", "-lang", tr("cli_lang"), "-timeout", seconds .. "s" }, function(result)
        inFlight = false
        if result.timedOut then
            fail(tr("error.timed_out"))
            return
        end
        local ok, decoded = pcall(function()
            return noctalia.json.decode(result.stdout or "")
        end)
        if not ok or type(decoded) ~= "table" then
            -- 127 is the shell's "command not found".
            if result.exitCode == 127 then
                publish("missing_dependency", nil)
                return
            end
            fail(tr("error.invalid_json"))
            return
        end
        local download = tonumber(decoded.download_mbps)
        local upload = tonumber(decoded.upload_mbps)
        -- A failed measurement leaves the speeds out, or the CLI swallows the
        -- error and reports zero: neither is a result.
        if download == nil or upload == nil or download <= 0 or upload <= 0 then
            fail(tr("error.test_failed"))
            return
        end
        local entry = {
            at = os.time(),
            download = download,
            upload = upload,
            ping = roundPing(decoded.latency_ms),
            isp = decoded.isp,
            region = decoded.region,
            ipv4 = decoded.ipv4,
        }
        publish("ok", {
            at = entry.at,
            download = download,
            upload = upload,
            ping = entry.ping,
            isp = entry.isp,
            region = entry.region,
            ipv4 = decoded.ipv4,
        })
        saveLast(entry)
        notifyDone(entry)
    end, (seconds + 15) * 1000)
    if not started then
        inFlight = false
        fail(tr("error.failed_to_start"))
    end
end

noctalia.state.watch(REQUEST_KEY, function(value)
    if type(value) ~= "table" then
        return
    end
    local nonce = tonumber(value.nonce) or 0
    if nonce == lastNonce then
        return
    end
    lastNonce = nonce
    runTest()
end)

-- Shell-driven trigger for testing and keybinds:
-- `noctalia msg plugin 1R0N3k/yandex-speedtest:service all refresh`.
function onIpc(event, _payload)
    if event == "refresh" then
        runTest()
    end
end

-- Initial load: restore the last result (or idle / missing-dependency state).
-- Never auto-run a test on load.
local pending = noctalia.state.get(REQUEST_KEY)
lastNonce = type(pending) == "table" and (tonumber(pending.nonce) or 0) or 0
if noctalia.commandExists(command()) then
    local last = loadLast()
    if last ~= nil and tonumber(last.download) ~= nil then
        publish("ok", {
            at = last.at,
            download = last.download,
            upload = last.upload,
            ping = roundPing(last.ping),
            isp = last.isp,
            region = last.region,
            ipv4 = last.ipv4,
        })
    else
        publish("idle", nil)
    end
else
    publish("missing_dependency", nil)
end