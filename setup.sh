#!/usr/bin/env bash
# =============================================================================
#  AI Engineer setup: macOS, Linux and WSL2              (Windows: setup.ps1)
#
#  Checks every tool the course needs and installs or fixes only what's
#  missing. Anything it installs goes into ~/ai-eng (except Claude Code,
#  whose installer always uses ~/.local/bin). Safe to run again at any time.
#
#  If your terminals can't find the tools yet, it adds one line to your shell
#  profile that loads them into every new terminal, and into VS Code itself
#  (notebooks, extensions). To load them by hand instead, use --no-auto-load,
#  then run this in each terminal where you want them:
#    source ~/ai-eng/env.sh
#  On a Mac, VS Code's `code` command goes in your profile either way.
#
#  Run with:
#    bash ~/ai-eng/setup.sh            check, and fix what's missing
#    bash ~/ai-eng/setup.sh --check    check only: change nothing
#
#  Options:
#    --check         Report only; change nothing
#    --no-auto-load  Don't load the tools in new terminals (takes the line out again)
#    --tools-only    Skip the Git name/email and GitHub SSH steps
#    --yes           Ask no questions; take the defaults (CI=true does the same)
#    --no-copy       Don't copy the report to the clipboard
#
#  Settings (environment variables):
#    PYTHON_VERSION=3.13  installed when there's no Python 3.12-3.14 already
#    NODE_VERSION=24      INSTALL_HOMEBREW=yes|no (Mac only)
#
#  Exit code: 0 when nothing failed (warnings are fine), 1 otherwise.
#  Must run on macOS's bash 3.2: no associative arrays, mapfile or ${x,,}.
# =============================================================================
set -uo pipefail   # deliberately no `set -e`: every step reports, then we carry on

SETUP_VERSION="2026.12.1"                   # shown in every report: change it with each release
AI_ENG="${AI_ENG_HOME:-$HOME/ai-eng}"
PYTHON_VERSION="${PYTHON_VERSION:-3.13}"   # installed only when no Python in the range below exists
PY_MIN="3.12"; PY_MAX="3.14"                # any version in this range (inclusive) is fine
PY_RANGE=">=$PY_MIN,<3.$(( ${PY_MAX#3.} + 1 ))"
UV_MIN="0.9"                                # the first uv that knows every Python in that range
NODE_VERSION="${NODE_VERSION:-24}"          # major version only
ENV_FILE="$AI_ENG/env.sh"
LOG="$AI_ENG/setup.log"
REPORT_FILE="$AI_ENG/setup-report.txt"
TILDE='~'; AI_ENG_SHOWN="${AI_ENG/#$HOME/$TILDE}"
ENV_SHOWN="$AI_ENG_SHOWN/env.sh"

# What the student's own terminal had before this script touched anything.
ORIG_PATH="$PATH"
ACTIVE=0; [ -n "${AI_ENG_HOME:-}" ] && ACTIVE=1

CHECK=0; TOOLS_ONLY=0; INTERACTIVE=1; COPY=1; AUTO_LOAD=1
if [ "${CI:-}" = "true" ]; then INTERACTIVE=0; COPY=0; fi
[ -t 0 ] || INTERACTIVE=0          # no keyboard attached: never wait for an answer
for arg in "$@"; do
  case "$arg" in
    --check)        CHECK=1 ;;
    --no-auto-load) AUTO_LOAD=0 ;;
    --tools-only)   TOOLS_ONLY=1 ;;
    --yes|-y)       INTERACTIVE=0 ;;
    --no-copy)      COPY=0 ;;
    -h|--help)      awk 'NR > 1 { if (!/^#/) exit; sub(/^# ?/, ""); print }' "$0"; exit 0 ;;
    *) echo "Unknown option: $arg (try --help)"; exit 2 ;;
  esac
done

# ============================================================================= output
if [ -t 1 ]; then
  GREEN=$'\033[32m'; CYAN=$'\033[36m'; YELLOW=$'\033[33m'; RED=$'\033[31m'
  DIM=$'\033[2m'; BOLD=$'\033[1m'; RESET=$'\033[0m'
else
  GREEN=""; CYAN=""; YELLOW=""; RED=""; DIM=""; BOLD=""; RESET=""
fi

REPORT=""; N_FAIL=0; N_WARN=0; N_DONE=0
add() { REPORT+="$1"$'\n'; }
row() { # colour, tag, label, message
  printf '  %s%-6s%s %-16s %s\n' "$1" "$2" "$RESET" "$3" "$4"
  add "$(printf '%-6s %-16s %s' "$2" "$3" "$4")"
}
ok()    { row "$GREEN"  "[ OK ]" "$1" "$2"; }
done_() { row "$CYAN"   "[DONE]" "$1" "$2"; N_DONE=$((N_DONE + 1)); }
info()  { row "$DIM"    "[ -- ]" "$1" "$2"; }
warn()  { row "$YELLOW" "[WARN]" "$1" "$2"; N_WARN=$((N_WARN + 1)); }
fail()  { row "$RED"    "[FAIL]" "$1" "$2"; N_FAIL=$((N_FAIL + 1)); }
hint()  { printf '         %s-> %s%s\n' "$DIM" "$1" "$RESET"; add "         -> $1"; }
say()   { printf '         %s%s...%s\n' "$DIM" "$1" "$RESET"; }
section() { printf '\n%s%s%s\n' "$BOLD" "$1" "$RESET"; add ""; add "## $1"; }

have() { command -v "$1" >/dev/null 2>&1; }
log()  { [ -d "$AI_ENG" ] && printf '\n=== %s  %s\n' "$(date '+%H:%M:%S')" "$*" >>"$LOG"; return 0; }

