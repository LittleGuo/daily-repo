" Windows Terminal: steady (non-blinking) block cursor in all modes.
" DECSCUSR: 1=blinking block 2=steady block 3/4=underline 5/6=bar
let &t_SI = "\e[2 q"
let &t_SR = "\e[2 q"
let &t_EI = "\e[2 q"

" Mouse belongs to Windows Terminal: right-click pastes, native select/scroll.
set mouse=
