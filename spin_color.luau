--!nonstrict
-- Shared resolver for the test-animation color used by the bar widget and the
-- details panel (the "running_color" / "running_color_custom" settings).
-- Returns a palette role token (resolved live against the system theme) or a
-- custom hex value; anything unexpected falls back to "primary".

-- Palette roles offered by the "running_color" select in plugin.toml; keep
-- this list and the select options in sync.
local SPIN_ROLES = {
    primary = true,
    secondary = true,
    tertiary = true,
    error = true,
    on_surface = true,
}

local function runningColor()
    local mode = noctalia.getConfig("running_color")
    if mode == "custom" then
        local hex = noctalia.getConfig("running_color_custom")
        if type(hex) == "string" and hex:match("^#%x+$") and (#hex == 7 or #hex == 9) then
            return hex
        end
        return "primary"
    end
    if type(mode) == "string" and SPIN_ROLES[mode] then
        return mode
    end
    return "primary"
end

return {
    runningColor = runningColor,
    roles = SPIN_ROLES,
}