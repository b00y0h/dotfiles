# Project tool badges, shared by both prompts (clock-prompt.zsh and
# p10k-badges.zsh). After _clk_detect runs, $_clk_stack holds the badges as
# prompt %-codes, e.g. " %F{green} 26.1.0%f %F{242}pnpm%f", and
# $_clk_nicons holds how many icons it drew.
#
# Detection only checks whether files exist and reads small files with zsh
# built-ins; tool versions are cached on disk, so this is cheap per prompt.
# A badge turns RED when the installed version doesn't satisfy what the
# project asks for (package.json engines, .nvmrc, .node-version, pyproject
# requires-python, .python-version, go.mod, Cargo rust-version).

zmodload zsh/mapfile 2>/dev/null
zmodload -F zsh/stat b:zstat 2>/dev/null

typeset -g  _clk_stack=''   # tool badges
typeset -gi _clk_nicons=0   # number of icons in the badges

# ---------------------------------------------------------------------------
# Tool versions: looked up ONCE per binary and saved to a cache file keyed by
# the binary's path + modified time, so after the first time it's a lookup.
# ---------------------------------------------------------------------------
typeset -gA _clk_vcache
typeset -g  _clk_vcache_file=${XDG_CACHE_HOME:-$HOME/.cache}/zsh-prompt-versions
if [[ -r $_clk_vcache_file ]]; then
  () { local l; for l in ${(f)mapfile[$_clk_vcache_file]}; do _clk_vcache[${l%%$'\t'*}]=${l#*$'\t'}; done }
fi

# _clk_ver <binary> <command...>  → REPLY = cached first line of output
_clk_ver() {
  local bin=$1; shift
  REPLY=''
  [[ -n $bin && -x $bin ]] || return 1
  local -a st; zstat -A st +mtime -- $bin 2>/dev/null
  local key="$bin:${st[1]}"
  if [[ -z ${_clk_vcache[$key]} ]]; then
    local out; out=$("$@" 2>/dev/null) || return 1
    out=${out%%$'\n'*}
    [[ -n $out ]] || return 1
    _clk_vcache[$key]=$out
    mkdir -p ${_clk_vcache_file:h} 2>/dev/null
    print -r -- "$key"$'\t'"$out" >>| $_clk_vcache_file
  fi
  REPLY=${_clk_vcache[$key]}
}

# Read python version from a venv's pyvenv.cfg (no python started).
_clk_venv_ver() {
  setopt localoptions extendedglob
  local l; REPLY=''
  [[ -r $1/pyvenv.cfg ]] || return 1
  for l in ${(f)mapfile[$1/pyvenv.cfg]}; do
    if [[ $l == version(|_info)[[:space:]]#=* ]]; then
      REPLY=${${l#*=}// /}; REPLY=${(j:.:)${(s:.:)REPLY}[1,3]}; return 0
    fi
  done
  return 1
}

# ---------------------------------------------------------------------------
# Version matching (npm semver + Python specifiers, the common forms).
# Anything we don't understand counts as "ok" so you never get a false red.
# ---------------------------------------------------------------------------

# _clk_vercmp a b → REPLY = -1 / 0 / 1
_clk_vercmp() {
  setopt localoptions extendedglob
  local -a A B; A=(${(s:.:)1}) B=(${(s:.:)2})
  local -i i n=$(( $#A > $#B ? $#A : $#B ))
  local x y
  for (( i = 1; i <= n; i++ )); do
    x=${${A[i]:-0}%%[^0-9]*}; y=${${B[i]:-0}%%[^0-9]*}
    (( 10#${x:-0} < 10#${y:-0} )) && { REPLY=-1; return }
    (( 10#${x:-0} > 10#${y:-0} )) && { REPLY=1;  return }
  done
  REPLY=0
}

# _clk_prefix ver target → true if ver starts with target's components
_clk_prefix() {
  local -a A B; A=(${(s:.:)1}) B=(${(s:.:)2})
  local -i i
  for (( i = 1; i <= $#B; i++ )); do
    (( 10#${${A[i]:-0}%%[^0-9]*} == 10#${B[i]} )) || return 1
  done
  return 0
}

# _clk_cmp1 ver comparator → 0 ok, 1 fails, 2 not understood
_clk_cmp1() {
  setopt localoptions extendedglob
  local v=$1 c=$2
  local op=${c%%[0-9vxX*]*}
  local t=${${c#$op}#v}
  [[ -z $t || $t == (\*|x|X) ]] && return 0
  [[ $t == [0-9]##(.([0-9]##|x|X|\*))# ]] || return 2
  local -a p=(${(s:.:)t})
  local -i wild=0
  while [[ $p[-1] == (x|X|\*) ]]; do p[-1]=(); wild=1; done
  t=${(j:.:)p}
  local -i n=$#p
  local upper
  case $op in
    (''|'='|'=='|'===')
      if (( wild || n < 3 )); then _clk_prefix $v $t; return; fi
      _clk_vercmp $v $t; (( REPLY == 0 )); return ;;
    ('!=') _clk_prefix $v $t && return 1; return 0 ;;
    ('>=') _clk_vercmp $v $t; (( REPLY >= 0 )); return ;;
    ('>')  _clk_vercmp $v $t; (( REPLY > 0 ));  return ;;
    ('<=') _clk_vercmp $v $t; (( REPLY <= 0 )); return ;;
    ('<')  _clk_vercmp $v $t; (( REPLY < 0 ));  return ;;
    ('^')
      if   (( p[1] > 0 || n == 1 )); then upper=$(( p[1] + 1 ))
      elif (( n == 2 || p[2] > 0 )); then upper="0.$(( p[2] + 1 ))"
      else upper="0.0.$(( p[3] + 1 ))"; fi ;;
    ('~')
      if (( n >= 2 )); then upper="$p[1].$(( p[2] + 1 ))"; else upper=$(( p[1] + 1 )); fi ;;
    ('~=')
      (( n >= 2 )) || return 2
      p[-1]=(); p[-1]=$(( p[-1] + 1 )); upper=${(j:.:)p} ;;
    (*) return 2 ;;
  esac
  _clk_vercmp $v $t; (( REPLY >= 0 )) || return 1
  _clk_vercmp $v $upper; (( REPLY < 0 ))
}

# _clk_satisfies ver spec → 0 ok / no opinion, 1 mismatch
_clk_satisfies() {
  setopt localoptions extendedglob
  local v=${1#v} spec=${2//[\"\']/} alt c r
  [[ -n $v && -n $spec ]] || return 0
  [[ $spec == *' - '* ]] && return 0          # hyphen ranges: no opinion
  local -i ok
  for alt in "${(@s:||:)spec}"; do
    alt=${alt//,/ }
    alt=${alt//(#b)([<>=!~^]##)[[:space:]]##/$match[1]}
    ok=1
    for c in ${=alt}; do
      _clk_cmp1 $v $c; r=$?
      (( r == 2 )) && return 0
      (( r == 1 )) && ok=0
    done
    (( ok )) && return 0
  done
  return 1
}

# _clk_badge color icon version [requirement]  → appends to $s
_clk_badge() {
  local color=$1 icon=$2 ver=$3 req=$4
  if [[ -n $ver && -n $req ]] && ! _clk_satisfies $ver $req; then
    s+=" %F{red}${icon} ${ver} (${req//\%/%%})%f"
  else
    s+=" %F{$color}${icon}${ver:+ $ver}%f"
  fi
  (( _clk_nicons++ ))
}

# ---------------------------------------------------------------------------
# Project detection: only checks whether files exist / reads small files with
# zsh built-ins. Walks up from the current folder to the top of the repo.
# Nearest file wins for version requirements.
# ---------------------------------------------------------------------------
_clk_detect() {
  setopt localoptions extendedglob nullglob
  local d=$PWD pm='' venv='' pyfile='' f txt
  local node=0 py=0 docker=0 go=0 rust=0 tf=0 cf=0
  local nodereq='' nodeeng='' pmreq='' pyreq='' pyvreq='' goreq='' rustreq=''
  local -a tfs
  while :; do
    if [[ -r $d/package.json ]]; then
      node=1
      if [[ -z $nodeeng || -z $pmreq ]]; then
        txt=${mapfile[$d/package.json]}
        [[ -z $nodeeng && $txt =~ '"engines"[[:space:]]*:[[:space:]]*\{[^}]*"node"[[:space:]]*:[[:space:]]*"([^"]*)"' ]] && nodeeng=$match[1]
        [[ -z $pmreq && -n $pm && $txt =~ "\"engines\"[[:space:]]*:[[:space:]]*\\{[^}]*\"$pm\"[[:space:]]*:[[:space:]]*\"([^\"]*)\"" ]] && pmreq=$match[1]
      fi
    fi
    if [[ -z $nodereq ]]; then
      for f in .nvmrc .node-version; do
        if [[ -r $d/$f ]]; then
          nodereq=${${(f)mapfile[$d/$f]}[1]//[[:space:]]/}
          [[ $nodereq == [0-9v]* ]] || nodereq='-'   # lts/*, node, stable → skip
          break
        fi
      done
    fi
    if [[ -z $pm ]]; then
      if   [[ -e $d/pnpm-lock.yaml || -e $d/pnpm-workspace.yaml ]]; then pm=pnpm
      elif [[ -e $d/bun.lockb || -e $d/bun.lock ]]; then pm=bun
      elif [[ -e $d/yarn.lock ]]; then pm=yarn
      fi
    fi
    [[ -e $d/requirements.txt || -e $d/setup.py || -e $d/Pipfile ]] && py=1
    if [[ -r $d/pyproject.toml ]]; then
      py=1
      if [[ -z $pyreq ]]; then
        txt=${mapfile[$d/pyproject.toml]}
        if [[ $txt =~ 'requires-python[[:space:]]*=[[:space:]]*["'\'']([^"'\'']*)' ]]; then
          pyreq=$match[1]
        elif [[ $txt =~ '\[tool\.poetry\.dependencies\][^[]*python[[:space:]]*=[[:space:]]*"([^"]*)"' ]]; then
          pyreq=$match[1]
        fi
      fi
    fi
    [[ -z $venv && -r $d/.venv/pyvenv.cfg ]] && venv=$d/.venv
    [[ -z $pyfile && -r $d/.python-version ]] && pyfile=$d/.python-version
    for f in Dockerfile compose.yml compose.yaml docker-compose.yml docker-compose.yaml; do
      [[ -e $d/$f ]] && { docker=1; break }
    done
    if [[ -r $d/go.mod ]]; then
      go=1
      [[ -z $goreq && ${mapfile[$d/go.mod]} =~ '(^|'$'\n'')go[[:space:]]+([0-9.]+)' ]] && goreq=">=$match[2]"
    fi
    if [[ -r $d/Cargo.toml ]]; then
      rust=1
      [[ -z $rustreq && ${mapfile[$d/Cargo.toml]} =~ 'rust-version[[:space:]]*=[[:space:]]*"([0-9.]+)"' ]] && rustreq=">=$match[1]"
    fi
    tfs=($d/*.tf([1])); (( $#tfs )) && tf=1
    [[ -e $d/wrangler.toml || -e $d/wrangler.json || -e $d/wrangler.jsonc ]] && cf=1
    [[ -e $d/.git || $d == $HOME || $d == / ]] && break
    d=${d:h}
  done
  [[ $nodereq == '-' ]] && nodereq=''

  local s=''
  _clk_nicons=0
  if (( node )); then
    _clk_ver "$commands[node]" node -v
    _clk_badge green $'' "${REPLY#v}" "${nodereq:-$nodeeng}"
    if [[ -n $pm ]]; then
      if [[ -n $pmreq ]] && _clk_ver "$commands[$pm]" $pm --version && ! _clk_satisfies $REPLY $pmreq; then
        s+=" %F{red}${pm} ${REPLY} (${pmreq})%f"
      else
        s+=" %F{242}${pm}%f"
      fi
    fi
  fi
  if (( py )) || [[ -n $VIRTUAL_ENV ]]; then
    local pyv='' req=$pyreq
    if [[ -n $VIRTUAL_ENV ]] && _clk_venv_ver $VIRTUAL_ENV; then pyv=$REPLY
    elif [[ -n $venv ]] && _clk_venv_ver $venv; then pyv=$REPLY
    elif [[ $commands[python3] == */shims/* && -n $pyfile ]]; then
      pyv=${${(f)mapfile[$pyfile]}[1]}             # pyenv picks this file
    else
      _clk_ver "$commands[python3]" python3 -V; pyv=${REPLY#Python }
    fi
    # A .python-version is a request for a specific version (prefix match).
    [[ -z $req && -n $pyfile && $commands[python3] != */shims/* ]] && req=${${(f)mapfile[$pyfile]}[1]}
    _clk_badge yellow $'' "$pyv" "$req"
    [[ -n $VIRTUAL_ENV ]] && s+="%F{242}(venv)%f"
  fi
  if (( go )); then
    _clk_ver "$commands[go]" go env GOVERSION
    _clk_badge cyan $'' "${REPLY#go}" "$goreq"
  fi
  if (( rust )); then
    _clk_ver "$commands[rustc]" rustc --version
    _clk_badge 208 $'' "${${(s: :)REPLY}[2]}" "$rustreq"
  fi
  (( docker )) && _clk_badge 39 $''
  (( tf ))     && _clk_badge magenta $''
  (( cf ))     && _clk_badge 214 $''
  _clk_stack=$s
}
