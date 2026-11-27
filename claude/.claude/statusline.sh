#!/usr/bin/env bash
# Claude cancels a run when a newer update arrives, so a slow script shows a blank line.
# Everything numeric happens in the single jq call; no other subprocesses. Missing values are -1 or "-".
IFS=$'\t' read -r model effort used_k total_k ctx_pct five_pct five_secs week_pct age_h < <(
  jq -r '[
    ((.model.display_name // "-") | ascii_downcase | sub("^claude "; "")),
    (.effort.level // "normal"),
    ((.context_window.total_input_tokens // 0) / 1000 | round),
    ((.context_window.context_window_size // 200000) / 1000 | round),
    ((.context_window.used_percentage // 0) | round),
    (.rate_limits.five_hour.used_percentage // -1 | round),
    (if .rate_limits.five_hour.resets_at then (.rate_limits.five_hour.resets_at - now | floor | if . < 0 then 0 else . end) else -1 end),
    (.rate_limits.seven_day.used_percentage // -1 | round),
    ((.cost.total_duration_ms // 0) / 3600000 | floor)
  ] | @tsv'
)

reset=$'\033[0m'
red=$'\033[31m'; yellow=$'\033[33m'; green=$'\033[32m'; gray=$'\033[90m'

[ "$model" = "-" ] && model=""

filled=$(( (ctx_pct * 8 + 50) / 100 ))
[ "$filled" -gt 8 ] && filled=8
full="" empty=""
for i in 1 2 3 4 5 6 7 8; do
  if [ "$i" -le "$filled" ]; then full+="█"; else empty+="░"; fi
done

# Absolute tokens, not a percentage of the window: a long session costs the same per turn on any window size.
if [ "$used_k" -ge 150 ]; then ctx_color=$red
elif [ "$used_k" -ge 100 ]; then ctx_color=$yellow
else ctx_color=$green; fi

sep=" │ "
line="${model} ${effort}${sep}${ctx_color}${full}${gray}${empty}${reset} ${used_k}k / ${total_k}k"

if [ "$age_h" -ge 8 ]; then line+="${sep}${red}${age_h}h session${reset}"
elif [ "$age_h" -ge 4 ]; then line+="${sep}${yellow}${age_h}h session${reset}"; fi

if [ "$five_pct" -ge 0 ] && [ "$five_secs" -ge 0 ]; then
  [ "$five_pct" -gt 100 ] && five_pct=100
  if [ "$five_pct" -ge 85 ] || [ "$five_secs" -le 1200 ]; then color=$red
  elif [ "$five_pct" -ge 60 ] || [ "$five_secs" -le 2700 ]; then color=$yellow
  else color=$green; fi
  printf -v remaining '%dh %02dm' $(( five_secs / 3600 )) $(( (five_secs % 3600) / 60 ))
  line+="${sep}${color}● ${five_pct}% · ${remaining}${reset}"
fi

if [ "$week_pct" -ge 0 ]; then
  if [ "$week_pct" -ge 95 ]; then color=$red
  elif [ "$week_pct" -ge 80 ]; then color=$yellow
  else color=$green; fi
  line+="${sep}${color}● wk ${week_pct}%${reset}"
fi

working=0 waiting=0
for lane in "$HOME"/.claude/lanes/*; do
  [ -f "$lane" ] || continue
  IFS=$'\t' read -r state _ < "$lane"
  case $state in
    working) working=$((working + 1)) ;;
    waiting) waiting=$((waiting + 1)) ;;
  esac
done
if [ $((working + waiting)) -gt 1 ]; then
  [ "$waiting" -gt 0 ] && color=$yellow || color=$gray
  line+="${sep}${color}${working} working · ${waiting} waiting${reset}"
fi

printf '%s\n' "$line"