# Runs a command with its output going to the log. On failure, shows the end of it.
run_logged() {
  local start
  log "$*"
  start=$(($(wc -l <"$LOG") + 1))
  if "$@" >>"$LOG" 2>&1; then return 0; fi
  printf '%s' "$DIM"; tail -n "+$start" "$LOG" | tail -n 8 | sed 's/^/         | /'; printf '%s' "$RESET"
  return 1
}

ask_yn() { # question, default (y|n). Returns 0 for yes.
  local answer
  if [ "$INTERACTIVE" -eq 0 ]; then [ "$2" = y ]; return; fi
  printf '\n  %s ' "$1"; read -r answer || answer=""
  case "${answer:-$2}" in [Yy]*) return 0 ;; *) return 1 ;; esac
}
ask_text() { # prompt -> answer on stdout
  local answer
  printf '  %s ' "$1" >&2; read -r answer || answer=""
  printf '%s' "$answer"
}

copy_to_clipboard() {
  local clip
  for clip in pbcopy clip.exe wl-copy "xclip -selection clipboard"; do
    # shellcheck disable=SC2086  # $clip may hold a command plus its options
    if have "${clip%% *}" && printf '%s' "$1" | $clip >/dev/null 2>&1; then return 0; fi
  done
  return 1
}

open_url() {
  if [ "$OS" = Darwin ]; then open "$1" >/dev/null 2>&1
  elif [ "$IS_WSL" -eq 1 ] && have cmd.exe; then cmd.exe /c start "" "$1" >/dev/null 2>&1
  elif have xdg-open; then xdg-open "$1" >/dev/null 2>&1
  else return 1; fi
}

# ============================================================================= where are we?
OS="$(uname -s)"; ARCH="$(uname -m)"; IS_WSL=0
case "$OS" in
  Darwin) OS_NAME="macOS $(sw_vers -productVersion 2>/dev/null)" ;;
  Linux)
    # shellcheck disable=SC1091
    OS_NAME="$( (. /etc/os-release 2>/dev/null && echo "$PRETTY_NAME") || echo Linux)"
    if grep -qi microsoft /proc/version 2>/dev/null; then IS_WSL=1; OS_NAME="$OS_NAME (WSL2)"; fi ;;
  *) echo "This script is for macOS and Linux. On Windows, use setup.ps1."; exit 2 ;;
esac

if [ "${TERM_PROGRAM:-}" = "vscode" ]; then
  TERMINAL="VS Code"
  RESTART="Quit VS Code completely (Mac: Cmd+Q, otherwise close every VS Code window) and open it again"
elif [ "${TERMINAL_EMULATOR:-}" = "JetBrains-JediTerm" ]; then
  TERMINAL="JetBrains IDE"
  RESTART="Quit the IDE completely (File > Exit, or Cmd+Q on Mac) and open it again"
else
  TERMINAL="${TERM_PROGRAM:-unknown}"
  RESTART="Close this terminal window and open a new one"
fi

case "$(basename "${SHELL:-bash}")" in
  zsh)  PROFILES="$HOME/.zshrc" ;;
  bash) if [ "$OS" = Darwin ]; then PROFILES="$HOME/.bash_profile $HOME/.bashrc"; else PROFILES="$HOME/.bashrc"; fi ;;
  *)    PROFILES="$HOME/.profile" ;;
esac
PROFILES_SHOWN="${PROFILES//$HOME/$TILDE}"
CODE_MARK="# AI Engineer setup: VS Code 'code' command"
LOAD_MARK="$ENV_FILE\"  # AI Engineer setup"
LOAD_LINE="[ -f \"$ENV_FILE\" ] && . \"$ENV_FILE\"  # AI Engineer setup"

# The setup's lines in the shell profile. Each ends in a marker, so it's added only
# once and can be taken out again.
in_profiles() { local p; for p in $PROFILES; do grep -qsF "$1" "$p" || return 1; done; return 0; }
add_to_profiles() { # marker, line
  local p
  for p in $PROFILES; do
    grep -qsF "$1" "$p" && continue
    [ -f "$p" ] && [ ! -f "$p.before-ai-eng" ] && cp "$p" "$p.before-ai-eng"
    printf '\n%s\n' "$2" >>"$p"
  done
  in_profiles "$1"
}
remove_from_profiles() { # marker. False when no profile had it.
  local p removed=1
  for p in "$HOME/.zshrc" "$HOME/.zprofile" "$HOME/.bashrc" "$HOME/.bash_profile" "$HOME/.profile"; do
    grep -qsF "$1" "$p" || continue
    cp "$p" "$p.before-ai-eng-update"
    grep -vF "$1" "$p.before-ai-eng-update" >"$p"   # rewrites in place, keeping the file's permissions
    removed=0
  done
  return $removed
}

SUDO=""
if [ "$(id -u)" -ne 0 ]; then SUDO="sudo"; fi

RERUN="Run the setup again (without --check): it fixes what's missing"
LOGHINT="Details are in $LOG. Run the setup again; if it fails the same way, share that file"

# Installs Linux packages with whichever package manager the system has.
install_packages() {
  local pm=""
  for pm in apt-get dnf zypper pacman; do have "$pm" && break; pm=""; done
  if [ -z "$pm" ]; then return 1; fi
  if [ -n "$SUDO" ]; then
    have sudo || return 1
    if ! sudo -n true 2>/dev/null; then
      echo "         Your computer password is needed to install $*. (It won't show as you type.)"
      sudo -v || return 1
    fi
  fi
  case "$pm" in
    apt-get) run_logged $SUDO apt-get update -qq && run_logged $SUDO env DEBIAN_FRONTEND=noninteractive apt-get install -y -qq "$@" ;;
    dnf)     run_logged $SUDO dnf install -y -q "$@" ;;
    zypper)  run_logged $SUDO zypper --non-interactive install "$@" ;;
    pacman)  run_logged $SUDO pacman -S --noconfirm --needed "$@" ;;
  esac
}

