" syntax/nix.vim's nixAttribute ends its match with \ze[^a-zA-Z0-9_'.-], so a name
" followed by a dot does not match at all: in a dotted path
" (services.foo.enable, flake.modules.nixos.vmware) every component but the
" last one stayed in the default foreground. Defined after that file
" (runtimepath after/) so this match wins. It stays contained, so it only
" applies where the syntax file already allows an attribute name.
syntax clear nixAttribute
syntax match nixAttribute "[a-zA-Z_][a-zA-Z0-9_'-]*" contained
