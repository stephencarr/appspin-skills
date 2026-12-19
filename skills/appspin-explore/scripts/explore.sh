#!/usr/bin/env bash
# Run appspin-explore unattended, or schedule it, as the explore skill's "On a schedule" says.
#   explore.sh install    one daily schedule from delivery.json's `explore` key, replacing any earlier one:
#                         systemd user units on Linux, a launchd agent on macOS
#   explore.sh uninstall  removes the schedule
#   explore.sh run        one run, from a worktree of the key's checkout; its evidence is kept in
#                         .explore/<date>T<time>-<environment>.<id>/ for eight weeks
# Written for bash 3.2 and BSD tools, so it runs on macOS as it is.

set -euo pipefail
SELF=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/$(basename "${BASH_SOURCE[0]}")

die() {
  echo "explore: $1" >&2
  exit "${2:-1}"
}

ROOT=$(git rev-parse --show-toplevel 2> /dev/null) || die "run it from the clone the runs should use" 2
NAME=$(basename "$ROOT")-explore
DELIVERY=$ROOT/.config/appspin/delivery.json
# mise's shims outlive an upgrade; the rest are where Linux and macOS keep tools.
DIRS=$HOME/.local/share/mise/shims:$HOME/.local/bin:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin

key() {
  jq -r "$1 // empty" "$DELIVERY"
}

settings() {
  [ -f "$DELIVERY" ] || die "no $DELIVERY" 2
  ENV=$(key .explore.environment)
  ENV=${ENV:-production}
  TIME=$(key .explore.time)
  TIME=${TIME:-10:00}
  # A run takes the limit its timer was installed with, which systemd's own limit also holds.
  LIMIT=${EXPLORE_LIMIT:-$(key .explore.limit)}
  LIMIT=${LIMIT:-90}
  case $LIMIT in '' | 0* | *[!0-9]*) die "explore.limit '$LIMIT' is not a number of minutes" 2 ;; esac
  CHECKOUT=$(key .explore.checkout)
  CHECKOUT=${CHECKOUT:-origin/main}
  ORIGIN=$(jq -r --arg e "$ENV" '.environments[$e].origin // empty' "$DELIVERY")
  mkdir -p "$ROOT/.explore"
  [ -e "$ROOT/.explore/.gitignore" ] || echo '*' > "$ROOT/.explore/.gitignore"
}

# The UTC time today in local time, for launchd and for the operator.
local_time() {
  if date -d @0 > /dev/null 2>&1; then
    date -d "$(date -u +%F) $TIME UTC" +%H:%M
  else
    date -r "$(date -u -j -f '%Y-%m-%d %H:%M' "$(date -u +%F) $TIME" +%s)" +%H:%M
  fi
}

install() {
  local t at node
  # A version manager such as nvm keeps Node in a folder of its own; pwd -P follows fnm's per-shell link.
  PATH=$DIRS command -v node > /dev/null || { node=$(command -v node) && DIRS=$DIRS:$(cd "$(dirname "$node")" && pwd -P); }
  for t in claude node npm npx git gh jq curl; do
    PATH=$DIRS command -v "$t" > /dev/null || die "$t is not on the timer's PATH, $DIRS; nothing installed"
  done
  [ -n "$ORIGIN" ] || die "no environment '$ENV' in delivery.json; nothing installed" 2
  [ -f "$ROOT/$(key .explore.mcp)" ] || die "no file at explore.mcp, '$(key .explore.mcp)'; nothing installed" 2
  case $TIME in [01][0-9]:[0-5][0-9] | 2[0-3]:[0-5][0-9]) ;; *) die "explore.time '$TIME' is not HH:MM in UTC; nothing installed" 2 ;; esac
  at=$(local_time)
  case $(uname -s) in
    Linux)
      local units=$HOME/.config/systemd/user
      mkdir -p "$units"
      cat > "$units/$NAME.service" << EOF
[Unit]
Description=appspin-explore against $(basename "$ROOT")'s $ENV

