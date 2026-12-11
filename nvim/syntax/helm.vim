" Helm chart templates (filetype helm, lua/config/filetypes.lua): YAML, with
" the Go template actions ({{ ... }}, {{- ... -}}) marked as a whole so the
" YAML around them still reads as YAML.
if exists("b:current_syntax")
  finish
endif

runtime! syntax/yaml.vim
unlet! b:current_syntax

" Defined after YAML's, so at a {{ they win over its flow mapping.
syn region helmAction matchgroup=helmDelimiter start=/{{-\=/ end=/-\=}}/
      \ containedin=ALLBUT,helmComment keepend
      \ contains=helmString,helmKeyword,helmVariable,helmField,helmPipe
syn region helmString start=/"/ skip=/\\"/ end=/"/ contained oneline
syn region helmString start=/`/ end=/`/ contained oneline
syn keyword helmKeyword contained if else end range with define template block
      \ include tpl required default empty fail toYaml fromYaml toJson
      \ indent nindent quote squote printf and or not eq ne lt le gt ge len
syn match helmVariable /\$[A-Za-z0-9_]*/ contained
syn match helmField /\.[A-Za-z_][A-Za-z0-9_.]*/ contained
syn match helmPipe /|/ contained
" {{/* ... */}}: after helmAction, so it wins where both start.
syn region helmComment start=/{{-\=\s*\/\*/ end=/\*\/\s*-\=}}/ containedin=ALL keepend

hi def link helmDelimiter Delimiter
hi def link helmAction PreProc
hi def link helmString String
hi def link helmKeyword Keyword
hi def link helmVariable Identifier
hi def link helmField Identifier
hi def link helmPipe Operator
hi def link helmComment Comment

let b:current_syntax = "helm"
