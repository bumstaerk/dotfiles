# Omarchy environment (OMARCHY_PATH + PATH), needed even for non-interactive shells
[[ -r /usr/share/omarchy/default/bash/env-bootstrap ]] && source /usr/share/omarchy/default/bash/env-bootstrap

# If not running interactively, don't do anything else (leave this above the rc source)
[[ $- != *i* ]] && return

# All the default Omarchy aliases and functions
# (don't mess with these directly, just overwrite them here!)
source "$OMARCHY_PATH/default/bash/rc"

# Add your own exports, aliases, and functions here.
#
# Make an alias for invoking commands you use constantly
# alias p='python'

# pnpm
export PNPM_HOME='/home/bumstaerk/.local/share/pnpm'
case ":$PATH:" in
  *":$PNPM_HOME/bin:"*) ;;
  *) export PATH="$PNPM_HOME/bin:$PATH" ;;
esac
# pnpm end

# asdf: shims go right after mise's (mise keeps Node) and before /usr/bin,
# so asdf's python/go/ruby win over the system ones.
asdf_shims="${ASDF_DATA_DIR:-$HOME/.asdf}/shims"
mise_shims="$HOME/.local/share/mise/shims"
case ":$PATH:" in
  *":$asdf_shims:"*) ;;
  *":$mise_shims:"*) PATH="${PATH/"$mise_shims"/"$mise_shims:$asdf_shims"}" ;;
  *) PATH="$asdf_shims:$PATH" ;;
esac
export PATH
unset asdf_shims mise_shims
command -v asdf >/dev/null && . <(asdf completion bash)
# asdf end

# direnv: load per-project env vars from .envrc (allow each one with `direnv allow`)
command -v direnv >/dev/null && eval "$(direnv hook bash)"
# direnv end

# atuin: searchable shell history on Ctrl+R (the up arrow keeps its normal behaviour).
# Needs bash-preexec, sourced right before atuin.
if command -v atuin >/dev/null && [[ -f /usr/share/bash-preexec/bash-preexec.sh ]]; then
  source /usr/share/bash-preexec/bash-preexec.sh
  eval "$(atuin init bash --disable-up-arrow)"
fi
# atuin end
