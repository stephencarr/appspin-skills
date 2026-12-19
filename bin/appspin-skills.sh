#!/usr/bin/env bash
set -eu

target=
plain=
for arg in "$@"; do
  case "$arg" in
    --plain) plain=1 ;;
    v[0-9]*.[0-9]*.[0-9]* | */*#?*) [ -z "$target" ] && target=$arg || target=invalid ;;
    *) target=invalid ;;
  esac
done
if [ "$target" = invalid ]; then
  echo "usage: appspin-skills [vX.Y.Z | <owner>/<repo>#<branch or commit>] [--plain]"
  exit 2
fi

bold= accent= reset= tick='+' tty=
if [ -z "$plain" ] && [ -t 0 ] && [ -t 1 ] && [ -t 2 ] && [ "${TERM:-}" != dumb ]; then
  tty=1 tick=✓
  if [ -z "${NO_COLOR:-}" ]; then
    bold=$'\033[1m' accent=$'\033[1;36m' reset=$'\033[0m'
  fi
elif [ -z "${APPSPIN_PLAIN:-}" ]; then
  # SSH can open /dev/tty even with stdin closed. Give plain runs their own session.
  export APPSPIN_PLAIN=1
  exec node -e '
    const child = require("node:child_process").spawn("bash", process.argv.slice(1), {
      detached: true, stdio: ["ignore", "inherit", "inherit"]
    })
    function stop(code, message) {
      process.kill(-child.pid, "SIGTERM")
      console.error("\nAppSpin stopped. " + message)
      process.exit(code)
    }
    process.on("SIGINT", () => stop(130, "Cancelled."))
    process.on("SIGTERM", () => stop(143, "Cancelled."))
    setInterval(() => console.log("  Working… " + Math.floor(process.uptime()) + "s elapsed"), 15000).unref()
    setTimeout(() => stop(1, "Timed out. Check network access and run in a terminal for authentication."), 300000).unref()
    child.on("exit", code => process.exit(code ?? 1))
  ' "$0" "$@"
fi

trap 'printf "\nAppSpin stopped. Check git status before retrying.\n"; exit 130' INT
step() {
  printf '%s›%s  %s\n' "$accent" "$reset" "$1"
  SECONDS=0
}
spin() {
  trap 'exit 0' TERM
  while :; do
    for frame in ⠋ ⠙ ⠹ ⠸ ⠼ ⠴ ⠦ ⠧ ⠇ ⠏; do
      case $((SECONDS % 9 / 3)) in
        0) label="Preparing the skills CLI" ;;
        1) label="Waiting for npm" ;;
        2) label="Resolving skills@1.7.0" ;;
      esac
      printf '\r%s%s%s  %-24s  %ss' "$accent" "$frame" "$reset" "$label" "$SECONDS"
      sleep 0.1
    done
  done
}
done_step() {
  printf '%s%s%s  %s  (%ss)\n' "$accent" "$tick" "$reset" "$1" "$SECONDS"
}
fix() {
  printf '\n%sNext: fix this%s, then run the installer again. %s\n' "$bold" "$reset" "$1"
  exit 1
}
require_main() {
  printf '\n%s◆  %s%s\n' "$accent" "$1" "$reset"
  echo "   AppSpin currently supports only main as the default (root) branch."
  echo "   Installation stopped. No branches were changed."
  printf '\n%sNext: fix this%s with the repository owner before retrying.\n' "$bold" "$reset"
  printf '\n%sHow to migrate to main%s\n' "$bold" "$reset"
  node -p 'require("node:url").pathToFileURL(process.argv[1]).href' "${installer%/*}/../MIGRATE-TO-MAIN.md"
  exit 1
}

root=$(git rev-parse --show-toplevel 2> /dev/null) || root=
installer=$(node -p 'require("fs").realpathSync(process.argv[1])' "$0")
if [ -n "$tty" ]; then
  node "${installer%/*}/setup.mjs" --banner "${root:-$PWD}"
else
  printf 'appspin-skills  %s\n' "${root:-$PWD}"
fi
if [ . -ef / ] || [ . -ef "$HOME" ] || [ "$root" -ef / ] || [ "$root" -ef "$HOME" ]; then
  fix "Open a separate project folder with its own Git repository. Installing at home or / would share skills across projects."
fi

copies=
for dir in "${CLAUDE_CONFIG_DIR:-$HOME/.claude}" "${CODEX_HOME:-$HOME/.codex}" "$HOME/.agents" "${XDG_CONFIG_HOME:-$HOME/.config}/agents"; do
  if [ "$root/.agents/skills" -ef "$dir/skills" ] || [ "$root/.claude/skills" -ef "$dir/skills" ]; then
    fix "The project shares $dir/skills with your account. Use separate project skills folders."
  fi
  for path in "$dir"/skills/appspin-*; do
    [ -d "$path" ] || [ -L "$path" ] || continue
    copies="$copies
   $path"
  done
done
if [ -n "$copies" ]; then
  printf 'User-level skills can override the version pinned by each project.\n%s\n' "$copies"
  fix "Move these copies out of the user-level skills folders. Agents must ask the person first."
fi

step "Checking project setup"
if [ -n "$root" ]; then
  cd "$root"
  if [ .agents/skills -ef skills ]; then
    fix ".agents/skills links to this repository’s own skills/. Choose a different project."
  fi
  for path in .agents .agents/skills .claude .claude/skills skills-lock.json; do
    [ ! -L "$path" ] || fix "$path is a symbolic link. Use project-local paths to keep installs isolated."
  done
  [ ! -s skills-lock.json ] || node -e 'const l = JSON.parse(require("fs").readFileSync("skills-lock.json")); process.exit(l.version === 1 && l.skills?.constructor === Object ? 0 : 1)' 2> /dev/null \
    || fix "Repair skills-lock.json as a version 1 lock, keeping other packages’ entries."
fi
personal= need= create= empty=
if [ -z "$root" ]; then
  need="
   git init -b main"
  if node -e 'process.exit(require("fs").readdirSync(".").length ? 1 : 0)'; then
    empty=1
    need="$need
   Create README.md with the project name as its heading.
   git add README.md
   git commit -m 'First commit'"
  fi
fi
if [ -z "$empty" ] && ! git rev-parse -q --verify HEAD > /dev/null 2>&1; then
  need="$need
   Create README.md if the folder is empty. Review the files with git status.
   Stage only files you want on GitHub, for example git add -- README.md
   git diff --cached --stat
   git commit -m 'First commit'"
fi
command -v gh > /dev/null || personal="$personal
   Install the GitHub CLI from https://cli.github.com"
if [ -z "$root" ] || ! git remote get-url origin > /dev/null 2>&1; then
  create=1
  if [ -n "$root" ] && [ "$(git symbolic-ref -q --short HEAD)" != main ]; then
    git rev-parse -q --verify refs/heads/main > /dev/null || require_main "This local repository has no main branch."
    need="$need
   git switch main"
  fi
  if [ -z "$tty" ] || { [ -n "$root" ] && [ -n "$need" ]; }; then
    gh auth status > /dev/null 2>&1 || personal="$personal
   Sign in with gh auth login"
  fi
else
  if head=$(git rev-parse -q --verify --symbolic-full-name refs/remotes/origin/HEAD); then
    default=${head#refs/remotes/origin/}
  else
    echo "   Checking the default branch on origin. Git may ask you to sign in."
    refs=$(git ls-remote -q --symref origin HEAD refs/heads/main) \
      || fix "Check access to origin. If Git needs you to sign in, run the installer in a terminal."
    default=$(printf '%s\n' "$refs" | sed -n 's|^ref: refs/heads/\(.*\)[[:space:]]HEAD$|\1|p')
    [ -n "$default" ] || [ -z "$refs" ] || require_main "Could not identify the default branch on origin."
  fi
  case "$default" in
    main) ;;
    '')
      git rev-parse -q --verify refs/heads/main > /dev/null || require_main "There is no local main branch to publish."
      need="$need
   git push -u origin main"
      ;;
    *) require_main "This project uses $default as its default branch." ;;
  esac
fi

choice=
if [ -n "$tty" ] && [ -n "$create" ] && { [ -z "$root" ] || [ -z "$need" ]; }; then
  choice=$(node "${installer%/*}/setup.mjs" "$root" "$empty" 3>&1 >&2)
  case "$choice" in
    exit) exit 0 ;;
    local:* | clone:*)
      dest=./${choice#*:}
      if [[ "$choice" = clone:* ]]; then
        dest=./${choice##*/}
        [ -z "$empty" ] || dest=.
        step "Cloning ${choice#*:} into $dest"
        gh repo clone "${choice#*:}" "$dest" --no-upstream || fix "Check repository access and the destination folder."
      fi
      cd "$dest"
      git rev-parse --show-toplevel > /dev/null 2>&1 || fix "Open a Git project folder."
      exec bash "$installer" "$@"
      ;;
  esac