[Service]
Type=oneshot
WorkingDirectory=$ROOT
TimeoutStartSec=$((LIMIT + 30))min
Environment=PATH=$DIRS
Environment=EXPLORE_LIMIT=$LIMIT
ExecStart=/bin/bash "$SELF" run
EOF
      cat > "$units/$NAME.timer" << EOF
[Unit]
Description=appspin-explore of $(basename "$ROOT")'s $ENV, daily at $TIME UTC ($at local)

[Timer]
OnCalendar=*-*-* $TIME:00 UTC
Persistent=true

[Install]
WantedBy=timers.target
EOF
      systemctl --user daemon-reload
      systemctl --user enable --now "$NAME.timer"
      systemctl --user list-timers "$NAME.timer"
      [ "$(loginctl show-user "$USER" -p Linger --value 2> /dev/null)" = yes ] \
        || echo "explore: lingering is off, so the timer fires only while $USER is logged in; loginctl enable-linger turns it on"
      ;;
    Darwin)
      local plist=$HOME/Library/LaunchAgents/$NAME.plist
      mkdir -p "$(dirname "$plist")"
      # launchd reads local time, so a change of clocks moves the run an hour until the next install.
      cat > "$plist" << EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key><string>$NAME</string>
  <key>WorkingDirectory</key><string>$ROOT</string>
  <key>ProgramArguments</key>
  <array><string>/bin/bash</string><string>$SELF</string><string>run</string></array>
  <key>EnvironmentVariables</key><dict><key>PATH</key><string>$DIRS</string><key>EXPLORE_LIMIT</key><string>$LIMIT</string></dict>
  <key>StartCalendarInterval</key><dict><key>Hour</key><integer>$((10#${at%:*}))</integer><key>Minute</key><integer>$((10#${at#*:}))</integer></dict>
  <key>StandardOutPath</key><string>$ROOT/.explore/launchd.log</string>
  <key>StandardErrorPath</key><string>$ROOT/.explore/launchd.log</string>
</dict>
</plist>
EOF
      launchctl bootout "gui/$(id -u)/$NAME" 2> /dev/null || true
      # bootout returns before the job is gone, and bootstrap refuses a label still loaded.
      for _ in 1 2 3 4 5 6 7 8 9 10; do
        launchctl print "gui/$(id -u)/$NAME" > /dev/null 2>&1 || break
        sleep 1
      done
      ! launchctl print "gui/$(id -u)/$NAME" > /dev/null 2>&1 || die "the earlier schedule is still loaded; run install again"
      launchctl bootstrap "gui/$(id -u)" "$plist"
      echo "explore: launchctl print gui/$(id -u)/$NAME shows the schedule"
      ;;
    *) die "no scheduler for $(uname -s); nothing installed" ;;
  esac
  echo "explore: installed $NAME, daily at $TIME UTC ($at local)"
}

uninstall() {
  case $(uname -s) in
    Linux)
      [ -e "$HOME/.config/systemd/user/$NAME.timer" ] || [ -e "$HOME/.config/systemd/user/$NAME.service" ] || die "no schedule $NAME to remove; run it from the clone that installed it"
      systemctl --user disable --now "$NAME.timer" 2> /dev/null || true
      rm -f "$HOME/.config/systemd/user/$NAME.service" "$HOME/.config/systemd/user/$NAME.timer"
      systemctl --user daemon-reload
      ;;
    Darwin)
      [ -e "$HOME/Library/LaunchAgents/$NAME.plist" ] || die "no schedule $NAME to remove; run it from the clone that installed it"
      launchctl bootout "gui/$(id -u)/$NAME" 2> /dev/null || true
      rm -f "$HOME/Library/LaunchAgents/$NAME.plist"
      ;;
    *) die "no scheduler for $(uname -s)" ;;
  esac
  echo "explore: schedule removed"
}

