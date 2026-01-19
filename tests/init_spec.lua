local eq = require("luassert.assertions").equals
local backdrop = require("backdrop") -- Load your main plugin module
local helpers = require("tests.helpers") -- A potential helper module for common test setup/teardown

describe("backdrop.nvim", function()
  before_each(function()
    -- Reset plugin state before each test
    backdrop.close_all() -- You'd need to add this function to your plugin (see below)
    backdrop.setup({
      transparent = false, -- Ensure consistent behavior for tests
      blend = 50,
      -- ... other defaults
    })
  end)

  after_each(function()
    -- Clean up any windows/buffers created
    backdrop.close_all() -- Again, needs to be implemented
    -- Restore original autocommands if necessary, though `augroup` with clear=true helps.
  end)

  describe("#setup()", function()
    it("should initialize with default config", function()
      -- Initial setup is done in before_each
      -- Check if config is set (you might need a getter for config in backdrop.nvim)
      -- For example, if you expose backdrop.get_config()
      -- local config = backdrop.get_config()
      -- eq(config.transparent, false)
    end)

    it("should extend default config with user options", function()
      backdrop.setup({ blend = 75, bg = "#FF00FF" })
      -- Assert that blend is now 75 and bg is #FF00FF
    end)
  end)

  describe("#create() and #close()", function()
    it("should create and close a backdrop for a floating window", function()
      -- 1. Create a dummy floating window to attach the backdrop to
      local winid, bufnr = helpers.create_dummy_floating_window()

      -- 2. Create the backdrop
      local b = backdrop.attach(winid)
      assert.truthy(b, "Backdrop should be created")
      assert.is_number(b.winid, "Backdrop winid should be a number")
      assert.is_number(b.bufnr, "Backdrop bufnr should be a number")
      assert.is_true(vim.api.nvim_win_is_valid(b.winid), "Backdrop window should be valid")

      -- 3. Close the backdrop
      backdrop.close(winid)
      assert.is_false(vim.api.nvim_win_is_valid(b.winid), "Backdrop window should be closed")

      -- Clean up dummy window
      vim.api.nvim_win_close(winid, true)
      vim.api.nvim_buf_delete(bufnr, { force = true })
    end)

    it("should recreate backdrop on refresh if parent window is valid", function()
      -- Test the refresh logic by creating a backdrop, then calling refresh
      -- and asserting the old backdrop winid is gone and a new one exists
      local winid, bufnr = helpers.create_dummy_floating_window()
      local b_old = backdrop.attach(winid)
      local old_backdrop_winid = b_old.winid

      backdrop.refresh()

      local b_new = backdrop["backdrops"][winid] -- Access internal state for testing
      assert.truthy(b_new, "New backdrop should exist")
      assert.is_false(vim.api.nvim_win_is_valid(old_backdrop_winid), "Old backdrop window should be invalid")
      assert.is_true(vim.api.nvim_win_is_valid(b_new.winid), "New backdrop window should be valid")

      vim.api.nvim_win_close(winid, true)
      vim.api.nvim_buf_delete(bufnr, { force = true })
    end)

    it("should close backdrop when parent window is closed", function()
        local winid, bufnr = helpers.create_dummy_floating_window()
        local b = backdrop.attach(winid)
        local backdrop_winid = b.winid
        assert.is_true(vim.api.nvim_win_is_valid(backdrop_winid), "Backdrop winid should be valid before parent close")

        vim.api.nvim_win_close(winid, true) -- Close the parent window

        -- Wait a bit for autocmd to trigger and close the backdrop
        vim.wait(50) -- Adjust as needed, sometimes autocmds are not immediate in tests

        assert.is_false(vim.api.nvim_win_is_valid(backdrop_winid), "Backdrop winid should be invalid after parent close")
        vim.api.nvim_buf_delete(bufnr, { force = true })
    end)
  end)

  -- Add tests for the new automatic attachment logic (FileType/BufWinEnter)
  describe("automatic attachment", function()
    it("should attach backdrop on configured filetype", function()
      backdrop.setup({ attach_on = { filetypes = { "test_ft" } } })
      local winid, bufnr = helpers.create_dummy_floating_window()
      vim.bo[bufnr].filetype = "test_ft" -- Manually set filetype to trigger autocmd

      vim.wait(50) -- Give time for autocmd to fire

      assert.truthy(backdrop["backdrops"][winid], "Backdrop should be created for test_ft")

      vim.api.nvim_win_close(winid, true)
      vim.api.nvim_buf_delete(bufnr, { force = true })
    end)
  end)
end)