# A program installed in a standard place but missing from this terminal's PATH
# almost always means the terminal (or the editor around it) predates the setup.
find_hidden() {
  local cmd="$1" dir
  for dir in "$AI_ENG/bin" "$AI_ENG/node/bin" "$HOME/.local/bin" /opt/homebrew/bin /usr/local/bin \
             "$AI_ENG"/nvm/versions/node/*/bin "$HOME"/.nvm/versions/node/*/bin; do
    if [ -x "$dir/$cmd" ]; then echo "$dir/$cmd"; return 0; fi
  done
  return 1
}
missing() { # label, command
  local where
  if where="$(find_hidden "$2")"; then
    warn "$1" "installed ($where), but this terminal can't see it"
    hint "$RESTART"
  else
    fail "$1" "not installed"
    hint "$RERUN"
  fi
}

# Loads env.sh into this script. It can run nvm, which isn't written for `set -u`.
# shellcheck disable=SC1090
load_env() { set +u; . "$ENV_FILE" >/dev/null 2>&1; set -u; hash -r; }

version_in() { # PATH, command -> its version, or nothing when that PATH doesn't have it
  env PATH="$1" "$2" --version 2>/dev/null | sed -n '1s/^[^0-9]*\([0-9][0-9.]*\).*/\1/p'
}
older_than() { # version, oldest one that will do (24 or 0.9). False for anything that isn't a version.
  local got="$1" want="$2" g w
  while [ -n "$want" ]; do
    g="${got%%.*}"; w="${want%%.*}"
    case "$g" in ''|*[!0-9]*) return 1 ;; esac
    [ "$g" -lt "$w" ] && return 0
    [ "$g" -gt "$w" ] && return 1
    case "$got" in *.*) got="${got#*.}" ;; *) got="" ;; esac
    case "$want" in *.*) want="${want#*.}" ;; *) want="" ;; esac
  done
  return 1
}

# ============================================================================= header
printf '%sAI Engineer setup%s %s%s (%s)%s\n' "$BOLD" "$RESET" "$DIM" "$SETUP_VERSION" \
  "$([ "$CHECK" -eq 1 ] && echo "check only: nothing will be changed" || echo "checks each item and fixes what's missing")" "$RESET"
printf '%sSystem: %s (%s) | Terminal: %s%s\n' "$DIM" "$OS_NAME" "$ARCH" "$TERMINAL" "$RESET"
add "AI Engineer setup $SETUP_VERSION$([ "$CHECK" -eq 1 ] && echo ' --check')  $(date '+%Y-%m-%d %H:%M')"
add "System:   $OS_NAME ($ARCH)"
add "Terminal: $TERMINAL, shell ${SHELL:-unknown}"

# ============================================================================= base folder
section "Base folder (~/ai-eng)"

if [ "$CHECK" -eq 1 ]; then
  # Students who followed the step-by-step guide installed the tools themselves,
  # so there's no ~/ai-eng to find. That's fine: the tool checks below decide.
  if [ -f "$ENV_FILE" ]; then ok "Base folder" "$AI_ENG"
  else info "Base folder" "$AI_ENG_SHOWN not created (fine if you installed the tools yourself)"; fi
else
  mkdir -p "$AI_ENG/bin" "$AI_ENG/python"
  : >>"$LOG"
  log "setup $SETUP_VERSION started: $OS_NAME, $TERMINAL"
  cat >"$ENV_FILE" <<EOF
# Puts the AI Engineer tools on a terminal's PATH. Written by the AI Engineer setup
# and rewritten every time it runs, so put your own settings elsewhere.
AI_ENG_HOME="$AI_ENG"; export AI_ENG_HOME
if [ -x /opt/homebrew/bin/brew ] && ! command -v brew >/dev/null 2>&1; then eval "\$(/opt/homebrew/bin/brew shellenv)"; fi
# Node.js from an older version of this setup, which used nvm
if [ ! -d "\$AI_ENG_HOME/node" ] && [ -s "\$AI_ENG_HOME/nvm/nvm.sh" ]; then
  NVM_DIR="\$AI_ENG_HOME/nvm"; export NVM_DIR
  . "\$NVM_DIR/nvm.sh"
fi
case ":\$PATH:" in *":\$HOME/.local/bin:"*) ;; *) PATH="\$HOME/.local/bin:\$PATH" ;; esac
# These two go first, so an older uv or Node.js elsewhere doesn't get in the way
case "\$PATH:" in "\$AI_ENG_HOME/bin:\$AI_ENG_HOME/node/bin:"*) ;; *) PATH="\$AI_ENG_HOME/bin:\$AI_ENG_HOME/node/bin:\$PATH" ;; esac
export PATH
# Only for the uv in this folder. If you have your own, it keeps its own Pythons.
if [ -x "\$AI_ENG_HOME/bin/uv" ]; then
  UV_PYTHON_INSTALL_DIR="\$AI_ENG_HOME/python"; export UV_PYTHON_INSTALL_DIR
  UV_PYTHON_BIN_DIR="\$AI_ENG_HOME/bin"; export UV_PYTHON_BIN_DIR
fi
EOF
  cat >"$AI_ENG/README.txt" <<EOF
