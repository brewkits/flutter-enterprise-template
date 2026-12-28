#!/usr/bin/env bash
# Runs the tests of the package in the current folder with coverage; called
# for each package by `melos run ci:test`.
#
# `flutter test --coverage` records only the package under test.
# flutter_base_core's tests run the whole client against the mock server, and
# the client's, database's and utils' code was in that package before
# ADR-022, so these four record each other. Every other package still counts
# only its own tests: being started by a test elsewhere is not being tested.
set -euo pipefail
case "$(basename "$PWD")" in
  flutter_base_core | core_network | core_storage | core_utils)
    exec flutter test --coverage --coverage-package '^(flutter_base_core|core_network|core_storage|core_utils)$'
    ;;
  *) exec flutter test --coverage ;;
esac
