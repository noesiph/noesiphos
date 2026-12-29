function fish_prompt
    set -l last $status
    set_color brblack
    printf '┌ '
    set_color white
    printf '%s' (prompt_pwd)
    set -l branch (git branch --show-current 2>/dev/null)
    if test -n "$branch"
        set_color brblack
        printf '  %s' $branch
    end
    if test $last -ne 0
        set_color red
        printf '  [%d]' $last
    end
    printf '\n'
    set_color brblack
    printf '└ '
    set_color brwhite
    printf '▪ '
    set_color normal
end

function fish_right_prompt
    set_color brblack
    date +%H:%M
    set_color normal
end
