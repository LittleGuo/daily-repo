" Encoding must be set before anything else loads into a buffer.
if &encoding !=# 'utf-8'
  set encoding=utf-8
endif
set fileencodings=ucs-bom,utf-8,gb18030,cp936,latin1

" Windows Terminal: steady (non-blinking) block cursor in all modes.
" DECSCUSR: 1=blinking block 2=steady block 3/4=underline 5/6=bar
let &t_SI = "\e[2 q"
let &t_SR = "\e[2 q"
let &t_EI = "\e[2 q"

" Mouse belongs to Windows Terminal: right-click pastes, native select/scroll.
set mouse=

" Current IME mode (中/英) in the statusline. How it is read depends on the build:
" see the python3 / fallback split at the bottom of this file.
set laststatus=2
set statusline=%<%f\ %h%m%r%=%{get(g:,'ime','')}
" Default StatusLine is bold,reverse, which is a full-width white bar in WT.
hi StatusLine cterm=bold ctermfg=NONE ctermbg=NONE
hi StatusLineNC cterm=NONE ctermfg=NONE ctermbg=NONE

" A window that sets its own window-local 'statusline' overrides the global one
" (pi-super-vim prompt buffers do). Re-append the mark once it is set.
let s:ime_expr = '%{get(g:,''ime'','''')}'

function! s:ImeEnsureStatusline() abort
  " pi-super-vim gives its prompt buffers a window-local statusline
  " ("pi <sid> :Img :Pi send ..."). Its buffers are pi's own session files, so a
  " filename tells nothing: keep only the mark. The :Pi commands still exist.
  if &l:statusline =~# ':PiClose'
    let &l:statusline = '%=' . s:ime_expr
    return
  endif
  " Some other plugin's window-local statusline: append the mark to it.
  if &l:statusline !=# '' && stridx(&l:statusline, s:ime_expr) < 0
    let &l:statusline .= '%=' . s:ime_expr
  endif
endfunction

" Registered before plugins load, so defer past them: a 0 ms timer runs after
" the plugin has set its local value. OptionSet catches a re-set that happens
" without a window or buffer switch.
augroup ime_statusline
  autocmd!
  autocmd BufEnter,WinEnter * call timer_start(0, {-> s:ImeEnsureStatusline()})
  autocmd OptionSet statusline call timer_start(0, {-> s:ImeEnsureStatusline()})
augroup END

" How the mode is read:
"  - vim with +python3 (the native vim92 in a WT tab): ask the IME directly.
"    微信输入法/搜狗/讯飞 report it as IMM open status (IMC_GETOPENSTATUS == 1 is
"    Chinese); 微软拼音/小狼毫/Rime need IMC_GETCONVERSIONMODE bit 0 instead
"    (set g:ime_cmd = 1). vimscript's libcall() cannot do this: SendMessage takes
"    4 arguments and libcall() allows 3.
"  - otherwise (msys2 vim, no python3): fall back to the last character typed.
" 哪个 IME 字段才是"中文"由输入法决定：微信输入法/搜狗/讯飞 用 open status(5)，
" 微软拼音/小狼毫(Rime) 用转换码(1)。换机器换输入法时改这一行。
let g:ime_cmd = 5

if has('python3')
  python3 << PYEOF
import ctypes
_u = ctypes.WinDLL('user32')
_i = ctypes.WinDLL('imm32')


def ime_query(cmd):
    """0/1 for the foreground window's IME, -1 when it cannot be read."""
    w = _i.ImmGetDefaultIMEWnd(_u.GetForegroundWindow())
    if not w:
        return -1
    v = ctypes.c_size_t()
    ok = _u.SendMessageTimeoutW(w, 0x283, cmd, 0, 0, 50, ctypes.byref(v))
    return int(v.value) if ok else -1
PYEOF

  let s:ime_cmd = g:ime_cmd
  let s:ime_last = -1

  function! ImePoll(timer) abort
    let v = py3eval('ime_query(' . s:ime_cmd . ')')
    if v == -1
      return
    endif
    " conversion mode is a bit field, open status is 0/1
    let cn = s:ime_cmd == 1 ? and(v, 1) : v
    if cn == s:ime_last
      return
    endif
    let s:ime_last = cn
    let g:ime = cn ? '中' : '英'
    redrawstatus
  endfunction

  call timer_start(0, 'ImePoll')
  call timer_start(250, 'ImePoll', {'repeat': -1})
else
  function! s:ImeFromInput() abort
    let ch = matchstr(strpart(getline('.'), 0, col('.') - 1), '.$')
    " Only letters (English mode) and CJK/full-width chars (Chinese mode) decide.
    " ASCII punctuation and digits look the same in both modes, so they leave the
    " mark alone.
    if ch =~# '[A-Za-z]'
      let mark = '英'
    elseif char2nr(ch) > 127
      let mark = '中'
    else
      return
    endif
    if mark !=# get(g:, 'ime', '')
      let g:ime = mark
      redrawstatus
    endif
  endfunction

  augroup ime_from_input
    autocmd!
    autocmd TextChanged,TextChangedI * call s:ImeFromInput()
  augroup END
endif