fi
if [[ "$choice" = create:* ]]; then
  name=${choice#*:}
  if [ -n "$empty" ]; then
    step "Creating the first commit"
    git init -b main && (
      set -C
      printf '# %s\n' "$name" > README.md
    ) \
      && git add -- README.md && git commit -m 'First commit' -- README.md \
      || fix "Check the Git error above and finish the first commit."
    root=$PWD
  fi
  step "Creating $name and pushing main"
  gh repo create "$name" --private --source . --push \
    || fix "Check the GitHub error above. If the repository was created, check origin before retrying."
elif [ -n "$personal$need$create" ]; then
  printf '\n%sAppSpin is not installed yet%s\n' "$bold" "$reset"
  [ -z "$personal" ] || printf '\nFor you%s\n' "$personal"
  if [ -n "$tty" ]; then
    if [ -n "$personal" ]; then
      echo "Next: complete the steps above and rerun this installer."
    else
      printf '\nIn %s%s\n' "${root:-$PWD}" "$need"
      echo "Next: finish these Git steps, then rerun this installer."
      [ -z "$create" ] || echo "You’ll be able to name and approve a private GitHub repository then."
    fi
  elif [ -n "$need$create" ]; then
    [ -z "$create" ] || need="$need
   gh repo create <name> --private --source . --push"
    printf '\nFor the agent, after approval%s\n\n' "$need"
    echo "Next: show the person the commands with any chosen files and repository name."
    echo "After their approval and any personal steps, run the commands and retry the installer."
  else
    echo "Next: retry the installer after the person completes the steps above."
  fi
  exit 1
fi
done_step "Project ready"

repo=tranman/appspin-skills
case "$target" in
  '')
    step "Finding the latest release on GitHub"
    ref=$(git ls-remote --tags --refs "https://github.com/$repo" 'v*' | sed -nE 's|.*refs/tags/v([0-9]+\.[0-9]+\.[0-9]+)$|\1|p' \
      | sort -t. -k1,1n -k2,2n -k3,3n | tail -n 1)
    [ -n "$ref" ] || fix "No release found. Check access to $repo."
    ref=v$ref
    done_step "Latest release  $ref"
    ;;
  */*#?*) repo=${target%%#*} ref=${target#*#} ;;
  *) ref=$target ;;
esac

log=$(mktemp)
spinner=
trap 'if [ -n "$spinner" ]; then kill "$spinner" 2>/dev/null || :; fi; rm -f "$log"' EXIT
if [ -n "$tty" ]; then
  SECONDS=0
  spin &
  spinner=$!
else
  step "Preparing skills@1.7.0"
fi
cli=$(npx -y --package=skills@1.7.0 -c 'command -v skills' 2> "$log") || cli=
if [ -n "$spinner" ]; then
  kill "$spinner"
  wait "$spinner" 2> /dev/null || :
  spinner=
  printf '\r\033[K'
fi
if [ -z "$cli" ]; then
  cat "$log"
  fix "npm could not prepare the skills CLI."
fi
done_step "Skills CLI ready"

# Leave the terminal to Git during authentication, including inside the skills CLI.
step "Installing $repo @ $ref"
out=$(DO_NOT_TRACK=1 "$cli" add "$repo#$ref" --skill '*' --agent claude-code codex -y --json 2> "$log") || {
  cat "$log"
  printf '%s\n' "$out"
  fix "The skills CLI could not install $ref. Check the error above."
}
installed=$(node -e '
  const skills = JSON.parse(require("fs").readFileSync(0))
  if (!skills.some(s => s.name === "appspin-delivery") || skills.some(s => s.status !== "installed" || s.scope !== "project")) process.exit(1)
  const lock = require("./skills-lock.json")
  if (skills.some(s => !s.hash || lock.skills[s.name]?.computedHash !== s.hash || lock.skills[s.name].ref !== s.ref)) process.exit(1)
  console.log(skills.map(s => s.name).join(" "))
' <<< "$out") || fix "Could not verify the installed skills. Check skills-lock.json."
done_step "Installed $ref"
for name in $installed; do printf '   %s\n' "$name"; done
for dir in .agents/skills/appspin-*/; do
  [ -d "$dir" ] || continue
  name=$(basename "$dir")
  case " $installed " in *" $name "*) continue ;; esac
  node -e 'process.exit(require("./skills-lock.json").skills[process.argv[1]]?.source === process.argv[2] ? 0 : 1)' "$name" "$repo" || continue
  out=$(DO_NOT_TRACK=1 "$cli" remove "$name" --agent claude-code codex -y 2>&1) || {
    printf '%s\n' "$out"
    fix "The skills CLI could not remove $name."
  }
  [ ! -d "$dir" ] || fix "$name is still installed. Check whether another agent uses it."
  echo "   Removed $name (no longer shipped)"
done

step "Previewing adoption (Git may ask you to sign in)"
if ! stale=$(bash .agents/skills/appspin-delivery/scripts/adopt.sh --check "$root"); then
  fix "${stale:-The adoption check failed without a reason.}"
fi
done_step "Preview ready"
printf '\n%sSkills installed. Project adoption is still pending.%s\n' "$bold" "$reset"
if [ -n "$stale" ]; then
  printf '\nAdoption would create or update\n'
  for file in $stale; do printf '   %s\n' "$file"; done
fi
if [ -n "$tty" ]; then
  printf '\n%s╭─ ◆  AppSpin%s  /  Ready for adoption\n%s╰─%s Open your coding agent in %s\n' "$accent" "$reset" "$accent" "$reset" "$root"
fi
printf '\n%sNext: give your coding agent this prompt%s\n\n' "$bold" "$reset"
echo "Read .agents/skills/appspin-delivery/SKILL.md and follow the Adopt section for this project. The installer has already run."
