const fs = require("node:fs");
const path = require("node:path");
const { execFileSync } = require("node:child_process");

const rootDir = path.resolve(__dirname, "..");
const targetDirs = ["src", "test", "scripts"];

function collectJsFiles(dir) {
  const fullDir = path.join(rootDir, dir);
  if (!fs.existsSync(fullDir)) {
    return [];
  }
  const entries = fs.readdirSync(fullDir, { withFileTypes: true });
  const files = [];
  for (const entry of entries) {
    const fullPath = path.join(fullDir, entry.name);
    if (entry.isDirectory()) {
      files.push(...collectJsFiles(path.join(dir, entry.name)));
    } else if (entry.isFile() && entry.name.endsWith(".js")) {
      files.push(fullPath);
    }
  }
  return files;
}

const files = targetDirs.flatMap(collectJsFiles);
let hasError = false;

for (const file of files) {
  try {
    execFileSync(process.execPath, ["--check", file], { stdio: "pipe" });
    const content = fs.readFileSync(file, "utf8");
    if (content.includes("console.log(") && file.includes(`${path.sep}test${path.sep}`)) {
      throw new Error("Avoid console.log inside test files");
    }
    console.log(`OK: ${path.relative(rootDir, file)}`);
  } catch (err) {
    hasError = true;
    console.error(`FAIL: ${path.relative(rootDir, file)} -> ${err.message}`);
  }
}

if (hasError) {
  process.exit(1);
}
console.log(`Lint passed for ${files.length} file(s).`);
