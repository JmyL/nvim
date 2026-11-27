-- Live mermaid preview: opens the current file's diagram in a browser that
-- polls for changes (see ~/.local/share/mermaid-preview/serve.py).
local M = {}

local function open(url)
  vim.ui.open(url, function(ok)
    if not ok then
      vim.notify('mermaid-preview: failed to open ' .. url, vim.log.levels.WARN)
    end
  end)
end

--- Preview the current buffer's file in the mermaid live preview.
--- Server must be running (serve.py, port 8766); if not, ask to start it.
function M.preview()
  local path = vim.api.nvim_buf_get_name(0)
  if path == '' or not vim.uv.fs_stat(path) then
    vim.notify('mermaid-preview: buffer has no file', vim.log.levels.WARN)
    return
  end
  path = vim.fs.normalize(path)
  local url = 'http://127.0.0.1:8766/?file=' .. vim.uri_encode(path)
  if vim.fn.executable 'curl' == 1 then
    vim.system({ 'curl', '-s', '-o', '/dev/null', '--max-time', '1', url }, {}, function(r)
      if r.code ~= 0 then
        vim.schedule(function()
          vim.notify(
            'mermaid-preview: server not running on 8766\n:start mermaid-preview to start it',
            vim.log.levels.ERROR
          )
        end)
      end
    end)
  end
  open(url)
end

--- Start the preview server in a toggleterm tab (visible, keeps stdout).
function M.start()
  vim.cmd [[ToggleTermToggleAll]]
  vim.cmd [[ToggleTerm SendTextToTerminal=0 1 python3 ~/.local/share/mermaid-preview/serve.py]]
end

return M
