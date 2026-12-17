#!/usr/bin/env node
// The npm package `camy` is a launcher. The binary itself ships in one of
// the platform packages listed as optional dependencies; npm installs only
// the one that matches this machine. Nothing is downloaded at install time.
"use strict";
const { spawn } = require("child_process");
const { constants } = require("os");

const packages = {
  "darwin-arm64": "@camy/cli-darwin-arm64",
  "darwin-x64": "@camy/cli-darwin-x64",
  "linux-arm64": "@camy/cli-linux-arm64",
  "linux-x64": "@camy/cli-linux-x64",
};
const installer = "curl -fsSL https://camy.ai/cli/install.sh | sh";
const key = `${process.platform}-${process.arch}`;
const pkg = packages[key];
if (!pkg) {
  process.stderr.write(`camy: no npm build for ${key}. Use the installer instead: ${installer}\n`);
  process.exit(1);
}
let bin;
try {
  bin = require.resolve(`${pkg}/bin/camy`);
} catch {
  process.stderr.write(`camy: the platform package ${pkg} is missing. Reinstall with optional dependencies enabled (npm install -g @camy/cli), or use the installer: ${installer}\n`);
  process.exit(1);
}
const child = spawn(bin, process.argv.slice(2), { stdio: "inherit" });
// Ctrl-C reaches camy from the terminal itself, and camy decides what it
// means: the launcher only has to stay until camy is done. Without a handler
// it died first, and the shell prompt came back over a camy still running.
// A kill or a hangup is sent to one process, so those are passed on.
process.on("SIGINT", () => {});
for (const signal of ["SIGTERM", "SIGHUP"]) {
  process.on(signal, () => child.kill(signal));
}
child.on("error", (err) => {
  process.stderr.write(`camy: ${err.message}\n`);
  process.exit(1);
});
// Exit codes are a public API (docs/exit-codes.md); pass them through
// untouched. A camy ended by a signal exits the way a shell reports one.
child.on("exit", (code, signal) => {
  process.exit(signal ? 128 + constants.signals[signal] : code);
});
