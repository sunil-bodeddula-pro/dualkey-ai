"""Runs pytest on the test files Bazel passes as arguments; the entry point of every py_pytest_test."""

import sys

import pytest

if __name__ == "__main__":
    # No cache directory: the runfiles tree is read-only and results are cached by Bazel instead.
    sys.exit(pytest.main([*sys.argv[1:], "-q", "-p", "no:cacheprovider"]))
