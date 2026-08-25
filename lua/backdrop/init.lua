local M = {}
local util = require("backdrop.util")

local id = 0
local backdrops = {}

---@class backdrop.Config.Theme
---@field color string | nil
---@field blend? number

---@class backdrop.Config.AttachOn
---@field filetypes string[]

---@class backdrop.Config
---@field dark? backdrop.Config.Theme
---@field light? backdrop.Config.Theme
---@field color? string
---@field blend? number
---@field disable_if_editor_transparent? boolean
---@field attach_on? backdrop.Config.AttachOn
---@field zindex? number Absolute z-index for the backdrop window (default: parent z-index - 1)
---@field win? table Additional window options to pass to the backdrop window

---@class backdrop.Window
---@field id number Unique identifier for this backdrop
---@field winid number Window ID
---@field bufnr number Buffer ID
---@field parent number Parent window ID
---@field opts backdrop.Config Configuration options

---@type backdrop.Config
local defaults = {
    disable_if = nil, ---@type (fun(parent_winid: number):boolean)|nil
    on_open = nil, ---@type (fun(backdrop: backdrop.Window))|nil
    on_close = nil, ---@type (fun(backdrop: backdrop.Window))|nil
    dark = {
        color = "#000000",
        blend = 60,
    },
    light = {
        color = "#FFFFFF",
        blend = 60,
    },
    disable_if_editor_transparent = true,
}

local config = vim.deepcopy(defaults)

---@param opts backdrop.Config
function M.setup(opts)
    if opts then
        if opts.blend and (type(opts.blend) ~= "number" or opts.blend < 0 or opts.blend > 100) then
            local msg = "backdrop.nvim: blend must be a number between 0 and 100"
            vim.notify(msg, vim.log.levels.ERROR, { title = "backdrop.nvim" })
            opts.blend = nil
        end

        if opts.color and type(opts.color) ~= "string" then
            local msg = "backdrop.nvim: bg must be a hex color string"
            vim.notify(msg, vim.log.levels.ERROR, { title = "backdrop.nvim" })
            opts.color = nil
        end

        if opts.color and not opts.color:match("^#%x%x%x%x%x%x$") then
            local msg = "backdrop.nvim: bg must be a valid hex color (e.g., #ff0000)"
            vim.notify(msg, vim.log.levels.ERROR, { title = "backdrop.nvim" })
            opts.color = nil
        end

        if opts.zindex and type(opts.zindex) ~= "number" then
            local msg = "backdrop.nvim: zindex must be a number"
            vim.notify(msg, vim.log.levels.ERROR, { title = "backdrop.nvim" })
            opts.zindex = nil
        end
    end

    config = vim.tbl_deep_extend('force', config, opts or {})

    if config.attach_on and config.attach_on.filetypes and #config.attach_on.filetypes > 0 then
        local group = vim.api.nvim_create_augroup("BackdropAttach", { clear = true })
        vim.api.nvim_create_autocmd("FileType", {
            group = group,
            pattern = config.attach_on.filetypes,
            callback = function(args)
                local bufnr = args.buf

                vim.schedule(function()
                    local found_winid = nil
                    for _, winid in ipairs(vim.api.nvim_list_wins()) do
                        if vim.api.nvim_win_get_buf(winid) == bufnr then
                            if vim.api.nvim_win_get_config(winid).relative ~= "" then
                                found_winid = winid
                                break
                            end
                        end
                    end

                    if found_winid then
                        M.attach(found_winid, config)
                    end
                end)
            end,
        })
    end

    -- Set up autocmd to recreate backdrops after colorscheme changes
    vim.api.nvim_create_autocmd("ColorScheme", {
        group = vim.api.nvim_create_augroup("backdrop_refresh", { clear = true }),
        callback = function()
            M.refresh()
        end,
    })
end

---@param parent number The parent window ID
---@param opts? backdrop.Config
---@return backdrop.Window | nil
local function create_backdrop(parent, opts)
    opts = vim.tbl_deep_extend('force', {}, config, opts or {})

    if opts.disable_if_editor_transparent then
        local normal_hl = vim.api.nvim_get_hl(0, { name = "Normal", link = false })
        if normal_hl.bg == nil then
            return nil
        end
    end

    if type(opts.disable_if) == "function" and opts.disable_if(parent) then
        return nil
    end

    local parent_config = vim.api.nvim_win_get_config(parent)
    if parent_config.relative == "" then
        return nil
    end

    if not vim.o.termguicolors then
        return
    end

    local backdrop_bg = opts.color ~= nil and opts.color
        or opts[vim.o.background].color
    local winblend = opts.blend ~= nil and opts.blend
        or opts[vim.o.background].blend

    id = id + 1

    local hl_group_name = ("Backdrop_%d"):format(id)

    vim.api.nvim_set_hl(0, hl_group_name, { bg = backdrop_bg })

    local bufnr = vim.api.nvim_create_buf(false, true)
    util.bo(bufnr, {
        buftype = "nofile",
        filetype = "backdrop_window",
        swapfile = false,
        bufhidden = "wipe",
        modifiable = false,
    })

    local zindex = opts.zindex or ((parent_config.zindex or 50) - 1)
    local winid = vim.api.nvim_open_win(bufnr, false, {
        relative = "editor",
        width = vim.o.columns,
        height = vim.o.lines,
        row = 0,
        col = 0,
        style = "minimal",
        border = "none",
        zindex = zindex,
        focusable = false,
    })

    util.wo(winid, {
        winhighlight = "Normal:" .. hl_group_name,
        winblend = winblend,
        colorcolumn = "",
        cursorline = false,
        cursorcolumn = false,
        number = false,
        relativenumber = false,
        signcolumn = "no",
        foldcolumn = "0",
        wrap = false,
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

    if type(opts.on_open) == "function" then
        opts.on_open(backdrop)
    end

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
---@param opts? backdrop.Config
---@return backdrop.Window|nil
function M.attach(winid, opts)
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

    if type(backdrop.opts.on_close) == "function" then
        backdrop.opts.on_close(backdrop)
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
            M.attach(winid, backdrop.opts)
        else
            M.close(winid)
        end
    end
end

function M.attach_to_win_id(win_id, opts)
    if not win_id then
        local msg = "backdrop.nvim: win_id is required"
        vim.notify(msg, vim.log.levels.ERROR, { title = "backdrop.nvim" })
        error(msg)
    end

    if win_id == 0 then
        win_id = vim.api.nvim_get_current_win()
    end

    if not vim.api.nvim_win_is_valid(win_id) then
        local msg = "backdrop.nvim: Invalid window ID: " .. win_id
        return vim.notify(msg, vim.log.levels.WARN, { title = "backdrop.nvim" })
    end

    local win_config = vim.api.nvim_win_get_config(win_id)
    if win_config.relative == "" then
        return vim.notify("backdrop.nvim: Window is not floating, backdrop not created",
            vim.log.levels.WARN,
            { title = "backdrop.nvim" })
    end

    opts = vim.tbl_deep_extend('force', config, opts or {})

    M.attach(win_id, opts)
end

function M._reset_for_testing()
    backdrops = {}
    id = 0
    config = vim.deepcopy(defaults)
    vim.cmd("augroup backdrop_refresh | autocmd! | augroup END")
    vim.cmd("augroup BackdropAttach | autocmd! | augroup END")
end

return M
