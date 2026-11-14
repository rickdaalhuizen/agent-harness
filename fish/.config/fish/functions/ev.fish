function ev --description 'Run promptfoo evals: ev [group|failed] [provider], default cc-sonnet-medium. ev hooks runs the hook tests.'
    set -l group (test (count $argv) -ge 1; and echo $argv[1]; or echo '')
    set -l provider (test (count $argv) -ge 2; and echo $argv[2]; or echo sonnet-medium)
    set -l last ~/Code/Rick/agent-harness/claude-evals/.last-eval.json

    if test "$group" = hooks
        sh ~/Code/Rick/agent-harness/claude-evals/hooks/test.sh
        return
    end

    sh ~/Code/Rick/agent-harness/claude-evals/evals/providers.sh >/dev/null

    set -l args -c promptfooconfig.yaml --no-cache
    test $provider = all; or set -a args --filter-providers "^(cc-$provider|qa)\$"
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
    pushd ~/Code/Rick/agent-harness/claude-evals
    promptfoo eval $args
    popd
    cp $snap ~/.claude/settings.json
    rm -f $snap
end
