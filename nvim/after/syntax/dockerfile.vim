" syntax/dockerfile.vim sends the arguments of ADD and COPY to dockerfileJSON,
" which only matches a JSON array. In the plain form (COPY . /src) nothing
" follows the instruction, so the paths stayed in the default foreground.
" Defined after that file (runtimepath after/) so this match wins.
syntax match dockerfileInstruction contained /\v<(ADD|COPY)>(\s+--\S+)*\ze\s+[^\[]/ contains=dockerfileKeyword,dockerfileOption skipwhite nextgroup=dockerfileValue
