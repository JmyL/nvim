-- :Git follows the current file's repo. Keep the directory Neovim was
-- started in so <leader>gs can still open that clone after editing a
-- file outside it (oil/:cd must not steal this).
local launch_cwd = vim.fn.getcwd()

-- Last cursor line per status buffer, keyed by bufname. Fugitive forces the
-- cursor to line 1 when revisiting a status buffer that is already displayed
-- (s:StatusCommand runs a bare `1`) and a re-created one starts at line 1
-- after bufhidden=delete wiped it, so remember where we left off and put the
-- cursor back once fugitive is done moving it around.
local git_status_cursors = {}

local function is_status_buffer(buf)
  return vim.bo[buf].filetype == 'fugitive' and vim.api.nvim_buf_get_name(buf):match '^fugitive://.*//$' ~= nil
end

local function save_status_cursor()
  local buf = vim.api.nvim_get_current_buf()
  if is_status_buffer(buf) then
    git_status_cursors[vim.api.nvim_buf_get_name(buf)] = vim.fn.line '.'
  end
end

local function restore_status_cursor()
  -- Everything fugitive does to the cursor happens synchronously inside the
  -- :Git command below; scheduling lands the restore after all of it.
  vim.schedule(function()
    local buf = vim.api.nvim_get_current_buf()
    local line = git_status_cursors[vim.api.nvim_buf_get_name(buf)]
    if not is_status_buffer(buf) or not line or line > vim.api.nvim_buf_line_count(buf) then
      return
    end
    vim.cmd('normal! ' .. line .. 'G')
  end)
end

local function git_status_open(git_dir)
  save_status_cursor()
  vim.cmd(vim.fn['fugitive#Command'](0, 0, 0, 0, '', '++curwin', git_dir))
  restore_status_cursor()
end

local function git_in(dir, arg)
  local git_dir = vim.fn.FugitiveExtractGitDir(dir)
  if git_dir == '' then
    vim.notify('No git repository in ' .. dir, vim.log.levels.WARN)
    return
  end
  vim.cmd(vim.fn['fugitive#Command'](0, 0, 0, 0, '', arg, git_dir))
end

local function git_status(dir)
  local git_dir = vim.fn.FugitiveExtractGitDir(dir)
  if git_dir == '' then
    vim.notify('No git repository in ' .. dir, vim.log.levels.WARN)
    return
  end
  git_status_open(git_dir)
end

local function git_log_oneline(dir)
  git_in(dir, '++curwin log --oneline')
end

