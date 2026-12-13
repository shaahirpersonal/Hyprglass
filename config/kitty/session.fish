# Loaded by Kitty only. Keep normal Fish sessions and system utilities intact.
starship init fish | source
zoxide init fish | source
set -gx BAT_THEME ansi

alias ls 'eza --icons=auto --group-directories-first'
alias ll 'eza --icons=auto --group-directories-first --long --git'
alias la 'eza --icons=auto --group-directories-first --long --git --all'
alias tree 'eza --icons=auto --tree'
alias lt 'eza --icons=auto --tree --level=2'

function fastfetch --wraps fastfetch
    set -l base "$HOME/.config/kitty/fastfetch"
    set -l logo --logo-type none
    if isatty stdout; and test "$COLUMNS" -ge 64; and test -d "$base/images"
        set -l images
        for image in "$base"/images/*
            if test -f "$image"; and string match -riq '\.(png|jpe?g|webp)$' -- "$image"
                set -a images "$image"
            end
        end
        if test (count $images) -gt 0
            set logo --kitty (random choice $images) --logo-height 9 --logo-padding-right 2
        end
    end
    command fastfetch --key-width 12 --config "$base/config.jsonc" $logo $argv
end

function fish_greeting
    fastfetch
end