This folder holds the tools installed by the AI Engineer setup. Keep your own
projects in a different folder, so that you can delete this one at any time.

  bin/          uv (Python package manager)
  python/       Python versions installed by uv
  node/         Node.js and npm (only if you didn't already have Node.js $NODE_VERSION or newer)
  nvm/          the same, if an older version of this setup installed it
  env.sh        puts all of the above on a terminal's PATH
  setup.sh      run again at any time: bash ~/ai-eng/setup.sh  (or --check)
  setup.log     what the last runs did, for troubleshooting

New terminals load env.sh through one line in $PROFILES_SHOWN.
To load the tools by hand instead, run "bash ~/ai-eng/setup.sh --no-auto-load",
then "source ~/ai-eng/env.sh" in each terminal where you want them.

To remove the tools:
  1. Run "bash ~/ai-eng/setup.sh --no-auto-load" to take that line out again.
  2. Make sure there are no projects of yours in this folder, then delete it.
Projects set up with the Python in this folder stop working until you install uv
again and run "uv sync" in them.

These aren't in this folder, so deleting it leaves them alone:
  - Claude Code, in ~/.local/bin and ~/.local/share/claude
  - uv's settings and downloads, in ~/.config/uv and ~/.cache/uv
  - your Git name and email, your SSH key, and VS Code with its extensions
  - on a Mac, the 'code' command: the line in $PROFILES_SHOWN
    ending in "$CODE_MARK"
EOF
  ok "Base folder" "$AI_ENG"
fi

# Older versions also linked 'code' into ~/ai-eng/bin; it now lives in the profile.
if [ "$CHECK" -eq 0 ] && [ -L "$AI_ENG/bin/code" ]; then rm -f "$AI_ENG/bin/code"; fi

# From here on, the script runs with env.sh loaded: the same tools that a student's
# terminals get. This doesn't touch the terminal it was started from.
if [ -f "$ENV_FILE" ]; then load_env; fi
if [ "$CHECK" -eq 0 ]; then
  if ! have curl; then
    say "installing curl"
    install_packages curl || { fail "curl" "needed to download tools, and couldn't be installed"; exit 1; }
  fi
fi

# ============================================================================= tools
section "Tools"

# ---- Git. On a Mac it comes with Apple's developer tools; /usr/bin/git is only
# a stub that opens an install dialog until those are installed.
git_ok() {
  if [ "$OS" = Darwin ]; then xcode-select -p >/dev/null 2>&1 && have git; else have git; fi
}
if git_ok; then
  ok "Git" "$(git --version | awk '{print $3}')"
elif [ "$CHECK" -eq 1 ]; then
  if [ "$OS" = Darwin ]; then fail "Git" "Apple's developer tools are not installed"; hint "$RERUN"; else missing "Git" git; fi
elif [ "$OS" = Darwin ]; then
  echo "         A window will open: click Install, then Agree. It takes 5-15 minutes."
  xcode-select --install >/dev/null 2>&1
  printf '         Waiting for the install to finish'
  for _ in $(seq 1 180); do git_ok && break; printf '.'; sleep 10; done; echo
  if git_ok; then done_ "Git" "$(git --version | awk '{print $3}') installed"
  else fail "Git" "Apple's developer tools didn't finish installing"; hint "Finish the install window, then run the setup again"; fi
else
  say "installing Git"
  if install_packages git && have git; then done_ "Git" "$(git --version | awk '{print $3}') installed"
  else fail "Git" "couldn't be installed"; hint "$LOGHINT"; fi
fi

# ---- Homebrew (Mac only, optional: nothing in the setup needs it)
if [ "$OS" = Darwin ]; then
  BREW=""
  # First match wins: an Apple Silicon Homebrew beats a leftover Intel one in /usr/local.
  for b in /opt/homebrew/bin/brew /usr/local/bin/brew; do [ -x "$b" ] && { BREW="$b"; break; }; done
  if [ -n "$BREW" ]; then
    ok "Homebrew" "$("$BREW" --version 2>/dev/null | awk 'NR==1{print $2}') (optional)"
  elif [ "$CHECK" -eq 1 ]; then
    info "Homebrew" "not installed (optional)"
  else
    want="${INSTALL_HOMEBREW:-}"
    if [ -z "$want" ]; then
      if ask_yn "Homebrew is optional: the course doesn't need it. Install it anyway? [y/N]" n; then want=yes; else want=no; fi
    fi
    if [ "$want" = yes ]; then
      echo "         Installing Homebrew. It asks for your computer password (it won't show as you type)."
      # Homebrew treats ANY value of NONINTERACTIVE (even 0) as "don't ask", so set it only when needed.
      brew_env=""; [ "$INTERACTIVE" -eq 0 ] && brew_env="NONINTERACTIVE=1"
      if env $brew_env /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"; then
        done_ "Homebrew" "installed"
      else
        fail "Homebrew" "install failed"; hint "Homebrew is optional: the rest of the setup doesn't need it"
      fi
    else
      info "Homebrew" "skipped (optional)"
    fi
  fi
fi

# ---- uv: Python's package and project manager. An older one of your own is left alone:
# the course's copy goes into ~/ai-eng/bin, which comes first on PATH.
v="$(version_in "$PATH" uv)"
if [ -n "$v" ] && ! older_than "$v" "$UV_MIN"; then
  ok "uv" "$v"
elif [ "$CHECK" -eq 1 ]; then
  if [ -n "$v" ]; then warn "uv" "$v is older than the course needs ($UV_MIN+)"; hint "$RERUN"; else missing "uv" uv; fi
else
  say "installing uv into ~/ai-eng/bin"
  if run_logged env UV_INSTALL_DIR="$AI_ENG/bin" UV_NO_MODIFY_PATH=1 INSTALLER_NO_MODIFY_PATH=1 \
       bash -c 'set -o pipefail; curl -LsSf https://astral.sh/uv/install.sh | sh' && [ -x "$AI_ENG/bin/uv" ]; then
    load_env   # also tells uv to keep its Pythons in ~/ai-eng/python
    done_ "uv" "$(version_in "$PATH" uv) installed in ~/ai-eng/bin"
  else
    fail "uv" "couldn't be installed"; hint "$LOGHINT"
  fi
fi

# ---- Python: any version from 3.12 to 3.14 is fine. If there's none, uv installs
# $PYTHON_VERSION: into ~/ai-eng/python, or where your own uv keeps them.
py_version() { "$1" -c 'import sys; print(*sys.version_info[:3], sep=chr(46))' 2>/dev/null; }
if ! have uv; then
  info "Python" "not checked (needs uv)"
else
  PY_INSTALLED=0
  py="$(uv python find --no-project "$PY_RANGE" 2>/dev/null || true)"
  if [ -n "$py" ] && pyv="$(py_version "$py")" && [ -n "$pyv" ]; then
    ok "Python" "$pyv"
  elif [ -n "$py" ]; then
    warn "Python" "found at $py, but it didn't report its version"
    hint "Try running it: \"$py\" --version"
  elif [ "$CHECK" -eq 1 ]; then
    fail "Python" "no Python $PY_MIN-$PY_MAX installed"; hint "$RERUN"
  else
    where="$(uv python dir 2>/dev/null)"; where="${where/#$HOME/$TILDE}"
    say "installing Python $PYTHON_VERSION into $where"
    if run_logged uv python install "$PYTHON_VERSION" && py="$(uv python find --no-project "$PYTHON_VERSION" 2>/dev/null)"; then
      done_ "Python" "$(py_version "$py") installed in $where"
      PY_INSTALLED=1
    else
      fail "Python" "$PYTHON_VERSION couldn't be installed"; hint "$LOGHINT"
    fi
  fi

  # A default for new projects matters only when you've chosen one, or when
  # the setup had to install Python itself (so uv picks that one).
  pin="$(cd / && uv python pin --global 2>/dev/null | head -1)"
  case "$pin" in
    3.1[2-4]|3.1[2-4].*) ok "Default Python" "$pin" ;;
    [0-9]*)              info "Default Python" "$pin (your setting, kept)" ;;
    *)
      if [ "$PY_INSTALLED" -eq 1 ]; then
        if run_logged uv python pin --global "$PYTHON_VERSION"; then
          done_ "Default Python" "$PYTHON_VERSION for projects that don't choose their own"
        else
          warn "Default Python" "couldn't be set"; hint "$LOGHINT"
        fi
      fi ;;
  esac
