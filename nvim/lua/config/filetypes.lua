-- Filetypes Neovim doesn't detect by itself.
--
-- Helm charts: a template (templates/*.yaml, *.tpl, NOTES.txt under a
-- folder with Chart.yaml) is a Go template around YAML, not YAML. As `yaml`
-- the YAML server marks every {{ }} as an error and prettier rewrites them
-- on save ({{ .Release.Name }} becomes { { .Release.Name } }). As `helm` it
-- gets helm_ls (see plugins/lsp.lua), tree-sitter's helm parser (YAML inside, the actions marked; or
-- ../../syntax/helm.vim without it), YAML's editing settings
-- (../../ftplugin/helm.lua) and no formatter.
-- values*.yaml next to Chart.yaml stay YAML (yaml.helm-values: yamlls and
-- prettier as before, plus helm_ls).
-- Any other YAML file with template actions where YAML can't have them is a
-- template too (a chart without its Chart.yaml, Argo CD, helmfile): see
-- templated().

local function chart(path)
  path = vim.fs.normalize(vim.fn.fnamemodify(path, ":p"))
  return vim.fs.root(path, "Chart.yaml"), path
end

local function template(path)
  local root, full = chart(path)
  if root and vim.startswith(full, root .. "/templates/") then return "helm" end
end

-- A line that starts with an action ({{- if }}, {{ include }}, {{- end }}),
-- or an action as a bare value or list item (name: {{ .x }}, - {{ .x }}).
-- YAML reads those braces as a flow mapping, so the file can't be YAML. A
-- quoted action ("{{ .x }}") is a plain string, and GitHub's ${{ }} has the
-- $ in front: both stay YAML.
local function templated(bufnr)
  for _, line in ipairs(vim.api.nvim_buf_get_lines(bufnr, 0, 300, false)) do
    if line:match("^%s*{{") or line:match("^%s*%-%s+{{") or line:match(":%s+{{") then return true end
  end
  return false
end

local function yaml(path, bufnr)
  local root, full = chart(path)
  if root then
    if vim.startswith(full, root .. "/templates/") then return "helm" end
    if vim.fs.dirname(full) == root and vim.fs.basename(full):match("^values") then
      return "yaml.helm-values"
    end
  end
  if bufnr and vim.api.nvim_buf_is_valid(bufnr) and templated(bufnr) then return "helm" end
end

vim.filetype.add({
  pattern = {
    [".*%.ya?ml"] = yaml,
    [".*/templates/.+%.tpl"] = template,
    [".*/templates/NOTES%.txt"] = template,
  },
})
