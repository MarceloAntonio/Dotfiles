typeset -U path
path=(
  $HOME/.local/bin
  $HOME/.cargo/bin
  $path
  $HOME/.spicetify
)

HISTFILE=~/.zsh_history
HISTSIZE=50000
SAVEHIST=50000

setopt HIST_IGNORE_ALL_DUPS
setopt HIST_FIND_NO_DUPS
setopt HIST_IGNORE_SPACE
setopt HIST_SAVE_NO_DUPS
setopt SHARE_HISTORY
autoload -Uz compinit && compinit

setopt MENU_COMPLETE
setopt AUTO_LIST
setopt COMPLETE_IN_WORD
setopt ALWAYS_TO_END

zstyle ':completion:*' menu select
zstyle ':completion:*' matcher-list 'm:{a-z}={A-Z}'
zstyle ':completion:*' list-colors "${(s.:.)LS_COLORS}"
zstyle ':completion:*:descriptions' format '%F{cyan}── %d%f'
zstyle ':completion:*' group-name ''
zstyle ':completion:*' use-cache on
zstyle ':completion:*' cache-path "${XDG_CACHE_HOME:-$HOME/.cache}/zsh"
setopt AUTO_CD
setopt NO_BEEP
setopt EXTENDED_GLOB
bindkey '^[[3~' delete-char
bindkey '^[[H'  beginning-of-line
bindkey '^[[F'  end-of-line
source /usr/share/zsh/plugins/zsh-autosuggestions/zsh-autosuggestions.zsh
source /usr/share/zsh/plugins/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh

if [[ -f /usr/share/zsh/plugins/zsh-history-substring-search/zsh-history-substring-search.zsh ]]; then
  source /usr/share/zsh/plugins/zsh-history-substring-search/zsh-history-substring-search.zsh
  bindkey '^[[A' history-substring-search-up
  bindkey '^[[B' history-substring-search-down
fi

if [[ -f /usr/share/zsh/plugins/you-should-use/you-should-use.plugin.zsh ]]; then
  source /usr/share/zsh/plugins/you-should-use/you-should-use.plugin.zsh
fi

ZSH_AUTOSUGGEST_HIGHLIGHT_STYLE='fg=#555555'
ZSH_AUTOSUGGEST_STRATEGY=(history completion)
bindkey '^ ' autosuggest-accept
bindkey '^[^M' autosuggest-accept
if command -v eza &>/dev/null; then
  alias ls='eza --icons --group-directories-first'
else
  alias ls='ls --color=auto'
fi

if command -v bat &>/dev/null; then
  alias cat='bat'
fi
alias reload='source ~/.zshrc && echo "zshrc recarregado ✓"'
command -v codium &>/dev/null && alias code='codium'
alias vim='nvim'
# Logo escolhido no Win+W (logo.source do config). GIF: o kitty anima e o
# fastfetch só escreve o texto ao lado. Com argumentos roda o fastfetch normal.
fastfetch() {
  local src=$(grep -oPm1 '"source"\s*:\s*"\K[^"]+' ~/.config/fastfetch/config.jsonc)
  src=${src/#\~/$HOME}
  # "random", "adaptive" e "theme" (opções do Win+W) viram um arquivo da pasta de ícones
  local icons=~/.config/fastfetch/icons special=
  case $src in
    random)
      special=1; local all=($icons/*(N)); src=${all[RANDOM % $#all + 1]} ;;
    adaptive)
      special=1; local cache=~/.cache/fastfetch-adaptive wall=~/.config/hypr/.current_wallpaper
      # recalcula só quando o wallpaper ou a pasta de ícones mudar
      if [[ ! -s $cache || $wall -nt $cache || $icons -nt $cache || ! -f $(<$cache) ]]; then
        python3 ~/.config/quickshell/control-center/fastfetch_adaptive.py >/dev/null 2>&1
      fi
      [[ -s $cache ]] && src=$(<$cache) ;;
    theme)
      # sprite ligado ao tema do kitty em uso (linha "# fastfetch: arquivo.gif" no tema);
      # tema sem sprite ligado (Catppuccin, Adaptativo...) cai no aleatório
      special=1; local linked=$(grep -oPm1 '^#\s*fastfetch:\s*\K\S+' ~/.config/kitty/current-theme.conf 2>/dev/null)
      if [[ -n $linked && -f $icons/$linked ]]; then src=$icons/$linked
      else local all=($icons/*(N)); src=${all[RANDOM % $#all + 1]}; fi ;;
  esac
  if [[ $TERM == xterm-kitty && $# -eq 0 && $src == *.gif && -f $src && -t 0 && -t 1 ]]; then
    # largura em colunas pela proporção da GIF; 44 = 22 linhas x 2 (célula do kitty ~2x mais alta que larga)
    local wh=(${(s: x :)$(file -b "$src" | grep -oPm1 '[0-9]+ x [0-9]+')})
    local cols=$(( 44 * wh[1] / wh[2] )); (( cols > 44 )) && cols=44; (( cols < 10 )) && cols=10
    # abre espaço abaixo do prompt (rola se estiver no fim) e volta
    printf '\n%.0s' {1..22}; printf '\e[22A'
    # pergunta ao terminal em que linha o cursor está
    local pos; printf '\e[6n'; read -rs -d R pos
    local row=${${pos#*\[}%%;*}
    kitten icat --place ${cols}x22@1x$((row - 1)) "$src"
    printf '\e[%d;1H' $row
    command fastfetch --logo-type data-raw --logo "$(printf '%*s' $((cols + 2)) '')"
  elif [[ -n $special ]]; then
    # o config guarda "random"/"adaptive"/"theme", que não é um arquivo: passa o logo direto
    [[ $TERM == xterm-kitty && $# -eq 0 && -f $src ]] || src=auto
    command fastfetch --logo "$src" "$@"
  else
    command fastfetch "$@"
  fi
}
alias ff='fastfetch'
[[ $- == *i* ]] && fastfetch

eval "$(starship init zsh)"
