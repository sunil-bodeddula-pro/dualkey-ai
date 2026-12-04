"""Frontend macros for any app under apps/. Build tooling (TypeScript, Vite, Vitest, jsdom) is installed once at
the workspace root, so every app gets the same versions; each app's package.json holds only its own libraries.

vite_build    — `vite build` into <package>/dist.
tsc_typecheck — `tsc --noEmit -p tsconfig.json` as a test.
vitest_test   — `vitest run` as a test (jsdom or node, per the app's vitest.config.ts).

Each macro runs in the app's folder (chdir) with the app's linked `:node_modules`.
"""

load("@npm//:typescript/package_json.bzl", typescript_bin = "bin")
load("@npm//:vite/package_json.bzl", vite_bin = "bin")
load("@npm//:vitest/package_json.bzl", vitest_bin = "bin")

def vite_build(name, srcs, **kwargs):
    """Bundles the app with Vite.

    Args:
        name: target name; the output is the `dist` directory of the package.
        srcs: index.html, vite.config.ts, package.json, source targets and `:node_modules`.
        **kwargs: passed to the Vite binary rule (e.g. visibility).
    """
    vite_bin.vite(
        name = name,
        srcs = srcs + ["//:node_modules/vite"],
        args = ["build"],
        chdir = native.package_name(),
        # Vite's Rust bundler resolves real paths past rules_js's fs patch; in the sandbox every input is a
        # symlink into the execroot, so index.html appears outside the project root. Inputs and outputs are
        # still declared, so the action stays cacheable.
        execution_requirements = {"no-sandbox": "1"},
        out_dirs = ["dist"],
        **kwargs
    )

def tsc_typecheck(name, data, size = "small", **kwargs):
    """Type-checks the app (`noEmit` in its tsconfig.json).

    Args:
        name: target name.
        data: tsconfig.json, config files, source targets and `:node_modules`.
        size: Bazel test size.
        **kwargs: passed to the test rule.
    """
    typescript_bin.tsc_test(
        name = name,
        size = size,
        args = [
            "-p",
            "tsconfig.json",
        ],
        chdir = native.package_name(),
        data = data + [
            "//:node_modules/@types/node",
            "//:node_modules/typescript",
            "//:node_modules/vite",
            "//:node_modules/vitest",
        ],
        **kwargs
    )

def vitest_test(name, data, size = "small", **kwargs):
    """Runs the app's Vitest specs once.

    Args:
        name: target name.
        data: package.json, vitest.config.ts, source and spec targets, `:node_modules`.
        size: Bazel test size.
        **kwargs: passed to the test rule.
    """
    vitest_bin.vitest_test(
        name = name,
        size = size,
        args = ["run"],
        chdir = native.package_name(),
        # vitest.config.ts relaxes Vite's file-serving check only when this is set.
        env = {"BAZEL_TEST": "1"},
        data = data + [
            "//:node_modules/jsdom",
            "//:node_modules/vitest",
        ],
        **kwargs
    )