fi

# ---- Node.js: kept if it's new enough, otherwise a portable copy in ~/ai-eng/node
install_node() { # from nodejs.org, checked against its published checksums
  local plat base file tmp="$AI_ENG/node-download"
  case "$OS $ARCH" in
    "Darwin arm64")                 plat="darwin-arm64" ;;
    "Darwin x86_64")                plat="darwin-x64" ;;
    "Linux x86_64")                 plat="linux-x64" ;;
    "Linux aarch64"|"Linux arm64")  plat="linux-arm64" ;;
    *) echo "nodejs.org has no download for $OS $ARCH"; return 1 ;;
  esac
  base="https://nodejs.org/dist/latest-v$NODE_VERSION.x"
  rm -rf "${tmp:?}"; mkdir -p "$tmp" || return 1
  curl -fsSL "$base/SHASUMS256.txt" -o "$tmp/SHASUMS256.txt" || return 1
  file="$(sed -n "s/^[0-9a-f]\{64\}  \(node-v[0-9.]*-$plat\.tar\.gz\)\$/\1/p" "$tmp/SHASUMS256.txt")"
  if [ -z "$file" ]; then echo "No $plat download listed in $base/SHASUMS256.txt"; return 1; fi
  echo "Downloading $base/$file"
  curl -fsSL "$base/$file" -o "$tmp/$file" || return 1
  grep "  $file\$" "$tmp/SHASUMS256.txt" >"$tmp/checksum"
  (cd "$tmp" && if have sha256sum; then sha256sum -c checksum; else shasum -a 256 -c checksum; fi) || return 1
  tar -xzf "$tmp/$file" -C "$tmp" || return 1
  rm -rf "${AI_ENG:?}/node"
  mv "$tmp/${file%.tar.gz}" "$AI_ENG/node" && rm -rf "${tmp:?}"
}

v="$(version_in "$PATH" node)"
if [ -n "$v" ] && ! older_than "$v" "$NODE_VERSION"; then
  ok "Node.js" "$v"
elif [ "$CHECK" -eq 1 ]; then
  if [ -n "$v" ]; then warn "Node.js" "$v is older than the course needs ($NODE_VERSION+)"; hint "$RERUN"; else missing "Node.js" node; fi
else
  say "installing Node.js $NODE_VERSION into ~/ai-eng/node"
  if run_logged install_node; then
    load_env
    done_ "Node.js" "$(version_in "$PATH" node) installed in ~/ai-eng/node"
  else
    fail "Node.js" "$NODE_VERSION couldn't be installed"; hint "$LOGHINT"
  fi
fi
if have node; then
  if have npm; then ok "npm" "$(npm --version 2>/dev/null)"; else missing "npm" npm; fi
fi

# ---- Claude Code (its installer always uses ~/.local/bin)
if have claude; then
  ok "Claude Code" "$(claude --version 2>/dev/null | awk '{print $1}')"
elif [ "$CHECK" -eq 1 ]; then
  missing "Claude Code" claude
else
  say "installing Claude Code"
  if run_logged bash -c 'set -o pipefail; curl -fsSL https://claude.ai/install.sh | bash' && have claude; then
    done_ "Claude Code" "$(claude --version 2>/dev/null | awk '{print $1}') installed"
  else
    fail "Claude Code" "couldn't be installed"; hint "$LOGHINT"
  fi
