local backdrop = require("backdrop")

describe("backdrop.nvim", function()
    before_each(function()
        backdrop._reset_for_testing()
    end)

    describe("setup", function()
        it("should initialize with default config", function()
            local success = pcall(backdrop.setup, {})
            assert.is_true(success)
        end)

        it("should merge user config with defaults", function()
            local success = pcall(backdrop.setup, {
                blend = 80,
                bg = "#ff0000",
            })
            assert.is_true(success)
        end)
        --
        -- it("should reject invalid blend values", function()
        --     local success, err = pcall(backdrop.setup, {
        --         blend = 150,
        --     })
        --     assert.is_false(success)
        --     assert.is_true(err:find("blend must be a number between 0 and 100") ~= nil)
        -- end)
        --
        -- it("should reject invalid hex colors", function()
        --     local success, err = pcall(backdrop.setup, {
        --         bg = "not-a-color", -- Invalid hex color
        --     })
        --     assert.is_false(success)
        --     assert.is_true(err:find("valid hex color") ~= nil)
        -- end)

        it("should handle multiple setup calls gracefully", function()
            backdrop.setup({})
            local success = pcall(backdrop.setup, {})
            assert.is_true(success)
        end)
    end)

    describe("window operations", function()
        it("should create and close backdrop windows", function()
            -- Create a test floating window
            local buf = vim.api.nvim_create_buf(false, true)
            local win = vim.api.nvim_open_win(buf, false, {
                relative = "editor",
                width = 50,
                height = 20,
                row = 5,
                col = 10,
                style = "minimal",
            })

            -- Test creating a backdrop
            local backdrop_win = backdrop.attach(win, { blend = 50 })

            if backdrop_win then
                assert.is_true(vim.api.nvim_win_is_valid(backdrop_win.winid))
                assert.equals(win, backdrop_win.parent)
            end

            -- Test closing
            backdrop.close(win)

            if backdrop_win then
                assert.is_false(vim.api.nvim_win_is_valid(backdrop_win.winid))
            end

            -- Clean up
            vim.api.nvim_win_close(win, true)
        end)

        it("should handle invalid window IDs gracefully", function()
            local success = pcall(backdrop.attach_to_win_id, 99999)
            assert.is_true(success)
        end)

        it("should not create backdrop for non-floating windows", function()
            vim.cmd("split")
            local win = vim.api.nvim_get_current_win()

            local backdrop_win = backdrop.attach(win)
            assert.is_nil(backdrop_win)

            vim.cmd("close")
        end)
    end)

    describe("transparency handling", function()
        it("should respect transparent backgrounds", function()
            vim.api.nvim_set_hl(0, "Normal", { fg = "#ffffff" }) -- No bg = transparent

            local buf = vim.api.nvim_create_buf(false, true)
            local win = vim.api.nvim_open_win(buf, false, {
                relative = "editor",
                width = 50,
                height = 20,
                row = 5,
                col = 10,
            })

            backdrop.setup({ transparent = true })
            local backdrop_win = backdrop.attach(win)

            -- Should not create backdrop on transparent backgrounds
            assert.is_nil(backdrop_win)

            vim.api.nvim_win_close(win, true)
        end)
    end)

    describe("z-index handling", function()
        it("should use the configured z-index when provided", function()
            vim.o.termguicolors = true
            vim.api.nvim_set_hl(0, "Normal", { fg = "#ffffff", bg = "#000000" })

            local buf = vim.api.nvim_create_buf(false, true)
            local win = vim.api.nvim_open_win(buf, false, {
                relative = "editor",
                width = 50,
                height = 20,
                row = 5,
                col = 10,
                style = "minimal",
            })

            local backdrop_win = backdrop.attach(win, { zindex = 45 })
            assert.is_not_nil(backdrop_win)
            assert.equals(45, vim.api.nvim_win_get_config(backdrop_win.winid).zindex)

            backdrop.close(win)
            vim.api.nvim_win_close(win, true)
        end)
    end)

    -- describe("shading feature", function()
    --     it("should create shading backdrop with characters", function()
    --         local buf = vim.api.nvim_create_buf(false, true)
    --         local win = vim.api.nvim_open_win(buf, false, {
    --             relative = "editor",
    --             width = 50,
    --             height = 20,
    --             row = 5,
    --             col = 10,
    --             style = "minimal",
    --         })
    --
    --         local backdrop_win = backdrop.attach(win, {
    --             shading = {
    --                 char = "░",
    --                 density = 1,
    --                 fg = "#808080"
    --             }
    --         })
    --
    --         if backdrop_win then
    --             assert.is_true(vim.api.nvim_win_is_valid(backdrop_win.winid))
    --
    --             -- Check if buffer has content (shading characters)
    --             local lines = vim.api.nvim_buf_get_lines(backdrop_win.bufnr, 0, 5, false)
    --             assert.is_true(#lines > 0)
    --             assert.is_true(lines[1]:find("░")) -- Should contain shading char
    --         end
    --
    --         backdrop.close(win)
    --         vim.api.nvim_win_close(win, true)
    --     end)
    --
    --     it("should validate shading configuration", function()
    --         local success = pcall(backdrop.setup, {
    --             shading = {
    --                 char = 123, -- Invalid: should be string
    --                 fg = "zzzz",
    --             }
    --         })
    --         assert.is_false(success)
    --     end)
    -- end)
end)
