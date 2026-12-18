-- GitHub-style diff review: file panel + per-file diff view for a git rev.
-- <tab>/<s-tab> cycle between file diffs without returning to the panel;
-- folds hide unchanged context, zo/zR expand it (like GitHub "expand").
return {
  'sindrets/diffview.nvim',
  cmd = { 'DiffviewOpen', 'DiffviewClose', 'DiffviewToggleFiles', 'DiffviewFocusFiles', 'DiffviewRefresh', 'DiffviewFileHistory' },
  keys = {
    {
      '<leader>gV',
      function()
        -- Same base detection as <leader>sc, <leader>gc and <leader>gC.
        local base = require('custom.git-base').detect()
        if not base then
          vim.notify('Could not detect a base branch for current HEAD', vim.log.levels.WARN)
          return
        end
        vim.cmd(('DiffviewOpen %s...HEAD'):format(base))
      end,
      desc = '[G]it diff [V]iew vs base (diffview)',
    },
  },
  opts = {
    keymaps = {
      file_panel = {
        -- <leader>e in the file panel: open the diff for the entry under the
        -- cursor and focus it (diffview's focus_entry action, not mapped by
        -- default). In the diff view <leader>e keeps the default
        -- focus_files, so one key round-trips panel <-> diff window.
        { 'n', '<leader>e', function()
          require('diffview.actions').focus_entry()
        end, { desc = 'Open the diff for the selected file and focus it' } },
      },
    },
  },
}
