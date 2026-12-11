-- Filetypes the config adds (config/filetypes.lua): Helm charts, and the
-- helm syntax and editing settings; SPC t d hides and shows diagnostics.

local function write(path, text)
  vim.fn.mkdir(vim.fn.fnamemodify(path, ":h"), "p")
  local f = assert(io.open(path, "w"))
  f:write(text)
  f:close()
end

-- A chart (with a subchart) and a templates/ folder that is not in one.
local function charts()
  local root = vim.fn.resolve(vim.fn.tempname())
  write(root .. "/demo/Chart.yaml", "apiVersion: v2\nname: demo\nversion: 0.1.0\n")
  write(root .. "/demo/values.yaml", "replicas: 2\n")
  write(root .. "/demo/values-prod.yaml", "replicas: 3\n")
  write(root .. "/demo/ci/values.yaml", "replicas: 1\n")
  write(root .. "/demo/templates/deployment.yaml",
    "metadata:\n  name: {{ .Release.Name }}\n{{- if .Values.extra }}\n  # extra\n{{- end }}\n{{/* a note */}}\n")
  write(root .. "/demo/templates/_helpers.tpl", '{{- define "demo.name" -}}demo{{- end }}\n')
  write(root .. "/demo/templates/NOTES.txt", "Installed {{ .Release.Name }}\n")
  write(root .. "/demo/charts/sub/Chart.yaml", "apiVersion: v2\nname: sub\nversion: 0.1.0\n")
  write(root .. "/demo/charts/sub/templates/svc.yml", "kind: Service\n")
  write(root .. "/plain/templates/x.yaml", "a: 1\n")
  write(root .. "/plain/values.yaml", "a: 1\n")
  return root
end

local function ft(path) return (vim.filetype.match({ filename = path })) end

local function syn(buf, row, col)
  return vim.api.nvim_buf_call(buf, function()
    return vim.fn.synIDattr(vim.fn.synID(row, col, 1), "name")
  end)
end

-- Tree-sitter captures at row (1-based) / col (0-based), as "capture.lang".
local function caps(buf, row, col)
  local pos = vim.inspect_pos(buf, row - 1, col, { treesitter = true, syntax = false, extmarks = false, semantic_tokens = false })
  return table.concat(vim.tbl_map(function(c) return c.capture .. "." .. c.lang end, pos.treesitter), " ")
end

-- Opens path and returns its filetype (detection that reads the content
-- needs the buffer, not only the name).
local function opened(path)
  vim.cmd("edit " .. vim.fn.fnameescape(path))
  local ft = vim.bo.filetype
  vim.cmd("bwipeout!")
  return ft
end

return {
  helm_templates_and_values = function()
    local r = charts()
    T.eq(ft(r .. "/demo/templates/deployment.yaml"), "helm")
    T.eq(ft(r .. "/demo/templates/_helpers.tpl"), "helm")
    T.eq(ft(r .. "/demo/templates/NOTES.txt"), "helm")
    T.eq(ft(r .. "/demo/charts/sub/templates/svc.yml"), "helm", "a subchart's templates")
    T.eq(ft(r .. "/demo/values.yaml"), "yaml.helm-values")
    T.eq(ft(r .. "/demo/values-prod.yaml"), "yaml.helm-values")
    T.eq(ft(r .. "/demo/Chart.yaml"), "yaml")
    T.eq(ft(r .. "/demo/ci/values.yaml"), "yaml", "only values next to Chart.yaml")
    T.eq(ft(r .. "/plain/templates/x.yaml"), "yaml", "templates/ outside a chart stays YAML")
    T.eq(ft(r .. "/plain/values.yaml"), "yaml")
  end,

  -- YAML with template actions where YAML can't have them is a template,
  -- chart or not; quoted actions and GitHub's ${{ }} are plain YAML.
  templated_yaml_outside_a_chart_is_helm = function()
    local root = vim.fn.resolve(vim.fn.tempname())
    write(root .. "/loose/cond.yaml", "{{- if .Values.on }}\nkind: ConfigMap\n{{- end }}\n")
    write(root .. "/loose/value.yaml", "kind: ConfigMap\nmetadata:\n  name: {{ .Values.name }}\n")
    write(root .. "/loose/item.yml", "args:\n  - {{ .Values.arg }}\n")
    write(root .. "/argo/appset.yaml", 'spec:\n  template:\n    metadata:\n      name: "{{.path.basename}}"\n')
    write(root .. "/ci/.github/workflows/ci.yml",
      "on: push\njobs:\n  a:\n    if: ${{ github.event_name == 'push' }}\n    runs-on: x\n")
    T.eq(opened(root .. "/loose/cond.yaml"), "helm", "a line that starts with an action")
    T.eq(opened(root .. "/loose/value.yaml"), "helm", "an action as a bare value")
    T.eq(opened(root .. "/loose/item.yml"), "helm", "an action as a list item")
    T.eq(opened(root .. "/argo/appset.yaml"), "yaml", "quoted actions")
    T.ok(opened(root .. "/ci/.github/workflows/ci.yml") ~= "helm", "GitHub's ${{ }}")
  end,

  -- Tree-sitter's helm parser when the nixos flake's parsers are installed
  -- (YAML inside, the actions marked); syntax/helm.vim without them.
  helm_template_highlights_actions_in_yaml = function()
    local r = charts()
    vim.cmd("edit " .. vim.fn.fnameescape(r .. "/demo/templates/deployment.yaml"))
    local buf = vim.api.nvim_get_current_buf()
    T.eq(vim.bo[buf].filetype, "helm")
    if vim.treesitter.highlighter.active[buf] then
      T.ok(caps(buf, 2, 3):find("property.yaml"), "the YAML is still YAML: " .. caps(buf, 2, 3))
      T.ok(caps(buf, 2, 12):find("%.helm"), ".Release.Name: " .. caps(buf, 2, 12))
      T.ok(caps(buf, 3, 4):find("keyword"), "if: " .. caps(buf, 3, 4))
      T.ok(caps(buf, 6, 3):find("comment"), "{{/* */}}: " .. caps(buf, 6, 3))
      vim.treesitter.stop(buf) -- and the fallback still works
    end
    T.eq(vim.bo[buf].syntax, "helm")
    T.eq(syn(buf, 2, 3), "yamlBlockMappingKey", "the YAML is still YAML")
    T.eq(syn(buf, 2, 9), "helmDelimiter", "{{")
    T.eq(syn(buf, 2, 12), "helmField", ".Release.Name")
    T.eq(syn(buf, 3, 5), "helmKeyword", "if")
    T.eq(syn(buf, 6, 4), "helmComment", "{{/* */}}")
    -- edits like YAML: two spaces, # comments
    T.eq(vim.bo[buf].shiftwidth, 2)
    T.eq(vim.bo[buf].expandtab, true)
    T.eq(vim.bo[buf].commentstring, "# %s")
    vim.cmd("bwipeout!")
  end,

  space_t_d_hides_and_shows_diagnostics = function()
    T.notifications()
    local was = vim.diagnostic.is_enabled()
    vim.diagnostic.enable(true)
    local key = vim.fn.maparg("<leader>td", "n", false, true)
    T.ok(key.callback, "SPC t d is mapped")
    key.callback()
    T.eq(vim.diagnostic.is_enabled(), false)
    key.callback()
    T.eq(vim.diagnostic.is_enabled(), true)
    vim.diagnostic.enable(was)
  end,
}
