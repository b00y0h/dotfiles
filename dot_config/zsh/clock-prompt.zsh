# Two-line prompt with a live clock on the right of line 1.
#
#   ╭─ (aws:profile) folder git:(branch)  26.1.0 pnpm  3.12.4   15:43:21
#   ╰─➜ _
#
# If the window is too narrow, the tool badges move to their own line so the
# clock always stays on the folder line:
#
#   ╭─ folder git:(main)                  15:43:21
#   │  26.1.0 pnpm  3.9.6 (>=3.11)
#   ╰─➜ _
#
# A badge turns RED when the installed version doesn't satisfy what the
# project asks for (package.json engines, .nvmrc, .node-version,
# pyproject requires-python, .python-version, go.mod, Cargo rust-version).
#
# Why this is cheap: everything (git status, tool detection) runs ONCE per
# prompt in precmd and is stored in variables. The once-per-second clock redraw
# only does string work plus %D{%H:%M:%S}, a zsh built-in — no processes are
# started by the ticking clock. Project files are read with zsh's built-in
# mapfile (no `cat`), and tool versions are cached on disk.

setopt prompt_subst
zmodload zsh/datetime 2>/dev/null

typeset -g  _clk_left=''    # line 1, left part (prompt %-codes, expanded by zsh)
typeset -g  _clk_pad=''     # spaces pushing the clock to the right edge
typeset -g  _clk_extra=''   # optional badge line when the window is narrow

# Visible width of a prompt string → REPLY
_clk_width() {
  setopt localoptions extendedglob
  local plain=${(%)1}
  plain=${plain//$'\e'\[[0-9;]#[A-Za-z]/}
  REPLY=${(m)#plain}
}

_clk_build() {
  local head='%F{blue}╭─%f '
  [[ -n $AWS_PROFILE ]] && head+="%F{yellow}(aws:${AWS_PROFILE//\%/%%})%f "
  head+='%F{cyan}%c%f'
  # Git branch: oh-my-zsh computes it in the background; we just read the result.
  if (( _clk_async_git )); then
    head+=" ${_OMZ_ASYNC_OUTPUT[_omz_git_prompt_info]}"
  else
    head+=" ${_clk_sync_git}"
  fi
  head=${head% }

  local -i clockw=9 hw sw
  _clk_width $head;       hw=$REPLY
  _clk_width $_clk_stack; sw=$REPLY

  # Badges fit on line 1? (leave a little slack in case icons draw wide)
  if [[ -z $_clk_stack ]] || (( hw + sw + clockw + _clk_nicons <= COLUMNS )); then
    _clk_left="$head$_clk_stack"
    _clk_extra=''
    hw+=sw
  else
    _clk_left=$head
    _clk_extra=$'\n''%F{blue}│%f'$_clk_stack
  fi
  local -i width=$(( COLUMNS - hw - clockw ))
  (( width < 1 )) && width=1
  _clk_pad=${(l:width:: :)}
}

# Use oh-my-zsh's background git lookup when available (no lag while typing).
typeset -gi _clk_async_git=0
typeset -g  _clk_sync_git=''
if (( $+functions[_omz_register_handler] && $+functions[_omz_git_prompt_info] )); then
  _omz_register_handler _omz_git_prompt_info
  _clk_async_git=1
fi

# Project detection and tool badges (shared with the Powerlevel10k prompt).
source ${${(%):-%x}:A:h}/project-badges.zsh

_clk_precmd() {
  _clk_detect
  if (( ! _clk_async_git )) && (( $+functions[git_prompt_info] )); then
    _clk_sync_git=$(git_prompt_info)   # fallback: once per prompt, never per tick
  fi
  _clk_build
}
autoload -Uz add-zsh-hook
add-zsh-hook precmd _clk_precmd

# Static prompt string: only cheap variable lookups + the built-in clock.
PROMPT='${_clk_left}${_clk_pad}%F{242}%D{%H:%M:%S}%f${_clk_extra}
%F{blue}╰─%f%(?:%F{green}:%F{red})➜%f '
RPROMPT=''

# Tick once a second while you're sitting at the prompt.
TMOUT=1
TRAPALRM() {
  # Don't redraw while a menu, search, fzf or atuin is on screen.
  case $WIDGET in
    *complete*|*menu*|*isearch*|*search*|*fzf*|*atuin*) return ;;
  esac
  _clk_build            # pure string work, no processes started
  zle && zle reset-prompt
}

# Re-align the clock when the window is resized.
TRAPWINCH() {
  _clk_build
  zle && zle reset-prompt
}
