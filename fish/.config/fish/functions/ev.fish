function ev --description 'Run promptfoo evals: ev [group|failed] [provider], default cc-sonnet-medium. ev hooks runs the hook tests.'
    set -l group (test (count $argv) -ge 1; and echo $argv[1]; or echo '')
    set -l provider (test (count $argv) -ge 2; and echo $argv[2]; or echo sonnet-medium)
    set -l dir ~/Code/Rick/agent-harness/evals
    set -l last $dir/.last-eval.json
    set -l config promptfooconfig.mjs

    if test "$group" = hooks
        sh $dir/hooks.test.sh
        return
    end

    if test "$group" = controls
        set config controls.mjs
        set last $dir/.last-controls.json
        set group ''
        set provider all
    end

    set -l args -c $config --no-cache
    # pr-exec, edit-exec and cc-sonnet-medium-noskill are pinned providers that tests reference by label;
    # promptfoo validates every test's provider refs against the filtered set, so they must stay in it
    test $provider = all; or set -a args --filter-providers "^(cc-$provider|qa|pr-exec|edit-exec|cc-sonnet-medium-noskill)\$"
    if test "$group" = failed
        test -f $last; or begin
            echo "no previous run in $last"
            return 1
        end
        set -l prev (mktemp)
        cp $last $prev
        set -a args --filter-failing $prev
    else if test -n "$group"
        set -a args --filter-pattern "^$group"
    end
    set -a args -o $last

    # claude -p writes --model and --effort back into ~/.claude/settings.json, so put it back afterwards
    set -l snap (mktemp)
    cp -L ~/.claude/settings.json $snap
    pushd $dir
    promptfoo eval $args
    popd
    cp $snap ~/.claude/settings.json
    rm -f $snap
end
