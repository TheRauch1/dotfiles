-- Filetypes Neovim doesn't detect by itself.
--
-- Helm charts: a template (templates/*.yaml, *.tpl, NOTES.txt under a
-- folder with Chart.yaml) is a Go template around YAML, not YAML. As `yaml`
-- the YAML server marks every {{ }} as an error and prettier rewrites them
-- on save ({{ .Release.Name }} becomes { { .Release.Name } }). As `helm` it
-- gets helm_ls (which runs yaml-language-server on what the template
-- renders), YAML highlighting with the actions marked (../../syntax/helm.vim),
-- YAML's editing settings (../../ftplugin/helm.lua) and no formatter.
-- values*.yaml next to Chart.yaml stay YAML (yaml.helm-values: yamlls and
-- prettier as before, plus helm_ls).

local function chart(path)
  path = vim.fs.normalize(vim.fn.fnamemodify(path, ":p"))
  return vim.fs.root(path, "Chart.yaml"), path
end

local function template(path)
  local root, full = chart(path)
  if root and vim.startswith(full, root .. "/templates/") then return "helm" end
end

local function values(path)
  local root, full = chart(path)
  if root and vim.fs.dirname(full) == root then return "yaml.helm-values" end
end

vim.filetype.add({
  pattern = {
    [".*/templates/.+%.ya?ml"] = template,
    [".*/templates/.+%.tpl"] = template,
    [".*/templates/NOTES%.txt"] = template,
    [".*/values[^/]*%.ya?ml"] = values,
  },
})
