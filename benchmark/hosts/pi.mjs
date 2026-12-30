import { spawn } from "node:child_process";
import { mkdtemp, rm } from "node:fs/promises";
import { tmpdir } from "node:os";
import { dirname, join, resolve } from "node:path";

const model = "claude-opus-5-6";
const provider = "anthropic";

async function main() {
  const preflight = process.argv[2] === "--preflight";
  if (process.argv.length !== (preflight ? 3 : 2)) throw new Error("Usage: pi.mjs [--preflight]");
  if (!preflight && !process.env.ANTHROPIC_API_KEY) throw new Error("ANTHROPIC_API_KEY is required.");
  let task = "";
  if (!preflight) {
    process.stdin.setEncoding("utf8");
    for await (const chunk of process.stdin) task += chunk;
    if (!task.trim()) throw new Error("Expected a task on stdin.");
  }

  const node = process.env.BW_PI_NODE || process.execPath;
  const cli = process.env.BW_PI_CLI;
  if (!cli) throw new Error("Set BW_PI_CLI to the absolute path of the Pi CLI JavaScript entry point.");
  const temp = resolve(tmpdir());
  const profile = await mkdtemp(join(temp, "blood-pi-"));
  try {
    const env = {
      PI_CODING_AGENT_DIR: profile, PI_OFFLINE: "1",
      ANTHROPIC_API_KEY: preflight ? "offline-catalog-only" : process.env.ANTHROPIC_API_KEY
    };
    for (const key of ["PATH", "PATHEXT", "SystemRoot", "WINDIR", "ComSpec", "TEMP", "TMP",
                       "USERPROFILE", "LOCALAPPDATA", "APPDATA", "ProgramFiles", "ProgramFiles(x86)",
                       "BLOOD_BIN", "BLOOD_DB", "BLOOD_NO_VERDICT_CACHE", "BLOOD_TEST_VM"]) {
      if (process.env[key]) env[key] = process.env[key];
    }
    const args = [cli, "--offline", "--no-session", "--no-approve",
      "--no-context-files", "--no-extensions", "--no-skills", "--no-prompt-templates",
      "--no-themes"];
    if (preflight) args.push("--list-models", model);
    else args.push("--mode", "json", "--provider", provider, "--model", model, "--thinking", "low",
      "--tools", "read,bash,edit,write");
    const child = spawn(node, args, { env, windowsHide: true, stdio: ["pipe", "inherit", "inherit"] });
    const status = new Promise((done, fail) => {
      child.on("error", fail);
      child.on("close", code => done(code ?? 1));
      child.stdin.on("error", error => { if (error.code !== "EPIPE") fail(error); });
    });
    child.stdin.end(task);
    process.exitCode = await status;
  } finally {
    if (dirname(profile) === temp) await rm(profile, { recursive: true, force: true });
  }
}

main().catch(error => {
  console.error(error.message);
  process.exitCode = 1;
});