fi

# ---- VS Code's `code` command (VS Code itself is installed by hand first).
VSCODE_APP=""
for app in "/Applications/Visual Studio Code.app" "$HOME/Applications/Visual Studio Code.app"; do
  [ -d "$app" ] && { VSCODE_APP="$app"; break; }
done
PROFILE_CHANGED=0

if PATH="$ORIG_PATH" command -v code >/dev/null 2>&1; then
  ok "VS Code" "$(PATH="$ORIG_PATH" code --version 2>/dev/null | head -1) ('code' command works)"
elif [ -n "$VSCODE_APP" ] && in_profiles "$CODE_MARK"; then
  if [ "$CHECK" -eq 1 ]; then
    warn "VS Code" "'code' is set up in $PROFILES_SHOWN, but this terminal opened before that"
    hint "Open a new terminal (Terminal > New Terminal)"
  else
    ok "VS Code" "'code' command set up in $PROFILES_SHOWN (new terminals)"
  fi
elif [ -n "$VSCODE_APP" ]; then
  if [ "$CHECK" -eq 1 ]; then
    warn "VS Code" "installed, but the 'code' command isn't set up"; hint "$RERUN"
  elif add_to_profiles "$CODE_MARK" "export PATH=\"\$PATH:$VSCODE_APP/Contents/Resources/app/bin\"  $CODE_MARK"; then
    PROFILE_CHANGED=1
    done_ "VS Code" "'code' command added to $PROFILES_SHOWN (works in new terminals)"
  else
    warn "VS Code" "couldn't add the 'code' command to $PROFILES_SHOWN"
  fi
elif [ "$TERMINAL" = "JetBrains IDE" ]; then
  info "VS Code" "not installed (fine: you're using a JetBrains IDE)"
elif [ "$IS_WSL" -eq 1 ]; then
  info "VS Code" "'code' not found: open this folder from VS Code on Windows (WSL extension)"
elif [ "$OS" = Darwin ] && [ -d "$HOME/Downloads/Visual Studio Code.app" ]; then
  warn "VS Code" "is still in Downloads"
  hint "Drag Visual Studio Code from Downloads into Applications, then run the setup again"
elif [ "${CI:-}" = "true" ]; then
  info "VS Code" "not installed (fine on a CI runner)"
else
  warn "VS Code" "not installed"
  hint "Install it from code.visualstudio.com (step 1 of the guide), then run the setup again"
fi

# ---- The VS Code extensions that course notebooks need
CODE_CLI="$(PATH="$ORIG_PATH" command -v code)"
if [ -z "$CODE_CLI" ] && [ -n "$VSCODE_APP" ]; then CODE_CLI="$VSCODE_APP/Contents/Resources/app/bin/code"; fi
missing_extensions() {
  local installed e out=""
  installed="$("$CODE_CLI" --list-extensions 2>/dev/null)"
  for e in ms-python.python ms-toolsai.jupyter; do grep -qixF "$e" <<<"$installed" || out="$out $e"; done
  printf '%s' "${out# }"
}
if [ -n "$CODE_CLI" ] && [ "$TERMINAL" != "JetBrains IDE" ]; then
  ext="$(missing_extensions)"
  if [ -z "$ext" ]; then
    ok "Extensions" "Python and Jupyter are in VS Code"
  elif [ "$CHECK" -eq 1 ]; then
    warn "Extensions" "missing in VS Code: $ext"; hint "$RERUN"
  else
    say "installing VS Code's Python and Jupyter extensions"
    for e in $ext; do run_logged "$CODE_CLI" --install-extension "$e"; done
    if [ -z "$(missing_extensions)" ]; then
      done_ "Extensions" "Python and Jupyter installed in VS Code"
    else
      warn "Extensions" "couldn't be installed"
      hint "In VS Code, click the Extensions tab and install Python and Jupyter (both from Microsoft)"
    fi
  fi
fi

# ============================================================================= terminals
# The tools only help where a terminal finds them, so one line in the shell profile loads
# env.sh into every new one. VS Code reads the profile when it starts, so its notebooks
# and extensions find the tools too.
section "Terminals"

# Which installed tools does the student's own terminal lack, or have only in an old version?
UNSEEN=""
for t in "uv $UV_MIN" "node $NODE_VERSION" "claude 0"; do
  cmd="${t% *}"; min="${t#* }"
  have "$cmd" || continue   # not installed: already reported above
  v="$(version_in "$ORIG_PATH" "$cmd")"
  if [ -z "$v" ]; then UNSEEN="${UNSEEN:+$UNSEEN, }$cmd"
  elif older_than "$v" "$min" && ! older_than "$(version_in "$PATH" "$cmd")" "$min"; then UNSEEN="${UNSEEN:+$UNSEEN, }$cmd $min+"; fi
done
# An older Node.js of the student's own, which the course's would replace in every terminal
OWN_NODE="$(version_in "$(tr ':' '\n' <<<"$ORIG_PATH" | grep -vF "$AI_ENG/" | tr '\n' ':')" node)"
older_than "$OWN_NODE" "$NODE_VERSION" || OWN_NODE=""

if [ "$CHECK" -eq 1 ]; then
  if [ -z "$UNSEEN" ]; then
    ok "This terminal" "finds every installed tool"
  else
    warn "This terminal" "can't find: $UNSEEN"
    if in_profiles "$LOAD_MARK"; then hint "$RESTART"
    else hint "Run: source $ENV_SHOWN  (or run the setup again to load the tools into every new terminal)"; fi
  fi