# Every way a finished run can still have failed, one line each; nothing printed means it passed.
failures() {
  local log=$1 report=$2
  jq -r 'select(.type == "system" and .subtype == "init") | .mcp_servers[] | select(.status != "connected") | "server \(.name) is \(.status)"' "$log"
  grep -q '"type":"system".*"subtype":"init"' "$log" || echo "no init line"
  grep -q '"type":"result"' "$log" || echo "no result line"
  jq -r 'select(.type == "result") | .result // "" | match("(?mi)^[ \t>#*_`-]*incomplete[*_`]*:[^\n]*") | "run says \(.string)"' "$log"
  jq -r 'select(.type == "result") |
    (select(.subtype != "success" or .is_error) | "result is \(.subtype)\(if .is_error then ", an error" else "" end)"),
    (.permission_denials[]? | "permission denied: \(.tool_name)")' "$log"
  if [ -s "$report" ]; then
    awk 'NF { if (tolower($0) ~ /^[ \t>#*_`-]*blocked[*_`]*:/) print "report says " $0; exit }' "$report"
  else
    echo "no new report"
  fi
}

fail() {
  [ -z "${log:-}" ] || gh issue comment "$log" --body "Scheduled explore run failed; evidence in \`.explore/$(basename "$out")\` on the machine it ran on:

\`\`\`
$1
$(tail -20 "$out/stderr.txt" 2> /dev/null)
\`\`\`" > /dev/null || true
  die "$1; evidence in $out"
}

errors() {
  local token answer account n worker
  worker=$(key '.environments.production.worker')
  token=$(cat "$HOME/.appspin/cloudflare-observability" 2> /dev/null) || {
    echo "no token in ~/.appspin/cloudflare-observability"
    return 1
  }
  cf() {
    answer=$(printf 'header = "Authorization: Bearer %s"\n' "$token" | curl -sS --max-time 60 -K - "https://api.cloudflare.com/client/v4/$1" 2>&1)
    jq -e .success <<< "$answer" > /dev/null 2>&1 || {
      jq -er '.errors[0].message | select(length > 0)' <<< "$answer" 2> /dev/null || echo "$answer" | head -c 300
      return 1
    }
  }
  cf accounts || return 1
  n=$(jq '.result | length' <<< "$answer")
  [ "$n" = 1 ] || {
    echo "the token reaches $n accounts, not one"
    return 1
  }
  account=$(jq -r '.result[0].id' <<< "$answer")
  cf "accounts/$account/workers/observability/issues?service=$worker&orderBy=lastObserved&order=desc&perPage=100" || return 1
  # The API's times are numbers in a unit its docs do not state; anything else fails the read.
  jq --argjson s "$1" '
    def ms: (. // 0 | tonumber) as $t | if $t < 1e11 then $t * 1000 else $t end;
    {cut: ((.result_info.total_count // 0) > (.result | length) and (.result[-1].lastObserved | ms) > $s),
     errors: [.result[] | select((.lastObserved | ms) > $s)
       | if (.firstObserved | ms) > $s then .kind = "new" elif .status == "active" and (.statusUpdated | ms) > $s then .kind = "returned" else empty end
       | {title, count, kind}]}' <<< "$answer" 2>&1 > .explore/production-errors.json
}

run() {
  local ref fetch sha store account signin last pid watchdog status=0 problems nl=$'\n' since now='' found='' reason
  local allowed=('Skill(appspin-explore)' 'Write(.explore/**)' 'Edit(.explore/**)' 'Grep(./**)' 'Glob(./**)'
    'Bash(gh issue view:*)') denied=(AskUserQuestion) servers s
  [ -n "$ORIGIN" ] || die "no environment '$ENV' in delivery.json" 2
  local cache=${XDG_CACHE_HOME:-$HOME/.cache}/$NAME
  mkdir -p "$cache"
  # A worktree an hour older than the run's limit is one a killed or hung run left.
  find "$cache" -mindepth 1 -maxdepth 1 -mmin +$((LIMIT + 60)) -exec rm -rf {} +
  git -C "$ROOT" worktree prune
  # Global: the EXIT trap and fail read both after run returns.
  wt=$(mktemp -d "$cache/$(date +%Y-%m-%dT%H%M)-$ENV.XXXXXX")
  out=$ROOT/.explore/$(basename "$wt")
  mkdir -p "$out"
  trap 'set +e
    kill $(jobs -p) 2> /dev/null
    wait
    rm -f "$wt/.explore/last-report.md"
    [ -d "$wt/.explore" ] && cp -R "$wt/.explore/." "$out/"
    rm -rf "$wt"
    git -C "$ROOT" worktree prune' EXIT

  cd "$ROOT"
  # The run may rewrite the explore log item and no other.
  log=$(gh issue list --state open --search '"explore log" in:title' --json number,title -q '.[] | select(.title == "explore log") | .number' | head -1) || die "fetching the run's memory failed; nothing explored"
  [ -z "$log" ] || allowed+=("Bash(gh issue edit $log --body-file .explore/log-new.md)")
  ref=$CHECKOUT
  fetch=(--tags origin)
  case $ref in */\*) fetch=(--prune origin "+refs/tags/${ref%/\*}/*:refs/tags/${ref%/\*}/*") ;; esac
  git fetch --quiet "${fetch[@]}" 2>> "$out/stderr.txt" || fail "git fetch failed; nothing explored"
  # A checkout ending in /* is the last tag under that prefix by name; deploy tags carry their UTC time.
  case $ref in */\*) ref=$(git for-each-ref --sort=-refname --count=1 --format='%(refname)' "refs/tags/${ref%/\*}") ;; esac
  [ -n "$ref" ] || fail "no tag matches explore.checkout '$CHECKOUT'; nothing explored"
  git worktree add --quiet --detach "$wt" "$ref" 2>> "$out/stderr.txt" || fail "checking out $ref failed; nothing explored"
  cd "$wt"
  sha=$(git rev-parse HEAD)
  mkdir -p .explore
  echo '*' > .explore/.gitignore

  [ ! -f package.json ] || npm ci --loglevel=error --no-audit --no-fund > /dev/null 2>> "$out/stderr.txt" || fail "npm ci failed; nothing explored"
  account=$(key .explore.account)
  if [ -n "$account" ]; then
    store=$(key .accounts.store)
    store=${store:-.config/appspin/accounts.json}
    signin=$(key .accounts.signIn)
    [ -n "$signin" ] || fail "explore.account is set but accounts.signIn is not; nothing explored"
    mkdir -p "$(dirname "$store")"
    ln -s "$ROOT/$store" "$store"
    bash -c "$signin"' --origin "$1" --as "$2"' _ "$ORIGIN" "$account" || fail "sign-in to $ORIGIN failed; nothing explored"
    # Only the sign-in reads the account store; the explorer never needs it.
    rm "$store"
  fi

  # The project's servers for this environment, on Google Chrome where the named browser is absent.
  # shellcheck disable=SC2016 # the script is JavaScript
  node -e '
    const fs = require("fs");
    const [file, env] = process.argv.slice(1);
    const c = JSON.parse(fs.readFileSync(file, "utf8").replaceAll("{environment}", env));
    for (const s of Object.values(c.mcpServers)) {
      const x = (s.args ?? []).indexOf("--executable-path");
      if (x !== -1 && !fs.existsSync(s.args[x + 1])) s.args.splice(x, 2);
    }
    console.log(JSON.stringify(c));
  ' "$ROOT/$(key .explore.mcp)" "$ENV" > .explore/mcp.json || fail "reading explore.mcp failed; nothing explored"
  servers=$(jq -r '.mcpServers | keys[]' .explore/mcp.json)
  for s in $servers; do
    allowed+=("mcp__$s")
    denied+=("mcp__${s}__browser_run_code_unsafe" "mcp__${s}__browser_file_upload" "mcp__${s}__browser_drop")
  done

  # Inside the worktree, since a read outside it would be denied.
  last=$(find "$ROOT/.explore" -mindepth 2 -maxdepth 2 -path "$ROOT/.explore/20??-??-??T????-$ENV.*/report.md" -not -path "$out/*" | sort | tail -1)
  [ -z "$last" ] || cp "$last" .explore/last-report.md
  {
    { [ -z "$log" ] || gh issue view "$log" --json body -q '"# Log\n\n" + .body'; } \
      && echo && echo '# Open findings' \
      && gh issue list --state open --limit 200 --json number,title,body -q '.[] | select(.body | test("(?m)^Found by: explore")) | "\n## #\(.number) \(.title)\n\n\(.body)"' \
      && echo && echo '# Non-problems' \
      && gh issue list --state closed --limit 200 --search 'reason:"not planned"' --json number,title,body -q '.[] | select(.body | test("(?m)^Key:")) | "\n## #\(.number) \(.title)\n\n\(.body)"'
  } > .explore/memory-snapshot.md || fail "fetching the run's memory failed; nothing explored"
  if [ "$(key .roles.deploy)" = cloudflare ]; then
    since=$(cat "$ROOT/.explore/errors-since" 2> /dev/null) || true
    case $since in '' | *[!0-9]*) since=$(($(date +%s) - 86400))000 ;; esac
    now=$(date +%s)000
    if reason=$(errors "$since"); then
      # A cut list leaves the time, so the next run looks again at what this one could not read.
      ! jq -e .cut .explore/production-errors.json > /dev/null || now=
      found=" Production's errors new or returned since the last passed run are the \`errors\` in .explore/production-errors.json; when its \`cut\` is true, say that more may not have been read; their page is https://dash.cloudflare.com/?to=/:account/workers/services/view/$(key .environments.production.worker)/production/issues."
    else
      now=
      found=" Production's errors could not be read: $reason."
    fi
  fi

  set +e
  MCP_TIMEOUT=120000 claude -p "Run appspin-explore against $ORIGIN, which is $ENV${account:+, signed in only as \`$account\`}${last:+, with the last report, .explore/last-report.md, as context}. The checkout is commit $sha, which $ENV may not serve. Your memory for this run is .explore/memory-snapshot.md, not the backlog; read it with Read.${log:+ The explore log item is #$log: before rewriting it, read it again with \`gh issue view $log --json body -q .body > .explore/log-current.md\` and Read that file, never the snapshot, then write .explore/log-new.md with Write and run exactly \`gh issue edit $log --body-file .explore/log-new.md\`.} Search files with Grep and Glob, and read them with Read. Observe only through the browser, never the shell or a fetch tool. A run that could not finish ends with \`incomplete: <reason>\`.${found} $(key .explore.prompt)" \
    --setting-sources project --permission-prompts none --no-session-persistence \
    --mcp-config .explore/mcp.json --strict-mcp-config --allowedTools "${allowed[@]}" --disallowedTools "${denied[@]}" \
    --output-format stream-json --verbose > "$out/run.jsonl" 2> "$out/stderr.txt" &
  pid=$!
  # launchd has no time limit of its own, so claude's step carries one on both systems.
  (
    trap 'kill "$s" 2> /dev/null; exit' TERM
    sleep $((LIMIT * 60)) > /dev/null 2>&1 &
    s=$!
    wait "$s" && touch "$out/timed-out" && kill "$pid" 2> /dev/null
  ) &
  watchdog=$!
  wait "$pid" || status=$?
  kill "$watchdog" 2> /dev/null
  set -e

  find "$ROOT/.explore" -mindepth 1 -maxdepth 1 -type d -name '20*' -mtime +56 -exec rm -rf {} +
  problems=$(failures "$out/run.jsonl" .explore/report.md)
  if [ -e "$out/timed-out" ]; then
    problems="stopped after $LIMIT minutes${problems:+$nl$problems}"
  elif [ "$status" -ne 0 ]; then
    problems="claude exited $status${problems:+$nl$problems}"
  fi
  [ -z "$problems" ] || fail "run against $ORIGIN failed:$nl$problems"
  [ -z "$now" ] || echo "$now" > "$ROOT/.explore/errors-since"
  echo "explore: run against $ORIGIN passed; report in $out/report.md"
}

case ${1:-} in
  install)
    unset EXPLORE_LIMIT
    settings
    install
    ;;
  uninstall) uninstall ;;
  run)
    settings
    run
    ;;
  *) die "usage: explore.sh install | uninstall | run" 2 ;;
esac
