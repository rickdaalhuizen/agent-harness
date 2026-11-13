# Grafana in the lgtm container serves on port 3001.
function claude-usage --description 'Open the Claude Code token usage dashboard'
    docker start lgtm >/dev/null; and open http://localhost:3001/d/claude-code-tokens/claude-code-tokens
end
