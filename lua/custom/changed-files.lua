-- Step through the files changed vs the branch base (same `base...HEAD`
-- list as <leader>sc). <leader>gj opens the next file in the current
-- window, <leader>gk the previous one. Each jump reports the position in
-- the list; stepping past either end reports the review as complete, which
-- replaces the "close all review tabs" signal.

local M = {}

local function notify(msg, level)
  vim.notify(msg, level or vim.log.levels.INFO)
end

-- Changed files vs base, relative to the repo root. Same command and
-- base detection as <leader>sc so both lists always agree.
function M.list()
  local root = vim.fs.root(vim.fn.getcwd(), '.git')
  if not root then
    return nil, nil
  end
  local base = require('custom.git-base').detect(root)
  if not base then
    return nil, nil
  end
  local res = vim.system({
    'git',
    '-C',
    root,
    'diff',
    '--name-only',
    '--diff-filter=ACMRTUXB',
    base .. '...HEAD',
  }, { text = true, cwd = root }):wait()
  if res.code ~= 0 then
    return nil, base
  end
  return vim.split(vim.trim(res.stdout or ''), '\n', { trimempty = true }), base, root
end

-- direction: 1 = next changed file, -1 = previous one. Outside the list
-- (or from a non-list buffer) starts at the list end matching direction.
function M.step(direction)
  local files, base, root = M.list()
  if not base then
    notify('Could not detect a base branch for current HEAD', vim.log.levels.WARN)
    return
  end
  if not files or #files == 0 then
    notify(('No changed files vs %s'):format(base))
    return
  end

  local idx = nil
  local cur = vim.api.nvim_buf_get_name(0)
  if cur ~= '' and root and cur:sub(1, #root) == root then
    local rel = cur:sub(#root + 2)
    for i, f in ipairs(files) do
      if f == rel then
        idx = i
        break
      end
    end
  end

  local next_idx = idx and (idx + direction) or (direction > 0 and 1 or #files)
  if next_idx < 1 or next_idx > #files then
    notify(('Review done: all %d changed files vs %s'):format(#files, base))
    return
  end

  vim.cmd.edit(root .. '/' .. files[next_idx])
  notify(('[%d/%d] %s (vs %s)'):format(next_idx, #files, files[next_idx], base))
end

return M
