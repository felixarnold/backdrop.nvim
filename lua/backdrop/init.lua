local M = {}
local util = require("backdrop.util")

local id = 0
local backdrops = {}

---@class backdrop.Config
---@field bg? string | nil Background color (default: "#000000")
---@field blend? number Blend level 0-100 (default: 60)
---@field transparent? boolean Whether to respect transparent backgrounds (default: true)
---@field win? table Additional window options to pass to the backdrop window

---@class backdrop.Window
---@field id number Unique identifier for this backdrop
---@field winid number Window ID
---@field bufnr number Buffer ID
---@field parent number Parent window ID
---@field opts backdrop.Config Configuration options

---@type backdrop.Config
local config = {
    transparent = true,
    bg = "#000000",
    blend = 60,
}

local initialized = false

---@param opts backdrop.Config
function M.setup(opts)
    if initialized then
        return vim.notify("snacks.nvim is already setup", vim.log.levels.ERROR, { title = "snacks.nvim" })
    end
    initialized = true

    config = vim.tbl_deep_extend('force', config, opts or {})

    -- Set up autocmd to recreate backdrops after colorscheme changes
    vim.api.nvim_create_autocmd("ColorScheme", {
        group = vim.api.nvim_create_augroup("backdrop_refresh", { clear = true }),
        callback = function()
            M.refresh()
        end,
    })
end

---@param parent number The parent window ID
---@param opts? backdrop.Config | number | boolean
---@return backdrop.Window | nil
local function create_backdrop(parent, opts)
    opts = vim.tbl_deep_extend('force', {}, config, opts or {})
    opts = type(opts) == "number" and { blend = opts } or opts
    opts = opts == true and {} or opts
    opts = vim.tbl_extend("force", { bg = "#000000", blend = 60, transparent = true }, opts)

    local parent_config = vim.api.nvim_win_get_config(parent)
    local zindex = parent_config.zindex or 50

    if (util.is_transparent() and opts.transparent)
        or not vim.o.termguicolors
        or opts.blend == 100
        or parent_config.relative == ""
    then
        return nil
    end

    local bg = opts.bg
    local winblend = opts.blend
    if not opts.transparent then
        if util.is_transparent() then
            bg = nil
        else
            bg = util.blend(util.color("Normal", "bg"), bg, winblend / 100)
        end
        winblend = 0
    end

    id = id + 1

    local hl_group = ("Backdrop_%s"):format(bg and bg:sub(2) or "T")
    vim.api.nvim_set_hl(0, hl_group, { bg = bg })

    local bufnr = vim.api.nvim_create_buf(false, true)
    util.bo(bufnr, {
        buftype = "nofile",
        filetype = "backdrop_window",
        swapfile = false,
        bufhidden = "wipe",
    })

    local winid = vim.api.nvim_open_win(bufnr, false, {
        relative = "editor",
        width = vim.o.columns,
        height = vim.o.lines,
        row = 0,
        col = 0,
        style = "minimal",
        border = "none",
        zindex = zindex - 1,
        focusable = false,
    })

    util.wo(winid, {
        winhighlight = "Normal:" .. hl_group,
        winblend = winblend,
        colorcolumn = "",
    })

    if opts.win then
        util.wo(winid, opts.win)
    end

    local backdrop = {
        id = id,
        winid = winid,
        bufnr = bufnr,
        parent = parent,
        opts = opts,
    }

    backdrops[parent] = backdrop

    vim.api.nvim_create_autocmd("WinClosed", {
        pattern = tostring(parent),
        callback = function()
            M.close(parent)
        end,
        once = true,
    })

    return backdrop
end

---@param winid number Window ID
---@param opts? backdrop.Config|number|boolean
---@return backdrop.Window|nil
function M.create(winid, opts)
    M.close(winid)

    local backdrop = create_backdrop(winid, opts)
    return backdrop
end

---@param winid number Window ID
function M.close(winid)
    local backdrop = backdrops[winid]
    if not backdrop then
        return
    end

    if backdrop.winid and vim.api.nvim_win_is_valid(backdrop.winid) then
        vim.api.nvim_win_close(backdrop.winid, true)
    end

    if backdrop.bufnr and vim.api.nvim_buf_is_valid(backdrop.bufnr) then
        vim.api.nvim_buf_delete(backdrop.bufnr, { force = true })
    end

    backdrops[winid] = nil
end

function M.refresh()
    local active = vim.deepcopy(backdrops)
    for winid, backdrop in pairs(active) do
        if vim.api.nvim_win_is_valid(winid) then
            M.create(winid, backdrop.opts)
        else
            M.close(winid)
        end
    end
end

function M.retrofit(win_id, opts)
    if not win_id or win_id == 0 or not vim.api.nvim_win_is_valid(win_id) then
        vim.notify("Backdrop: Invalid window ID", vim.log.levels.ERROR)
        return
    end

    opts = vim.tbl_deep_extend('force', config, opts or {})

    M.create(win_id, opts)
end

return M
