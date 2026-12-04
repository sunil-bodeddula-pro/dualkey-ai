"""Kotlin macros.

kt_junit_test — one JUnit 4 test class per target, named after the class, with JUnit and Truth included.

    kt_junit_test(name = "ControlPlaneApiTest", test_package = "dualkey.controlplane", deps = [...])
"""

load("@rules_kotlin//kotlin:jvm.bzl", "kt_jvm_test")

_TEST_LIBRARIES = [
    "@maven//:com_google_truth_truth",
    "@maven//:junit_junit",
]

def kt_junit_test(name, test_package, deps = [], size = "small", srcs = None, **kwargs):
    """Runs the JUnit 4 class `<test_package>.<name>` from `<name>.kt`.

    Args:
        name: the test class name; also the target name.
        test_package: the Kotlin package of the test class.
        deps: code under test and other dependencies (JUnit and Truth are added).
        size: Bazel test size.
        srcs: defaults to `[name + ".kt"]`.
        **kwargs: passed to kt_jvm_test (data, jvm_flags, tags, …).
    """
    kt_jvm_test(
        name = name,
        size = size,
        srcs = srcs or [name + ".kt"],
        test_class = test_package + "." + name,
        deps = deps + [lib for lib in _TEST_LIBRARIES if lib not in deps],
        **kwargs
    )
