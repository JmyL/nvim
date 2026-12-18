-- Adds git related signs to the gutter, as well as utilities for managing changes
-- NOTE: gitsigns is already included in init.lua but contains only the base
-- config. This will add also the recommended keymaps.

return {
  {
    'lewis6991/gitsigns.nvim',
    enabled = true,
    opts = {
      signs = {
        add = { text = '+' },
        change = { text = '~' },
        delete = { text = '_' },
        topdelete = { text = '‾' },
        changedelete = { text = '~' },
      },
      on_attach = function(bufnr)
        local gitsigns = require 'gitsigns'

        local function map(mode, l, r, opts)
          opts = opts or {}
          opts.buf = bufnr
          vim.keymap.set(mode, l, r, opts)
        end

        -- Navigation
        map('n', ']c', function()
          if vim.wo.diff then
            vim.cmd.normal { ']c', bang = true }
          else
            gitsigns.nav_hunk 'next'
          end
        end, { desc = 'Jump to next git [c]hange' })

        map('n', '[c', function()
          if vim.wo.diff then
            vim.cmd.normal { '[c', bang = true }
          else
            gitsigns.nav_hunk 'prev'
          end
        end, { desc = 'Jump to previous git [c]hange' })

        -- Actions
        -- visual mode
        map('v', '<leader>gp', function()
          gitsigns.stage_hunk { vim.fn.line '.', vim.fn.line 'v' }
        end, { desc = 'git [p]ut hunk' })
        map('v', '<leader>gg', function()
          gitsigns.reset_hunk { vim.fn.line '.', vim.fn.line 'v' }
        end, { desc = 'git [g]et hunk' })
        -- normal mode
        map('n', '<leader>gp', gitsigns.stage_hunk, { desc = '[G]it [P]ut hunk' })
        map('n', '<leader>gg', gitsigns.reset_hunk, { desc = '[G]it [G]et hunk' })
        map('n', '<leader>gP', gitsigns.stage_buffer, { desc = '[G]it [S]tage buffer' })
        map('n', '<leader>gG', gitsigns.reset_buffer, { desc = '[G]it [R]eset buffer' })
        map('n', '<leader>gu', gitsigns.stage_hunk, { desc = '[G]it [U]ndo stage hunk' })
        map('n', '<leader>go', gitsigns.preview_hunk, { desc = '[G]it Pre[v]iew hunk' })
        map('n', '<leader>gd', gitsigns.diffthis, { desc = '[G]it [d]iff against index' })
        map('n', '<leader>gD', function()
          gitsigns.diffthis '@'
        end, { desc = '[G]it [D]iff against last commit' })

        -- Base-diff mode: gutter signs, ]c/[c, hunk preview and diffthis
        -- then show/compare against the branch base (same detection as
        -- <leader>sc) instead of the index. diffthis() follows the base;
        -- gD stays pinned to the last commit. Global: applies to every
        -- buffer (and new ones), so <leader>sc file-hopping keeps base mode.
        map('n', '<leader>gc', function()
          if vim.g.gitsigns_base then
            gitsigns.reset_base(true)
            vim.g.gitsigns_base = nil
            vim.notify('gitsigns: base mode off (diff vs index)', vim.log.levels.INFO)
          else
            local base = require('custom.git-base').detect()
            if not base then
              vim.notify('Could not detect a base branch for current HEAD', vim.log.levels.WARN)
              return
            end
            gitsigns.change_base(base, true)
            vim.g.gitsigns_base = base
            vim.notify(('gitsigns: base mode on (diff vs %s, all buffers)'):format(base), vim.log.levels.INFO)
          end
        end, { desc = 'Toggle [G]it [c]ompare with base' })
        -- Toggles
        map('n', '<leader>gB', gitsigns.toggle_current_line_blame, { desc = 'Toggle [G]it show [B]lame line' })
        map('n', '<leader>gV', gitsigns.preview_hunk_inline, { desc = 'Toggle [G]it [V]iew deleted inline' })
      end,
    },
  },
}
