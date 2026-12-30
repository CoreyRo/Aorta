import { spawn } from "node:child_process";

import { mkdtemp, rm } from "node:fs/promises";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { stdin } from "node:process";
import { createInterface } from "node:readline";
import { text } from "node:stream/consumers";

if (!process.env.ANTHROPIC_API_KEY?.trim()) throw new Error("ANTHROPIC_API_KEY is required.");
const prompt = await text(stdin);
if (!prompt.trim()) throw new Error("A task is required on stdin.");

const executable = process.env.BW_OPENCODE_BIN || "opencode.exe";
const model = "claude-opus-5-6";
const selection = "anthropic/" + model;
const config = {
  model: selection,
  small_model: selection,
  enabled_providers: ["anthropic"],
  provider: {
    anthropic: {
      npm: "@ai-sdk/anthropic",
      options: { baseURL: "https://api.anthropic.com/v1" },
      whitelist: [model],
      models: {
        [model]: {
          name: "Claude Opus 5.6", reasoning: true, tool_call: true,
          variants: { low: { thinking: { type: "adaptive" }, effort: "low" } },
        },
      },
    },
  },
  permission: {
    "*": "deny", read: "allow", glob: "allow", grep: "allow", edit: "allow",
    external_directory: "deny",
    bash: {
      "*": "deny", "blood --help": "allow", "blood --help-all": "allow", "blood --version": "allow",
      "blood guide": "allow", "blood guide *": "allow", "blood map": "allow", "blood map *": "allow",
      "blood show *": "allow", "blood check": "allow", "blood lint": "allow", "blood test": "allow",
      "blood test --help": "allow", "blood test --list": "allow", "blood test --engine vm": "allow",
      "blood test -k *": "allow", "blood test --engine vm -k *": "allow",
    },
  },
  agent: { title: { disable: true }, summary: { disable: true } },
  snapshot: false, autoupdate: false, share: "disabled", lsp: false, formatter: false,
};

const state = await mkdtemp(join(tmpdir(), "bw-opencode-"));
try {
  const env = {};
  for (const [name, value] of Object.entries(process.env)) {
    if (/^(path|pathext|systemroot|windir|comspec|temp|tmp|lang|BLOOD_CC|BLOOD_DB|BLOOD_TEST_VM|BLOOD_NO_VERDICT_CACHE|ANTHROPIC_API_KEY)$/i.test(name)) {
      env[name] = value;
    }
  }
  Object.assign(env, {
    HOME: state, USERPROFILE: state, APPDATA: join(state, "roaming"), LOCALAPPDATA: join(state, "local"),
    XDG_CONFIG_HOME: join(state, "config"), XDG_CACHE_HOME: join(state, "cache"),
    XDG_DATA_HOME: join(state, "data"), XDG_STATE_HOME: join(state, "state"),
    OPENCODE_TEST_HOME: state, OPENCODE_CONFIG_CONTENT: JSON.stringify(config),
    OPENCODE_DISABLE_PROJECT_CONFIG: "1", OPENCODE_DISABLE_CLAUDE_CODE: "1",
    OPENCODE_DISABLE_DEFAULT_PLUGINS: "1", OPENCODE_DISABLE_EXTERNAL_SKILLS: "1",
    OPENCODE_DISABLE_MODELS_FETCH: "1", OPENCODE_DISABLE_LSP_DOWNLOAD: "1",
    OPENCODE_DISABLE_AUTOUPDATE: "1", OPENCODE_EXPERIMENTAL_DISABLE_FILEWATCHER: "1",
    DO_NOT_TRACK: "1",
  });
  const run = spawn(executable, ["run", "--pure", "--agent", "build", "--format", "json",
    "--model", selection, "--variant", "low"], { env, windowsHide: true, stdio: ["pipe", "pipe", "inherit"] });
  let apiError = false;
  createInterface({ input: run.stdout, crlfDelay: Infinity }).on("line", line => {
    process.stdout.write(line + "\n");
    try {
      if (JSON.parse(line).type === "error") apiError = true;
    } catch { /* Startup diagnostics can be plain text. */ }
  });
  // The child may exit before consuming stdin if startup fails.
  run.stdin.on("error", error => { if (error.code !== "EPIPE") console.error(error.message); });
  run.stdin.end(prompt);
  process.exitCode = await new Promise((resolve, reject) => {
    run.once("error", reject);
    run.once("close", code => resolve(code ?? 1));
  });
  if (apiError) process.exitCode = 1;
} finally {
  await rm(state, { recursive: true, force: true, maxRetries: 3 });
}
