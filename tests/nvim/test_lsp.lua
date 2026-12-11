-- Language server settings (plugins/lsp.lua).
require("lazy").load({ plugins = { "nvim-lspconfig" } })

return {
  -- Helm templates: the Kubernetes schema for hover and completion, but no
  -- schema errors (a custom resource without a schema got one per key).
  -- helm_ls's `config` replaces its defaults, so they must all be there.
  helm_templates_not_schema_checked = function()
    local yamlls = vim.lsp.config.helm_ls.settings["helm-ls"].yamlls.config
    T.eq(yamlls.validate, false)
    T.eq(yamlls.schemas, { kubernetes = "templates/**" })
    T.eq(yamlls.hover, true)
    T.eq(yamlls.completion, true)
  end,

  inlay_hints_on = function()
    T.eq(vim.lsp.inlay_hint.is_enabled(), true)
  end,
}
