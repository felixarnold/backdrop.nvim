local util = require("backdrop.util")

describe("backdrop.util", function()
    describe("color blending", function()
        it("should blend colors correctly", function()
            local result = util.blend("#ff0000", "#0000ff", 0.5)
            assert.equals("#800080", result) -- Red + Blue at 50% = Purple
        end)

        it("should handle edge cases", function()
            local result1 = util.blend("#ff0000", "#0000ff", 0.0)
            assert.equals("#0000ff", result1) -- 0% alpha = background

            local result2 = util.blend("#ff0000", "#0000ff", 1.0)
            assert.equals("#ff0000", result2) -- 100% alpha = foreground
        end)
    end)

    describe("transparency detection", function()
        before_each(function()
            vim.cmd("doautocmd ColorScheme")
        end)

        it("should update transparency cache after ColorScheme event", function()
            vim.api.nvim_set_hl(0, "Normal", { fg = "#ffffff", bg = nil })
            assert.is_true(util.is_transparent(), "Should detect initial transparent background")

            vim.api.nvim_set_hl(0, "Normal", { fg = "#ffffff", bg = "#000000" })
            assert.is_true(util.is_transparent(), "Should still be true because the value is cached")

            vim.cmd("doautocmd ColorScheme")
            assert.is_false(util.is_transparent(), "Should detect opaque background after cache reset")
        end)
    end)
end)
