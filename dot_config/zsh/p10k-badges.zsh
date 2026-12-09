# Powerlevel10k layout that matches clock-prompt.zsh:
#
#   ╭─ (aws:profile) folder  main ?1                      15:43:21
#   │  26.1.0 pnpm  3.12.4
#   ╰─➜ _
#
# The tool badges always sit on their own line (the line is dropped when the
# folder isn't a project), so the clock never gets pushed off line 1.
#
# Loaded AFTER ~/.p10k.zsh, so it wins over anything `p10k configure` writes.
# The badges and the red version-mismatch check come from project-badges.zsh,
# the same code clock-prompt.zsh uses.

source ${${(%):-%x}:A:h}/project-badges.zsh

# Custom segment: all project badges in one piece. $_clk_stack is prompt
# %-codes (colors included), which `p10k segment -t` expands as-is.
function prompt_project_badges() {
  _clk_detect
  [[ -n $_clk_stack ]] || return
  p10k segment -t "${_clk_stack# }"
}

# Hide the badge line entirely when there are no badges, instead of leaving
# an empty "│" line. Runs before p10k draws each prompt.
function _p10k_badges_line() {
  (( $+functions[p10k] )) || return
  _clk_detect
  if [[ -n $_clk_stack ]]; then
    p10k display 2=show
  else
    p10k display 2=hide
  fi
}

() {
  emulate -L zsh

  # Line 1: aws, folder, git ............ clock
  # Line 2: tool badges
  # Line 3: ➜
  typeset -g POWERLEVEL9K_LEFT_PROMPT_ELEMENTS=(
    aws dir vcs
    newline
    project_badges
    newline
    prompt_char
  )
  typeset -g POWERLEVEL9K_RIGHT_PROMPT_ELEMENTS=(time)

  # Frame down the left side, in blue.
  typeset -g POWERLEVEL9K_MULTILINE_FIRST_PROMPT_PREFIX='%F{blue}╭─%f '
  typeset -g POWERLEVEL9K_MULTILINE_NEWLINE_PROMPT_PREFIX='%F{blue}│%f '
  typeset -g POWERLEVEL9K_MULTILINE_LAST_PROMPT_PREFIX='%F{blue}╰─%f'
  typeset -g POWERLEVEL9K_PROMPT_ADD_NEWLINE=false

  # ➜ green after success, red after a failed command.
  typeset -g POWERLEVEL9K_PROMPT_CHAR_{OK,ERROR}_VIINS_CONTENT_EXPANSION='➜'
  typeset -g POWERLEVEL9K_PROMPT_CHAR_OK_{VIINS,VICMD,VIVIS,VIOWR}_FOREGROUND=green
  typeset -g POWERLEVEL9K_PROMPT_CHAR_ERROR_{VIINS,VICMD,VIVIS,VIOWR}_FOREGROUND=red

  # Folder: just its name, in cyan (like %c).
  typeset -g POWERLEVEL9K_SHORTEN_STRATEGY=truncate_to_last
  typeset -g POWERLEVEL9K_DIR_{FOREGROUND,SHORTENED_FOREGROUND,ANCHOR_FOREGROUND}=cyan
  typeset -g POWERLEVEL9K_DIR_ANCHOR_BOLD=false
  typeset -g POWERLEVEL9K_DIR_VISUAL_IDENTIFIER_EXPANSION=''

  # AWS profile: always shown when set, as "(aws:profile)" in yellow.
  # (~/.p10k.zsh only shows it while typing aws/cdk/terraform; unsetting removes that.)
  unset POWERLEVEL9K_AWS_SHOW_ON_COMMAND
  typeset -g POWERLEVEL9K_AWS_DEFAULT_FOREGROUND=yellow
  typeset -g POWERLEVEL9K_AWS_VISUAL_IDENTIFIER_EXPANSION=''
  typeset -g POWERLEVEL9K_AWS_CONTENT_EXPANSION='(aws:${P9K_AWS_PROFILE//\%/%%})'

  # Clock: HH:MM:SS in grey, ticking every second.
  typeset -g POWERLEVEL9K_TIME_FORMAT='%D{%H:%M:%S}'
  typeset -g POWERLEVEL9K_TIME_FOREGROUND=242
  typeset -g POWERLEVEL9K_TIME_VISUAL_IDENTIFIER_EXPANSION=''
  typeset -g POWERLEVEL9K_TIME_UPDATE_ON_COMMAND=false
  typeset -g POWERLEVEL9K_EXPERIMENTAL_TIME_REALTIME=true
}

autoload -Uz add-zsh-hook
add-zsh-hook precmd _p10k_badges_line

(( ! $+functions[p10k] )) || p10k reload
