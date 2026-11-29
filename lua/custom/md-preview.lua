-- Live mermaid preview: opens the current file's diagram in a browser that
-- polls for changes (server: ~/.local/share/mermaid-preview/serve.py, port 9766).
local M = {}

local SERVER = 'http://127.0.0.1:9766/'

-- in-flight server start; lets concurrent :MermaidPreview calls share one spawn
local starting = false

local function open(url)
  vim.ui.open(url, function(ok)
    if not ok then
      vim.notify('mermaid-preview: failed to open ' .. url, vim.log.levels.WARN)
    end
  end)
end

-- Resolve to true once the server answers HTTP 200, false after `tries` polls.
local function wait_ready(cb, tries)
  vim.system({ 'curl', '-s', '-o', '/dev/null', '-w', '%{http_code}', '--max-time', '1', SERVER }, {}, function(r)
    if r.code == 0 and r.stdout == '200' then
      vim.schedule(function()
        cb(true)
      end)
    elseif tries > 1 then
      vim.defer_fn(function()
        wait_ready(cb, tries - 1)
      end, 250)
    else
      vim.schedule(function()
        cb(false)
      end)
    end
  end)
end

-- Spawn the server in a hidden toggleterm tab so it stays manageable (TermSelect)
-- and survives :wq of the file being previewed; the tab holds the process.
local function spawn_server()
  local ok, terminal = pcall(require, 'toggleterm.terminal')
  if not ok then
    vim.notify('mermaid-preview: toggleterm.nvim not available; start serve.py manually', vim.log.levels.ERROR)
    return
  end
  terminal.Terminal
    :new({
      cmd = 'python3 ~/.local/share/mermaid-preview/serve.py',
      hidden = true,
      direction = 'tab',
      display_name = "mermaid-preview",
    })
    :spawn()
end

--- Preview the current buffer's file in the mermaid live preview.
--- Starts the server automatically when it is not running.
function M.preview()
  local path = vim.api.nvim_buf_get_name(0)
  if path == '' or not vim.uv.fs_stat(path) then
    vim.notify('mermaid-preview: buffer has no file', vim.log.levels.WARN)
    return
  end
  path = vim.fs.normalize(path)
  local url = SERVER .. '?file=' .. vim.uri_encode(path)

  vim.system({ 'curl', '-s', '-o', '/dev/null', '--max-time', '1', SERVER }, {}, function(r)
    vim.schedule(function()
      if r.code == 0 then
        open(url)
      elseif starting then
        wait_ready(function(ok)
          if ok then
            open(url)
          else
            vim.notify('mermaid-preview: server failed to start', vim.log.levels.ERROR)
          end
        end, 20)
      else
        starting = true
        spawn_server()
        wait_ready(function(ok)
          starting = false
          if ok then
            open(url)
          else
            vim.notify('mermaid-preview: server failed to start', vim.log.levels.ERROR)
          end
        end, 20)
      end
    end)
  end)
end

--- Start the preview server in a visible toggleterm tab (keeps stdout in view).
function M.start()
  local ok, terminal = pcall(require, 'toggleterm.terminal')
  if not ok then
    vim.notify('mermaid-preview: toggleterm.nvim not available', vim.log.levels.ERROR)
    return
  end
  terminal.Terminal
    :new({
      cmd = 'python3 ~/.local/share/mermaid-preview/serve.py',
      hidden = false,
      direction = 'tab',
      display_name = "mermaid-preview",
    })
    :toggle()
end

return M