elif [ "$AUTO_LOAD" -eq 0 ]; then
  if remove_from_profiles "$LOAD_MARK"; then done_ "New terminals" "no longer load the tools"
  else info "New terminals" "won't load the tools"; fi
elif in_profiles "$LOAD_MARK"; then
  ok "New terminals" "load the tools ($PROFILES_SHOWN)"
elif [ -z "$UNSEEN" ] && [ "$ACTIVE" -eq 0 ]; then
  ok "New terminals" "already find every tool, so your shell profile stays as it is"
elif [ -n "$OWN_NODE" ] &&
     ! ask_yn "You also have Node.js $OWN_NODE. Use the course's Node.js $NODE_VERSION in every new terminal instead? [Y/n]" y; then
  AUTO_LOAD=0
  info "New terminals" "won't load the tools, so they keep your Node.js $OWN_NODE"
elif add_to_profiles "$LOAD_MARK" "$LOAD_LINE"; then
  PROFILE_CHANGED=1
  done_ "New terminals" "will load the tools ($PROFILES_SHOWN)"
else
  AUTO_LOAD=0
  warn "New terminals" "won't load the tools: $PROFILES_SHOWN couldn't be changed"
fi

# ============================================================================= git and github
if [ "$TOOLS_ONLY" -eq 0 ]; then
  section "Git and GitHub"

  if ! have git; then
    info "Git identity" "not checked (needs Git)"
  else
    name="$(git config --global user.name 2>/dev/null || true)"
    email="$(git config --global user.email 2>/dev/null || true)"
    if [ -n "$name" ] && [ -n "$email" ]; then
      ok "Git identity" "$name"
    elif [ "$CHECK" -eq 1 ]; then
      fail "Git identity" "name or email not set"; hint "$RERUN"
    elif [ "$INTERACTIVE" -eq 0 ]; then
      warn "Git identity" "name or email not set (needs your answer)"; hint "Run the setup again in a terminal"
    else
      echo
      echo "  Git labels your work with a name and email."
      tries=0
      while [ -z "$name" ] && [ "$tries" -lt 5 ]; do name="$(ask_text "Your name (e.g. Ana Silva):")"; tries=$((tries + 1)); done
      echo "  Tip: GitHub can give you a private email for this, so your real one stays hidden."
      echo "  Find it at github.com/settings/emails (it ends in @users.noreply.github.com)."
      tries=0
      until case "$email" in *?@?*.?*) true ;; *) false ;; esac || [ "$tries" -ge 5 ]; do
        email="$(ask_text "Email for your work:")"; tries=$((tries + 1))
      done
      case "$email" in *?@?*.?*) email_ok=1 ;; *) email_ok=0 ;; esac
      if [ -n "$name" ] && [ "$email_ok" -eq 1 ] &&
         git config --global user.name "$name" && git config --global user.email "$email"; then
        done_ "Git identity" "set ($name)"
      else
        fail "Git identity" "name or email not set"; hint "Run the setup again and answer both questions"
      fi
    fi
    # Quietly match GitHub's default branch name, unless you've chosen one.
    if [ "$CHECK" -eq 0 ] && [ -z "$(git config --global init.defaultBranch 2>/dev/null)" ]; then
      git config --global init.defaultBranch main
    fi
  fi

  # ---- SSH key, registered on GitHub
  KEY="$HOME/.ssh/id_ed25519"
  ssh_github() { # where to connect -> sets SSH_STATE (ok|denied|hostkey|network|other) and SSH_DETAIL
    local out opts="-o ConnectTimeout=10"
    # A fixing run may ask for a passphrase and record GitHub's identity; a check can't.
    if [ "$CHECK" -eq 1 ] || [ "$INTERACTIVE" -eq 0 ]; then opts="$opts -o BatchMode=yes"; fi
    if [ "$CHECK" -eq 0 ]; then opts="$opts -o StrictHostKeyChecking=accept-new"; fi
    # shellcheck disable=SC2086
    out="$(ssh -T $opts "$@" 2>&1 </dev/null || true)"
    SSH_DETAIL=""
    case "$out" in
      *"successfully authenticated"*) SSH_STATE=ok; SSH_DETAIL="$(printf '%s' "$out" | sed -n 's/^Hi \([^!]*\)!.*/\1/p')" ;;
      *"Host key verification failed"*) SSH_STATE=hostkey ;;
      *"Permission denied"*) SSH_STATE=denied ;;
      *"timed out"*|*"refused"*|*"Could not resolve"*) SSH_STATE=network ;;
      *) SSH_STATE=other; SSH_DETAIL="$(printf '%s' "$out" | head -1)" ;;
    esac
  }
  # Some networks block SSH's usual port (22). GitHub also answers on 443, the port that
  # websites use. If only that one works, ~/.ssh/config makes it permanent.
  github_test() {
    local state detail config="$HOME/.ssh/config"
    ssh_github git@github.com
    case "$SSH_STATE" in network|other) ;; *) return 0 ;; esac
    state="$SSH_STATE"; detail="$SSH_DETAIL"
    ssh_github -p 443 git@ssh.github.com
    case "$SSH_STATE" in
      ok|denied|hostkey) ;;
      *) SSH_STATE="$state"; SSH_DETAIL="$detail"; return 0 ;;
    esac
    if [ "$CHECK" -eq 1 ] || grep -qsi '^[[:space:]]*Host[[:space:]].*github\.com' "$config"; then SSH_STATE=port22; return 0; fi
    printf '%s\n' "" "# AI Engineer setup: a network blocked port 22, so GitHub is reached on port 443" \
      "Host github.com" "  HostName ssh.github.com" "  Port 443" "  User git" >>"$config"
    chmod 600 "$config"
    done_ "SSH port" "this network blocks port 22, so GitHub now uses 443 (~/.ssh/config)"
  }

  if ! have ssh; then
    fail "GitHub SSH" "ssh not found"
  else
    # Test whatever key is already there first (e.g. an id_rsa from the step-by-step
    # guide), so a key that already works doesn't get a redundant new one beside it.
    if [ -f "$KEY" ] || ls "$HOME"/.ssh/id_*.pub >/dev/null 2>&1; then github_test; else SSH_STATE=nokey; fi
    # Make a key only when there's none, or GitHub turned the existing ones down.
    # A network problem says nothing about the keys, so it never triggers a new one.
    if [ "$CHECK" -eq 0 ] && [ ! -f "$KEY" ] && { [ "$SSH_STATE" = nokey ] || [ "$SSH_STATE" = denied ]; }; then
      mkdir -p "$HOME/.ssh" && chmod 700 "$HOME/.ssh"
      if ssh-keygen -t ed25519 -N "" -q -f "$KEY" -C "$(git config --global user.email 2>/dev/null || echo "$USER")" </dev/null; then
        done_ "SSH key" "created ~/.ssh/id_ed25519"
        github_test
      else
        fail "SSH key" "couldn't be created"
      fi
    fi
  fi

  if [ "$CHECK" -eq 0 ] && [ "${SSH_STATE:-}" = denied ] && [ "$INTERACTIVE" -eq 1 ] && [ -f "$KEY.pub" ]; then
    echo
    echo "  Now let GitHub know this computer is yours:"
    if copy_to_clipboard "$(cat "$KEY.pub")"; then
      echo "   1. Your computer's key has been copied."
    else
      echo "   1. Copy this whole line (your computer's key):"; echo; echo "      $(cat "$KEY.pub")"; echo
    fi
    echo "   2. In the GitHub page that opens (sign in first if asked):"
    echo "      Title: anything, e.g. 'My laptop'.  Key: paste.  Then click 'Add SSH key'."
    open_url "https://github.com/settings/ssh/new" || echo "      Open https://github.com/settings/ssh/new in your browser."
    for _ in 1 2 3; do
      printf '\n  Press Enter once you have added the key... '; read -r _ || break
      github_test
      [ "$SSH_STATE" = denied ] || break
      echo "  GitHub doesn't accept the key yet. Check it was saved, and wait a few seconds."
    done
    [ "$SSH_STATE" = ok ] && N_DONE=$((N_DONE + 1))
  fi

  case "${SSH_STATE:-}" in
    ok)      ok "GitHub SSH" "connected as $SSH_DETAIL" ;;
    nokey)   fail "GitHub SSH" "this computer has no SSH key yet"; hint "$RERUN" ;;
    hostkey) fail "GitHub SSH" "this computer hasn't connected to GitHub before"; hint "$RERUN" ;;
    denied)  fail "GitHub SSH" "GitHub doesn't know this computer's key yet"
             hint "If your key has a passphrase, test it with: ssh -T git@github.com"
             hint "$RERUN and follow the GitHub step" ;;
    port22)  fail "GitHub SSH" "this network blocks port 22, which SSH normally uses"
             if [ "$CHECK" -eq 1 ]; then hint "$RERUN"
             else hint "In your github.com entry in ~/.ssh/config, set: HostName ssh.github.com and Port 443"; fi ;;
    network) fail "GitHub SSH" "can't reach github.com (network or firewall)"
             hint "Try another network, such as your phone's hotspot, then run the setup again" ;;
    other)   warn "GitHub SSH" "couldn't be tested: ${SSH_DETAIL:-unknown error}" ;;
  esac
