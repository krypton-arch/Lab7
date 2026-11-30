const fs = require("node:fs");
const path = require("node:path");

const rootDir = path.resolve(__dirname, "..");
const distDir = path.join(rootDir, "dist");
const pkg = JSON.parse(fs.readFileSync(path.join(rootDir, "package.json"), "utf8"));

fs.rmSync(distDir, { recursive: true, force: true });
fs.mkdirSync(path.join(distDir, "src"), { recursive: true });

for (const file of ["app.js", "server.js"]) {
  fs.copyFileSync(path.join(rootDir, "src", file), path.join(distDir, "src", file));
}

fs.copyFileSync(path.join(rootDir, "package.json"), path.join(distDir, "package.json"));

const buildManifest = {
  name: pkg.name,
  version: process.env.APP_VERSION || pkg.version,
  commit: process.env.GIT_COMMIT || process.env.GITHUB_SHA || process.env.CI_COMMIT_SHA || "local",
  builtAt: new Date().toISOString()
};

fs.writeFileSync(
  path.join(distDir, "build-manifest.json"),
  JSON.stringify(buildManifest, null, 2) + "\n",
  "utf8"
);

console.log(`Build artifact created at ${distDir}`);
console.log(JSON.stringify(buildManifest));
