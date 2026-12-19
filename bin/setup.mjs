import { autocomplete, confirm, intro, isCancel, log, note, outro, select, text } from "@clack/prompts";
import { spawnSync } from "node:child_process";
import { setTimeout as wait } from "node:timers/promises";
import { styleText } from "node:util";
import { existsSync, readdirSync, writeSync } from "node:fs";

const brand = styleText(["bold", "cyan"], "AppSpin");

async function banner(folder) {
  const rows = [
    " ▄███▄  ████▄  ████▄   ▄████  ████▄  ██  ██  ██",
    " ██ ██  ██ ██  ██ ██   ██     ██ ██  ██  ███ ██",
    " █████  ████▀  ████▀   ▀███▄  ████▀  ██  ██▀▄██",
    " ██ ██  ██     ██         ██  ██     ██  ██ ███",
    " ██ ██  ██     ██      ████▀  ██     ██  ██  ██",
  ];
  console.log();
  if (process.stdout.columns >= 50 && process.stdout.rows >= 22) {
    const colors = [51, 45, 39, 69, 105];
    for (const [i, row] of rows.entries()) {
      console.log(process.stdout.hasColors(256) ? ` \x1b[38;5;${colors[i]}m${row}\x1b[0m` : styleText("cyan", row));
      await wait(28);
    }
    console.log();
  } else {
    console.log(styleText(["bold", "cyan"], "  ▰▰▰  A P P S P I N  ▰▰▰"));
  }
  console.log(`  ${brand}  /  ${styleText("bold", "Project setup")}`);
  console.log(`  ${styleText("dim", folder)}\n`);
}

function leave(message) {
  if (message) {
    note(message, "Before you continue");
    outro(`${brand}  ·  Setup could not start`);
    process.exit(1);
  }
  outro(`${brand}  ·  Exited without installing. No changes made.`);
  writeSync(3, "exit");
  process.exit(0);
}

async function ask(prompt, options) {
  const value = await prompt({ ...options, signal: AbortSignal.timeout(120000) });
  if (isCancel(value) || value === false || value === "exit") leave();
  return value;
}

async function review(steps, action) {
  note(steps.map((step, i) => `${i + 1}  ${step}`).join("\n"), "What happens next");
  await ask(confirm, {
    message: "Review these steps before continuing.",
    active: `Yes, ${action.toLowerCase()}`,
    inactive: "No, exit",
    initialValue: false,
  });
  outro(`${brand}  ·  Starting setup`);
}

async function choose(root, empty) {
  intro(styleText("bold", "Choose your project"));
  if (!root) {
    const local = readdirSync(".", { withFileTypes: true })
      .filter((entry) => entry.isDirectory() && existsSync(`${entry.name}/.git`))
      .map(({ name }) => ({ value: `local:${name}`, label: name, hint: "on this computer" }));
    log.info(local.length ? "Found Git projects in this folder." : "No Git project found here or one folder down.");
    log.message(
      "Choose a repository or create one to continue.\nYou can also exit and run AppSpin from your project folder.",
    );
    const choice = await ask(select, {
      message: "Do you already have a repository?",
      options: [
        ...(local.length
          ? [{ value: "local", label: "Yes, use a project in this folder", hint: `${local.length} found` }]
          : []),
        { value: "github", label: "Yes, find it on GitHub", hint: "browse or enter owner/repo" },
        { value: "create", label: "No, start a new project here", hint: "private repository" },
        { value: "exit", label: "Exit without installing" },
      ],
      maxItems: 7,
    });
    if (choice === "local") {
      const project =
        local.length === 1
          ? local[0].value
          : await ask(autocomplete, {
              message: "Which local project?",
              options: local,
              maxItems: 7,
            });
      await review(
        [`Open ${project.slice(6)} and check its Git setup.`, "Install AppSpin there if the project is ready."],
        "Use this project",
      );
      return project;
    }
    if (choice === "github") {
      log.step("Looking up your GitHub repositories…");
      const result = spawnSync(
        "gh",
        ["repo", "list", "--limit", "30", "--json", "nameWithOwner", "--jq", ".[].nameWithOwner"],
        {
          encoding: "utf8",
          stdio: ["inherit", "pipe", "inherit"],
        },
      );
      if (result.error?.code === "ENOENT")
        leave("Install the GitHub CLI from https://cli.github.com or open a local clone.");
      if (result.status !== 0) leave("Check your connection and gh auth status, then try again or open a local clone.");
      const repos = result.stdout.trim().split("\n").filter(Boolean);
      if (repos.length) log.message("Type to filter. For an unlisted repository, search for “manual”.");
      const repo = repos.length
        ? await ask(autocomplete, {
            message: "Which repository should AppSpin use?",
            options: [...repos.map((value) => ({ value })), { value: "manual", label: "Manual entry · owner/repo" }],
            maxItems: 7,
          })
        : "manual";
      const name =
        repo === "manual"
          ? await ask(text, {
              message: "Which GitHub repository?",
              placeholder: "owner/project",
              validate: (v) => (/^[\w-]+\/(?!\.{1,2}$)[\w.-]+$/.test(v ?? "") ? undefined : "Enter owner/repository."),
            })
          : repo;
      const dest = empty ? "." : "./" + name.split("/")[1];
      if (dest !== "." && existsSync(dest))
        leave(`${dest} already exists. Open the project there or choose an empty folder.`);
      await review(
        [
          `Clone ${name} into ${dest === "." ? "this empty folder" : dest}.`,
          "Install AppSpin locally. Nothing will be pushed.",
        ],
        "Clone and install",
      );
      return `clone:${name}`;
    }
    if (!empty) return "prepare";
  } else {
    log.info("This project has no origin. If it already exists on GitHub, exit and open its clone.");
  }
  if (spawnSync("gh", ["auth", "status"], { stdio: "ignore" }).status !== 0) {
    leave("Install the GitHub CLI from https://cli.github.com and run gh auth login, then retry.");
  }
  const name = await ask(text, {
    message: "What should we call your private GitHub repository?",
    placeholder: "my-project",
    validate: (v) => (/^[a-zA-Z0-9_][\w.-]*$/.test(v ?? "") ? undefined : "Use a name such as my-project."),
  });
  await review(
    [
      root
        ? "Include the committed history of main. Local edits stay here."
        : `Initialize main and commit only README.md with the heading “# ${name}”.`,
      `Create ${name} as a private repository on your active GitHub account.`,
      "Push main to GitHub, then install AppSpin in this folder.",
    ],
    "Create and push",
  );
  return `create:${name}`;
}

if (process.argv[2] === "--banner") await banner(process.argv[3]);
else {
  // Keep the terminal for Clack and pass only the selection back to Bash.
  writeSync(3, await choose(process.argv[2], process.argv[3]));
}
