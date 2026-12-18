-- basic
vim.keymap.set('n', '<Esc>', '<cmd>nohlsearch<CR>')
vim.keymap.set('n', '<leader>q', vim.diagnostic.setloclist, { desc = 'Open diagnostic [Q]uickfix list' })

-- buffer delete (keep window)
vim.keymap.set('n', '<leader>bd', function()
  Snacks.bufdelete()
end, { desc = 'Delete [b]uffer, keep window' })
vim.keymap.set('n', '<leader>bD', function()
  Snacks.bufdelete { force = true }
end, { desc = 'Force delete [b]uffer' })
vim.keymap.set('n', '<leader>bo', function()
  Snacks.bufdelete.other()
end, { desc = 'Delete [o]ther buffers' })
vim.keymap.set('t', '<Esc>', '<C-\\><C-n>', { desc = 'Exit terminal mode' })
vim.keymap.set('n', '<leader>C', '"_c$', { noremap = true, silent = true })
vim.keymap.set('n', '<leader>c', '"_c', { noremap = true, silent = true })
vim.keymap.set('n', '<M-.>', '@@', { noremap = true, silent = true })

-- windows
-- vim.keymap.set('n', '<A-h>', '<C-w><C-h>', { desc = 'Move focus to the left window' })
-- vim.keymap.set('n', '<A-l>', '<C-w><C-l>', { desc = 'Move focus to the right window' })
-- vim.keymap.set('n', '<A-j>', '<C-w><C-j>', { desc = 'Move focus to the lower window' })
-- vim.keymap.set('n', '<A-k>', '<C-w><C-k>', { desc = 'Move focus to the upper window' })
vim.keymap.set('n', '<leader>wk', 'gt', { desc = 'Move focus to the next tab' })
vim.keymap.set('n', '<leader>wl', 'gT', { desc = 'Move focus to the previous tab' })
vim.keymap.set('n', '<leader>wo', '<C-w>o', { desc = 'Maximize current window' })
vim.keymap.set('n', '<leader>wt', '<cmd>tab split<CR>', { desc = 'Create new [T]ab' })

-- others
vim.keymap.set('n', '<leader>;', ':', { desc = 'enter command mode' })
vim.keymap.set('n', '<leader>J', function()
  require('custom.findref').open_file_line()
end, { desc = '[J]ump to file:line under cursor' })
vim.keymap.set('n', '<C-q>', '<cmd>q<CR>', { desc = 'Close window' })
vim.keymap.set('i', '<C-q>', '<Esc><cmd>q<CR>', { desc = 'Close window' })
-- Step through the branch-diff file list (same list as <leader>sc).
vim.keymap.set('n', '<leader>gj', function()
  require('custom.changed-files').step(1)
end, { desc = '[G]it [j]ump to next changed file vs base' })
vim.keymap.set('n', '<leader>gk', function()
  require('custom.changed-files').step(-1)
end, { desc = '[G]it [k] previous changed file vs base' })
vim.keymap.set('n', '<leader>h', '<cmd>LspClangdSwitchSourceHeader<CR>', { noremap = true, silent = true })
vim.keymap.set('n', '<leader>mp', function()
  require('custom.md-preview').preview()
end, { desc = 'Mermaid [p]review current file in browser' })
vim.keymap.set('n', '<leader>mS', function()
  require('custom.md-preview').start()
end, { desc = 'Mermaid [s]tart preview server (toggleterm)' })
vim.keymap.set('n', '<leader>x', '<cmd>.lua<CR>', { noremap = true, silent = true })
vim.keymap.set('v', '<leader>x', "<cmd>'<,'>lua<CR>", { noremap = true, silent = true })
vim.keymap.set('n', '<leader>X', ':%lua<CR>', { noremap = true, silent = true })
vim.keymap.set('i', '<C-g>', '<C-k>', { desc = 'Insert digraph' })

