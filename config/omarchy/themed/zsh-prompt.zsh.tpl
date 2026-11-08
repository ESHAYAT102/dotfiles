autoload -Uz colors && colors
setopt prompt_subst

ZSH_THEME_GIT_PROMPT_PREFIX="%F{{{ blue }}}git:(%F{{{ accent }}}"
ZSH_THEME_GIT_PROMPT_SUFFIX="%F{{{ blue }}})%f "
ZSH_THEME_GIT_PROMPT_DIRTY="%F{{{ red }}} ✗%f"
ZSH_THEME_GIT_PROMPT_CLEAN="%F{{{ green }}} ✓%f"

PROMPT='%F{{{ accent }}}%n%f %F{{{ blue }}}%~%f $(git_prompt_info)%F{{{ green }}}❯%f '

# Catppuccin Mocha colors for zsh-syntax-highlighting.
ZSH_HIGHLIGHT_STYLES[default]='fg={{ foreground }}'
ZSH_HIGHLIGHT_STYLES[unknown-token]='fg={{ red }}'
ZSH_HIGHLIGHT_STYLES[reserved-word]='fg={{ accent }}'
ZSH_HIGHLIGHT_STYLES[alias]='fg={{ green }}'
ZSH_HIGHLIGHT_STYLES[suffix-alias]='fg={{ green }}'
ZSH_HIGHLIGHT_STYLES[global-alias]='fg={{ green }}'
ZSH_HIGHLIGHT_STYLES[builtin]='fg={{ green }}'
ZSH_HIGHLIGHT_STYLES[function]='fg={{ green }}'
ZSH_HIGHLIGHT_STYLES[command]='fg={{ green }}'
ZSH_HIGHLIGHT_STYLES[hashed-command]='fg={{ green }}'
ZSH_HIGHLIGHT_STYLES[precommand]='fg={{ green }}'
ZSH_HIGHLIGHT_STYLES[commandseparator]='fg={{ magenta }}'
ZSH_HIGHLIGHT_STYLES[path]='fg={{ yellow }},underline'
ZSH_HIGHLIGHT_STYLES[path_pathseparator]='fg={{ orange }}'
ZSH_HIGHLIGHT_STYLES[globbing]='fg={{ magenta }}'
ZSH_HIGHLIGHT_STYLES[history-expansion]='fg={{ accent }}'
ZSH_HIGHLIGHT_STYLES[single-hyphen-option]='fg={{ yellow }}'
ZSH_HIGHLIGHT_STYLES[double-hyphen-option]='fg={{ yellow }}'
ZSH_HIGHLIGHT_STYLES[back-quoted-argument]='fg={{ magenta }}'
ZSH_HIGHLIGHT_STYLES[single-quoted-argument]='fg={{ green }}'
ZSH_HIGHLIGHT_STYLES[double-quoted-argument]='fg={{ green }}'
ZSH_HIGHLIGHT_STYLES[dollar-quoted-argument]='fg={{ green }}'
ZSH_HIGHLIGHT_STYLES[dollar-double-quoted-argument]='fg={{ magenta }}'
ZSH_HIGHLIGHT_STYLES[assign]='fg={{ cyan }}'
ZSH_HIGHLIGHT_STYLES[redirection]='fg={{ magenta }}'
ZSH_HIGHLIGHT_STYLES[comment]='fg={{ muted }},italic'


ZSH_AUTOSUGGEST_HIGHLIGHT_STYLE="fg={{ muted }}"