return {
  {
    'tpope/vim-fugitive',
    lazy = false,
    keys = {
      {
        '<leader>gs',
        function()
          git_status(launch_cwd)
        end,
        desc = '[G]it [s]tatus',
      },
      {
        '<leader>gS',
        function()
          -- :0Git semantics: the repo of the current buffer's file.
          local git_dir = vim.fn.exists '*FugitiveGitDir' == 1 and vim.fn.FugitiveGitDir() or ''
          if git_dir == '' then
            git_dir = vim.fn.FugitiveExtractGitDir(vim.api.nvim_buf_get_name(0))
          end
          if git_dir == '' then
            vim.notify('No git repository for the current buffer', vim.log.levels.WARN)
            return
          end
          git_status_open(git_dir)
        end,
        desc = '[G]it [S]tatus (file repo)',
      },
      {
        '<leader>gl',
        function()
          git_log_oneline(launch_cwd)
        end,
        desc = '[G]it [l]og --oneline',
      },
      { '<leader>gb', ':Git blame --date=short --abbrev=6<CR>', desc = '[G]it [b]lame' },
      {
        '<leader>gC',
        function()
          -- Same detection as <leader>sc; shows the whole branch diff.
          local base = require('custom.git-base').detect()
          if not base then
            vim.notify('Could not detect a base branch for current HEAD', vim.log.levels.WARN)
            return
          end
          git_in(launch_cwd, ('++curwin diff %s...HEAD'):format(base))
        end,
        desc = '[G]it [C]hanges of branch vs base',
      },
      {
        '<leader>sv',
        function()
          -- Open the current buffer's file at a version picked from the
          -- commits that touched it (telescope git_bcommits; <CR> -> :Gedit).
          if vim.bo[0].buftype ~= '' then
            vim.notify('Current buffer is not a real file', vim.log.levels.WARN)
            return
          end
          local path = vim.fn.fnamemodify(vim.api.nvim_buf_get_name(0), ':p')
          if path == '' then
            vim.notify('Current buffer has no file name', vim.log.levels.WARN)
            return
          end
          local top = vim
            .trim(vim.system({ 'git', '-C', vim.fs.dirname(path), 'rev-parse', '--show-toplevel' }, { text = true }):wait().stdout or '')
          if top == '' then
            vim.notify('Current file is not in a git repository', vim.log.levels.WARN)
            return
          end
          local rel = path:gsub('^' .. vim.pesc(top .. '/'), '')
          if vim.system({ 'git', '-C', top, 'ls-files', '--error-unmatch', rel }, { text = true }):wait().code ~= 0 then
            vim.notify('File is not tracked by git', vim.log.levels.WARN)
            return
          end
          local actions_state = require 'telescope.actions.state'
          local actions = require 'telescope.actions'
          require('telescope.builtin').git_bcommits {
            cwd = top,
            current_file = path,
            attach_mappings = function(prompt_bufnr)
              local function open_at_version()
                local selection = actions_state.get_selected_entry()
                actions.close(prompt_bufnr)
                if selection and selection.value then
                  vim.cmd(('Gedit %s:%s'):format(selection.value, rel))
                end
              end
              actions.select_default:replace(open_at_version)
              return true
            end,
          }
        end,
        desc = '[s]how file at git [v]ersion',
      },
      {
        '<leader>g ',
        function()
          -- Stacked branches: pick the frame this branch should be compared
          -- against. Same key gh CLI reads (branch.<name>.gh-merge-base);
          -- <leader>sc/gc/gC/sp follow it through custom.git-base.
          local res = vim.system({ 'git', 'branch', '--show-current' }, { text = true }):wait()
          local current = vim.trim(res.stdout or '')
          if current == '' then
            vim.notify('Not on a git branch (detached HEAD?)', vim.log.levels.WARN)
            return
          end
          local key = ('branch.%s.gh-merge-base'):format(current)
          local cur = vim.trim(vim.system({ 'git', 'config', '--get', key }, { text = true }):wait().stdout or '')

          local function set_base(ref)
            local chk = vim.system({ 'git', 'rev-parse', '--verify', '--quiet', ref }, { text = true }):wait()
            if chk.code ~= 0 then
              vim.notify(('Not a valid ref: %s'):format(ref), vim.log.levels.ERROR)
              return
            end
            vim.system({ 'git', 'config', key, ref }):wait()
            require('custom.git-base').clear_cache()
            vim.notify(('gh-merge-base for %s set to %s'):format(current, ref), vim.log.levels.INFO)
          end

          local function clear_base()
            vim.system({ 'git', 'config', '--unset', key }):wait()
            require('custom.git-base').clear_cache()
            vim.notify(('gh-merge-base cleared for %s'):format(current), vim.log.levels.INFO)
          end

          local refs = vim.system({ 'git', 'for-each-ref', '--format=%(refname)', 'refs/heads', 'refs/remotes' }, { text = true }):wait()
          local entries = {}
          if cur ~= '' then
            entries[#entries + 1] = { display = ('(clear current gh-merge-base: %s)'):format(cur), clear = true }
          end
          entries[#entries + 1] = { display = '(enter a ref manually)', manual = true }
          for ref in (refs.stdout or ''):gmatch '[^\n]+' do
            local short = ref:match '^refs/heads/(.+)$' or ref:match '^refs/remotes/(.+)$'
            -- Remote HEAD symrefs (refs/remotes/origin/HEAD) are not branches.
            if short and short:sub(-4) ~= 'HEAD' and short ~= current and short ~= ('origin/' .. current) then
              entries[#entries + 1] = { display = short, value = short }
            end
          end

          local pickers = require 'telescope.pickers'
          local finders = require 'telescope.finders'
          local conf = require('telescope.config').values
          local actions_state = require 'telescope.actions.state'
          local actions = require 'telescope.actions'

          pickers
            .new({}, {
              prompt_title = ('gh-merge-base for %s%s'):format(current, cur ~= '' and (' (now: %s)'):format(cur) or ''),
              finder = finders.new_table {
                results = entries,
                entry_maker = function(e)
                  return { value = e.value or e.display, ordinal = e.display, display = e.display, clear = e.clear, manual = e.manual }
                end,
              },
              sorter = conf.generic_sorter {},
              attach_mappings = function(prompt_bufnr, map)
                local function choose()
                  local selection = actions_state.get_selected_entry()
                  actions.close(prompt_bufnr)
                  if not selection then
                    return
                  end
                  if selection.clear then
                    clear_base()
                  elseif selection.manual then
                    vim.ui.input({ prompt = ('gh-merge-base ref for %s (empty input aborts)'):format(current), default = cur }, function(input)
                      input = vim.trim(input or '')
                      if input ~= '' then
                        set_base(input)
                      end
                    end)
                  else
                    set_base(selection.value)
                  end
                end
                map('i', '<CR>', choose)
                map('n', '<CR>', choose)
                return true
              end,
            })
            :find()
        end,
        desc = '[G]it set merge base (stacked)',
      },
    },
    silent = true,
    config = function()
      -- Fixed-width author so :Gclog subjects stay aligned.
      vim.g.fugitive_summary_format = '%<(20,trunc)%an %s'

      local group = vim.api.nvim_create_augroup('fugitive_cursor_restore', { clear = true })

      -- Fugitive's <CR> is Gedit, which calls BlurStatus: leave the status
      -- window, or :new a split if there is no other usable window. The
      -- ++curwin status already occupies the current window; open the file
      -- there instead.
      vim.api.nvim_create_autocmd('FileType', {
        group = group,
        pattern = 'fugitive',
        callback = function()
          vim.keymap.set('n', '<CR>', function()
            pcall(vim.api.nvim_win_del_var, 0, 'fugitive_status')
            vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes('<Plug>fugitive:<CR>', true, false, true), 'm', false)
          end, { buffer = true, silent = true, desc = 'Open file in current window' })
        end,
      })

      -- `fugitive://*//` is fugitive's own status-buffer pattern: a bufname
      -- ending in `//` is a status buffer (blobs/stages carry more after
      -- the `//`), and it also matches worktrees whose git dir ends in
      -- .git/worktrees/<name> instead of .git.
      vim.api.nvim_create_autocmd('BufLeave', {
        group = group,
        pattern = 'fugitive://*//',
        callback = function()
          local bufname = vim.fn.bufname()
          git_status_cursors[bufname] = vim.fn.line '.'
        end,
      })

      vim.api.nvim_create_autocmd('BufEnter', {
        group = group,
        pattern = 'fugitive://*//',
        callback = function()
          local bufname = vim.fn.bufname()
          if git_status_cursors[bufname] then
            vim.cmd('normal! ' .. git_status_cursors[bufname] .. 'G')
          end
        end,
      })

      -- :Git blame scrollbinds to one origin window, but never refreshes
      -- when that window opens a different buffer. Re-blame the new buffer;
      -- if it cannot be blamed (help, status, non-git, ...), close the
      -- blame window instead of leaving stale output behind. The re-blame
      -- runs on the next loop tick: from inside BufEnter, fugitive's
      -- filetype detection is suppressed by autocmd nesting rules and the
      -- new blame buffer would be left unhighlighted.
      --
      -- The state is swept per loop tick instead of tracked per window:
      -- each :Git blame creates a fresh temp buffer whose origin_winid
      -- points at the same origin window, so stale splits would
      -- accumulate if they were not collected together.
      local blame_busy = false

      vim.api.nvim_create_autocmd('BufEnter', {
        group = vim.api.nvim_create_augroup('fugitive_blame_follow', { clear = true }),
        callback = function()
          if blame_busy then
            return
          end
          -- Collect stale blame windows first so all of them get cleaned
          -- up in one pass, whatever their individual origins.
          local stale = {}
          for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
            local buf = vim.api.nvim_win_get_buf(win)
            if vim.bo[buf].filetype == 'fugitiveblame' then
              local ok, state = pcall(vim.fn['fugitive#Result'], buf)
              if
                ok
                and state.filetype == 'fugitiveblame'
                and state.origin_winid
                and state.origin_bufnr
                and state.origin_bufnr > 0
                and vim.api.nvim_win_is_valid(state.origin_winid)
                and vim.api.nvim_win_get_buf(state.origin_winid) ~= state.origin_bufnr
              then
                stale[#stale + 1] = { win = win, state = state }
              end
            end
          end
          if #stale == 0 then
            return
          end

          blame_busy = true
          vim.schedule(function()
            for _, item in ipairs(stale) do
              local state = item.state
              if not vim.api.nvim_win_is_valid(state.origin_winid) or vim.api.nvim_win_get_buf(state.origin_winid) == state.origin_bufnr then
                goto continue
              end
              local origin_buf = vim.api.nvim_win_get_buf(state.origin_winid)
              local blamable = vim.bo[origin_buf].buftype == ''
                and vim.bo[origin_buf].buflisted
                and vim.fn.FugitiveExtractGitDir(vim.api.nvim_buf_get_name(origin_buf)) ~= ''
              if blamable then
                -- Unbind the origin window first: fugitive's own
                -- re-blame sweep only deletes the scrollbound blame
                -- matching the new origin, leaving older blame
                -- windows to pile up. Without scrollbind it deletes
                -- every blame window before splitting a fresh one.
                pcall(vim.api.nvim_win_set_option, state.origin_winid, 'scrollbind', false)
                local updated = pcall(vim.api.nvim_win_call, state.origin_winid, function()
                  vim.cmd 'Git blame --date=short --abbrev=6'
                end)
                if not updated then
                  pcall(vim.api.nvim_win_close, item.win, false)
                end
              else
                pcall(vim.api.nvim_win_close, item.win, false)
              end
              ::continue::
            end
            blame_busy = false
          end)
        end,
      })
    end,
  },
}
