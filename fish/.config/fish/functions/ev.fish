function ev --description 'Run promptfoo evals: ev [group] [provider], default cc-sonnet-medium'
    set -l group (test (count $argv) -ge 1; and echo $argv[1]; or echo '')
    set -l provider (test (count $argv) -ge 2; and echo $argv[2]; or echo sonnet-medium)

    set -l args -c promptfooconfig.yaml --no-cache
    test $provider = all; or set -a args --filter-providers "^(cc-$provider|qa)\$"
    test -n "$group"; and set -a args --filter-pattern "^$group"

    pushd ~/Code/Rick/agent-harness/claude-evals
    promptfoo eval $args
    popd
end
