// Runs the ABAP Unit tests on Node.js. Needs no SAP system.
// Not covered here: DCL, client handling, real authorizations. Those tests only run in the system.
import { spawnSync } from "node:child_process";
import { cpSync, mkdirSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { dirname, join, relative, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const root = resolve(dirname(fileURLToPath(import.meta.url)), "../..");
const build = join(root, "build");
// Another base: AIB_BASE=<folder of ai-bridge-base> for a local copy, AIB_BASE_REF=<branch or tag>
const base = process.env.AIB_BASE
  ? { folder: relative(build, resolve(process.env.AIB_BASE)) }
  : { url: "https://github.com/abap-ai-bridge/ai-bridge-base", ref: process.env.AIB_BASE_REF ?? "main" };
const OPEN_ABAP_CORE = "84cd297ed4403619e848e9b2552beed47215ae72";

rmSync(build, { recursive: true, force: true });
mkdirSync(build);
cpSync(join(root, "src"), join(build, "src"), {
  recursive: true,
  // Calls SAP functions and tables that do not exist outside of SAP
  filter: (path) => !/zcl_aib_user_admin_(sap|setup|test)\./.test(path),
});
// The transpiler only runs local test classes, so the global one becomes a local one of the rules class
const test = readFileSync(join(root, "src/zcl_aib_user_admin_test.clas.abap"), "utf8")
  .replaceAll("zcl_aib_user_admin_test", "ltcl_user_admin")
  .replace("DEFINITION PUBLIC FINAL CREATE PUBLIC FOR TESTING", "DEFINITION FINAL FOR TESTING");
writeFileSync(join(build, "src/zcl_aib_user_admin_rules.clas.testclasses.abap"), test);
cpSync(join(root, "test/offstack/setup.mjs"), join(build, "setup.mjs"));
writeFileSync(join(build, "abap_transpile.json"), JSON.stringify({
  input_folder: "src",
  output_folder: "output",
  libs: [{ url: "https://github.com/open-abap/open-abap-core", ref: OPEN_ABAP_CORE },
    // CDS, DCL and authorization objects cannot be transpiled
    { ...base, files: "/src/**/*.*", exclude_filter: ["zaib_base_(demo|admin|scenario)", "\\.(suso|auth)\\.xml$", "testclasses"] }],
  write_unit_tests: true,
  options: {
    addFilenames: true,
    addCommonJS: true,
    unknownTypes: "runtimeError",
    setup: { filename: "../setup.mjs", preFunction: "setup" },
  },
}, null, 2));

const run = (args) => {
  const { status, error } = spawnSync(process.execPath, args, { cwd: build, stdio: "inherit" });
  if (error) throw error;
  if (status !== 0) process.exit(status ?? 1);
};
run([join(root, "node_modules/@abaplint/transpiler-cli/abap_transpile")]);
run(["output/index.mjs"]);