-- clipboard
local function git_relpath()
  local abs = vim.fn.expand '%:p'
  if abs == '' then
    local name = vim.fn.expand '%'
    return name ~= '' and name or '[No Name]'
  end
  local dir = vim.fn.expand '%:p:h'
  local root = vim.fn.systemlist({ 'git', '-C', dir, 'rev-parse', '--show-toplevel' })[1]
  if vim.v.shell_error == 0 and root and abs:sub(1, #root) == root then
    return abs:sub(#root + 2)
  end
  return vim.fn.expand '%'
end

local function visual_line_range()
  local start_line, end_line = vim.fn.line 'v', vim.fn.line '.'
  if start_line > end_line then
    start_line, end_line = end_line, start_line
  end
  return start_line, end_line
end

local function cite(path, start_line, end_line)
  if start_line == end_line then
    return string.format('%s:%d', path, start_line)
  end
  return string.format('%s:%d-%d', path, start_line, end_line)
end

local function copy_plus(text, message)
  vim.fn.setreg('+', text)
  vim.fn.setreg('"', text)
  vim.notify(message, vim.log.levels.INFO)
end

local function yank_cite(start_line, end_line)
  local text = cite(git_relpath(), start_line, end_line)
  copy_plus(text, 'Copied ' .. text)
end

local function yank_cite_absolute(start_line, end_line)
  local abs = vim.fn.expand '%:p'
  if abs == '' then
    abs = git_relpath()
  end
  local text = cite(abs, start_line, end_line)
  copy_plus(text, 'Copied ' .. text)
end

local function yank_snippet(start_line, end_line, lines)
  local header = cite(git_relpath(), start_line, end_line)
  local ft = vim.bo.filetype
  local fence = ft ~= '' and ('```' .. ft) or '```'
  local text = table.concat({
    header,
    fence,
    table.concat(lines, '\n'),
    '```',
  }, '\n')
  copy_plus(text, 'Copied ' .. header)
end

local function github_repo_slug(remote)
  remote = remote:gsub('%s+$', ''):gsub('%.git$', ''):gsub('/+$', '')
  return remote:match 'github%.com[:/]([^/]+/[^/]+)$'
end

local function yank_github_file_url()
  local abs = vim.fn.expand '%:p'
  if abs == '' then
    vim.notify('No file to link', vim.log.levels.WARN)
    return
  end

  local dir = vim.fn.expand '%:p:h'
  local root = vim.fn.systemlist({ 'git', '-C', dir, 'rev-parse', '--show-toplevel' })[1]
  if vim.v.shell_error ~= 0 or not root then
    vim.notify('Not in a git repository', vim.log.levels.WARN)
    return
  end
  if abs:sub(1, #root) ~= root then
    vim.notify('File is not inside the git repository', vim.log.levels.WARN)
    return
  end

  local relpath = abs:sub(#root + 2)
  vim.fn.system { 'git', '-C', root, 'ls-files', '--error-unmatch', '--', relpath }
  if vim.v.shell_error ~= 0 then
    vim.notify('File is not tracked by git', vim.log.levels.WARN)
    return
  end

  local remote = vim.fn.systemlist({ 'git', '-C', root, 'remote', 'get-url', 'origin' })[1]
  if vim.v.shell_error ~= 0 or not remote then
    vim.notify('No git remote named origin', vim.log.levels.WARN)
    return
  end

  local slug = github_repo_slug(remote)
  if not slug then
    vim.notify('origin is not a GitHub remote', vim.log.levels.WARN)
    return
  end

  local branch = vim.fn.systemlist({ 'git', '-C', root, 'rev-parse', '--abbrev-ref', 'HEAD' })[1]
  if vim.v.shell_error ~= 0 or not branch or branch == '' then
    vim.notify('Could not determine current branch', vim.log.levels.WARN)
    return
  end

  local url = string.format('https://github.com/%s/blob/%s/%s', slug, branch, relpath)
  copy_plus(url, 'GitHub link copied: ' .. url)
end

local function git_rev_parse(rev)
  local cmd = { 'git' }
  if vim.fn.exists '*FugitiveGitDir' == 1 then
    local git_dir = vim.fn.FugitiveGitDir()
    if type(git_dir) == 'string' and git_dir ~= '' then
      table.insert(cmd, '--git-dir=' .. git_dir)
    end
  end
  vim.list_extend(cmd, { 'rev-parse', '--verify', '--end-of-options', rev .. '^{commit}' })
  local sha = vim.fn.systemlist(cmd)[1]
  if vim.v.shell_error ~= 0 or not sha or sha == '' then
    return nil
  end
  return sha
end

local function yank_commit_id()
  local line = vim.fn.getline '.'
  local line_sha = line:match '^commit%s+(%x+)' or line:match '^tag%s+(%x+)' or line:match '^(%x+)'
  local buf_sha = vim.fn.expand '%:t'
  local cword = vim.fn.expand '<cword>'
  local rev
  if line_sha and #line_sha >= 7 then
    rev = line_sha
  elseif buf_sha:match '^%x+$' and #buf_sha >= 7 then
    rev = buf_sha
  elseif cword:match '^%x+$' and #cword >= 7 then
    rev = cword
  else
    vim.notify('No commit id on this line', vim.log.levels.WARN)
    return
  end

  local sha = git_rev_parse(rev)
  if not sha then
    vim.notify('Not a commit: ' .. rev, vim.log.levels.WARN)
    return
  end
  copy_plus(sha, 'Commit id copied: ' .. sha)
end

local function yank_diagnostics(start_line, end_line)
  local diagnostics = vim.diagnostic.get(0)
  local severity_names = { 'ERROR', 'WARN', 'INFO', 'HINT' }
  local lines = { 'Diagnostics: ' .. git_relpath(), '' }

  for _, diagnostic in ipairs(diagnostics) do
    local diagnostic_start = diagnostic.lnum + 1
    local diagnostic_end = (diagnostic.end_lnum or diagnostic.lnum) + 1
    if diagnostic_start <= end_line and diagnostic_end >= start_line then
      local location = string.format('%d:%d', diagnostic.lnum + 1, diagnostic.col + 1)
      local source = diagnostic.source or 'LSP'
      local code = diagnostic.code and (' [' .. diagnostic.code .. ']') or ''
      table.insert(lines, string.format('- %s [%s] %s%s: %s', location, severity_names[diagnostic.severity] or 'UNKNOWN', source, code, diagnostic.message))
    end
  end

  if #lines == 2 then
    vim.notify('No diagnostics in current buffer range', vim.log.levels.INFO)
    return
  end

  copy_plus(table.concat(lines, '\n'), 'Copied diagnostics')
end

vim.keymap.set('n', 'yc', '0y$', { desc = 'Yank line without newline' })

vim.keymap.set('n', '<leader>yf', function()
  local relative = git_relpath()
  copy_plus(relative, 'Relative path copied: ' .. relative)
end, { noremap = true, silent = true, desc = '[y]ank [f]ile path (git-relative)' })

vim.keymap.set('n', '<leader>yn', function()
  local filename = vim.fn.expand '%:t'
  copy_plus(filename, 'File name copied: ' .. filename)
end, { noremap = true, silent = true, desc = '[y]ank file [n]ame' })

vim.keymap.set('n', '<leader>ys', function()
  local filestem = vim.fn.expand '%:t:r'
  copy_plus(filestem, 'File stem copied: ' .. filestem)
end, { noremap = true, silent = true, desc = '[y]ank file [s]tem' })

vim.keymap.set('n', '<leader>yd', function()
  local filedir = vim.fn.expand '%:p:h'
  copy_plus(filedir, 'Directory path copied: ' .. filedir)
end, { noremap = true, silent = true, desc = '[y]ank [d]irectory' })

vim.keymap.set('n', '<leader>yF', function()
  local filepath = vim.fn.expand '%:p'
  copy_plus(filepath, 'File path copied: ' .. filepath)
end, { noremap = true, silent = true, desc = '[y]ank absolute [F]ile path' })

vim.keymap.set('n', '<leader>yh', yank_github_file_url, { noremap = true, silent = true, desc = '[y]ank Git[h]ub file link' })

vim.keymap.set('n', '<leader>ya', function()
  local line = vim.fn.line '.'
  yank_cite(line, line)
end, { noremap = true, silent = true, desc = '[y]ank [a]rea (path:line)' })

vim.keymap.set('v', '<leader>ya', function()
  yank_cite(visual_line_range())
end, { noremap = true, silent = true, desc = '[y]ank [a]rea (path:line)' })

vim.keymap.set('n', '<leader>yA', function()
  local line = vim.fn.line '.'
  yank_cite_absolute(line, line)
end, { noremap = true, silent = true, desc = '[y]ank [A]bsolute area (abs path:line)' })

vim.keymap.set('v', '<leader>yA', function()
  yank_cite_absolute(visual_line_range())
end, { noremap = true, silent = true, desc = '[y]ank [A]bsolute area (abs path:line)' })

vim.keymap.set('n', '<leader>yc', function()
  local line = vim.fn.line '.'
  yank_snippet(line, line, vim.api.nvim_buf_get_lines(0, line - 1, line, false))
end, { noremap = true, silent = true, desc = '[y]ank [c]opy (snippet)' })

vim.keymap.set('v', '<leader>yc', function()
  local start_line, end_line = visual_line_range()
  local lines = vim.fn.getregion(vim.fn.getpos 'v', vim.fn.getpos '.', { type = vim.fn.mode() })
  yank_snippet(start_line, end_line, lines)
end, { noremap = true, silent = true, desc = '[y]ank [c]opy (snippet of selection)' })

vim.api.nvim_create_autocmd('FileType', {
  group = vim.api.nvim_create_augroup('yank-commit-id', { clear = true }),
  pattern = 'git',
  callback = function(ev)
    vim.keymap.set('n', '<leader>yi', yank_commit_id, {
      buffer = ev.buf,
      noremap = true,
      silent = true,
      desc = '[y]ank commit [i]d',
    })
  end,
})

vim.keymap.set('n', '<leader>ye', function()
  local line = vim.fn.line '.'
  yank_diagnostics(line, line)
end, { noremap = true, silent = true, desc = '[y]ank current-line [e]rrors' })

vim.keymap.set('v', '<leader>ye', function()
  yank_diagnostics(visual_line_range())
end, { noremap = true, silent = true, desc = '[y]ank selected [e]rrors' })

vim.keymap.set('n', '<leader>yE', function()
  yank_diagnostics(1, vim.fn.line '$')
end, { noremap = true, silent = true, desc = '[y]ank all [E]rrors' })

local function is_fence_line(line)
  return line:match '^%s*```%s*$' ~= nil
end

local function toggle_code_fence()
  local first, last = visual_line_range()
  local last_buffer_line = vim.fn.line '$'

  local above = first > 1 and vim.fn.getline(first - 1) or ''
  local below = last < last_buffer_line and vim.fn.getline(last + 1) or ''

  if is_fence_line(above) and is_fence_line(below) then
    vim.api.nvim_buf_set_lines(0, last, last + 1, false, {})
    vim.api.nvim_buf_set_lines(0, first - 2, first - 1, false, {})
    return
  end

  local indent = vim.fn.getline(first):match '^(%s*)' or ''
  vim.api.nvim_buf_set_lines(0, last, last, false, { indent .. '```' })
  vim.api.nvim_buf_set_lines(0, first - 1, first - 1, false, { indent .. '```' })
end

vim.keymap.set('x', 'sac', toggle_code_fence, { desc = 'Toggle code fence' })
