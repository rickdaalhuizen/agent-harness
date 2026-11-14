function ev --description 'Run promptfoo evals: ev [group] [provider], default cc-sonnet-medium. ev hooks runs the hook tests.'
    set -l group (test (count $argv) -ge 1; and echo $argv[1]; or echo '')
    set -l provider (test (count $argv) -ge 2; and echo $argv[2]; or echo sonnet-medium)

    if test "$group" = hooks
        sh ~/Code/Rick/agent-harness/claude-evals/hooks/test.sh
        return
    end

    sh ~/Code/Rick/agent-harness/claude-evals/evals/providers.sh >/dev/null

    set -l args -c promptfooconfig.yaml --no-cache
    test $provider = all; or set -a args --filter-providers "^(cc-$provider|qa)\$"
    test -n "$group"; and set -a args --filter-pattern "^$group"

    # claude -p writes --model and --effort back into ~/.claude/settings.json, so put it back afterwards
    set -l snap (mktemp)
    cp -L ~/.claude/settings.json $snap
    pushd ~/Code/Rick/agent-harness/claude-evals
    promptfoo eval $args
    popd
    cp $snap ~/.claude/settings.json
    rm -f $snap
end
