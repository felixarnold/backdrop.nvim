local M = {}

---@param fg string foreground color
---@param bg string background color
---@param alpha number number between 0 and 1. 0 results in bg, 1 results in fg
function M.blend(fg, bg, alpha)
    local bg_rgb = { tonumber(bg:sub(2, 3), 16), tonumber(bg:sub(4, 5), 16), tonumber(bg:sub(6, 7), 16) }
    local fg_rgb = { tonumber(fg:sub(2, 3), 16), tonumber(fg:sub(4, 5), 16), tonumber(fg:sub(6, 7), 16) }
    local blend = function(i)
        local ret = (alpha * fg_rgb[i] + ((1 - alpha) * bg_rgb[i]))
        return math.floor(math.min(math.max(0, ret), 255) + 0.5)
    end
    return string.format("#%02x%02x%02x", blend(1), blend(2), blend(3))
end

---@param group string|string[] hl group to get color from
---@param prop? string property to get. Defaults to "fg"
function M.color(group, prop)
    group = type(group) == "table" and group or { group }
    prop = prop or "fg"
    ---@cast group string[]
    for _, g in ipairs(group) do
        local hl = vim.api.nvim_get_hl(0, { name = g, link = false })
        if hl[prop] then
            return string.format("#%06x", hl[prop])
        else
            return nil
        end
    end
end

---@param win number
---@param wo table<string,any>
function M.wo(win, wo)
    for k, v in pairs(wo or {}) do
        if k == "winhighlight" and type(v) == "table" then
            local parts = {} ---@type string[]
            for kk, vv in pairs(v) do
                if vv ~= "" then
                    parts[#parts + 1] = ("%s:%s"):format(kk, vv)
                end
            end
            v = table.concat(parts, ",")
        end
        vim.api.nvim_set_option_value(k, v, { scope = "local", win = win })
    end
end

---@param buf number
---@param bo table<string,any>
function M.bo(buf, bo)
    for k, v in pairs(bo or {}) do
        vim.api.nvim_set_option_value(k, v, { buf = buf })
    end
end

local function get_editor_bg()
    return M.color({ "Normal" }, "bg")
end

local transparent = nil
local autocmd_created = false
function M.is_transparent()
    if not autocmd_created then
        vim.api.nvim_create_autocmd("ColorScheme", {
            group = vim.api.nvim_create_augroup("backdrop_util_transparent", { clear = true }),
            callback = function()
                transparent = nil
            end,
        })
        autocmd_created = true
    end

    if transparent ~= nil then
        return transparent
    end

    transparent = get_editor_bg() == nil

    return transparent
end

return M