fi

# ============================================================================= summary
echo
if [ "$N_FAIL" -gt 0 ]; then
  SUMMARY="$N_FAIL problem(s) to fix, $N_WARN warning(s). Follow the -> hints above."
  COLOUR="$RED"
elif [ "$N_WARN" -gt 0 ]; then
  SUMMARY="Ready, with $N_WARN warning(s) worth a look."
  COLOUR="$YELLOW"
else
  SUMMARY="All good: your computer is ready for the course."
  COLOUR="$GREEN"
fi
printf '%s%s%s\n' "$COLOUR$BOLD" "$SUMMARY" "$RESET"
add ""; add "$SUMMARY"

if [ "$CHECK" -eq 0 ]; then
  echo
  if [ "$AUTO_LOAD" -eq 0 ] && [ -n "$UNSEEN" ]; then
    printf '%sNext:%s load the tools into this terminal with:  %ssource %s%s\n' "$BOLD" "$RESET" "$BOLD" "$ENV_SHOWN" "$RESET"
    echo "      Do the same in each new terminal you use for the course."
  elif [ -n "$UNSEEN" ] || [ "$PROFILE_CHANGED" -eq 1 ]; then
    printf '%sNext:%s %s.\n' "$BOLD" "$RESET" "$RESTART"
    echo "      From then on, every new terminal has the tools."
  fi
  echo "Check everything at any time:  bash $AI_ENG_SHOWN/setup.sh --check"
fi

SAVED=0; [ -d "$AI_ENG" ] && printf '%s' "$REPORT" >"$REPORT_FILE" 2>/dev/null && SAVED=1
if [ "$N_FAIL" -gt 0 ] || [ "$N_WARN" -gt 0 ]; then
  echo
  if [ "$COPY" -eq 1 ] && copy_to_clipboard "$REPORT"; then
    echo "Stuck? A report has been copied: paste it into the course help channel."
  elif [ "$SAVED" -eq 1 ]; then
    echo "Stuck? Share the report in $REPORT_FILE in the course help channel."
  fi
fi

[ "$N_FAIL" -eq 0 ]