# Flutter Base - Universal CI/CD Makefile
# 
# This Makefile acts as a CI/CD orchestrator. Instead of writing complex logic 
# in GitHub Actions or GitLab CI, we encapsulate it here.
# Any CI platform simply calls `make ci_verify`, `make ci_test`, etc.
# This prevents vendor lock-in and ensures the build behaves identically everywhere.

.PHONY: help bs ci_verify ci_test ci_build_android ci_build_ios clean

# Default target
help:
	@echo "Available commands:"
	@echo "  make bs                 - Bootstrap workspace (Melos pub get)"
	@echo "  make ci_verify          - Run code analysis, architecture and security gates"
	@echo "  make ci_test            - Run all unit and coverage tests"
	@echo "  make ci_build_android   - Build Android AppBundle for production"
	@echo "  make ci_build_ios       - Build iOS IPA for production"
	@echo "  make clean              - Clean workspace"

# ── 1. Bootstrap ──────────────────────────────────────────────────────────
bs:
	@echo "🚀 Bootstrapping workspace..."
	dart pub global activate melos 7.5.1
	@# Keeps your .env. CI sets ENV_FILE to the file for this build.
	@if [ -n "$$ENV_FILE" ] || [ ! -f apps/flutter_base_app/environment/.env ] || [ ! -f packages/flutter_base_core/environment/.env ]; then \
		bash tools/setup_env.sh; \
	fi
	bash tools/setup_firebase_config.sh
	melos run ci:setup

# ── 2. Quality & Security Gates ───────────────────────────────────────────
ci_verify:
	@echo "🛡️ Running Analysis and Quality Gates..."
	melos run analyze
	melos run check:architecture
	melos run check:ssl

# ── 3. Testing ────────────────────────────────────────────────────────────
ci_test:
	@echo "🧪 Running Tests..."
	melos run ci:test
	melos run check:coverage

# ── 4. Android Build & Decode ─────────────────────────────────────────────
# Note: CI system must provide ANDROID_KEYSTORE_B64, ANDROID_KEYSTORE_PASSWORD, etc.
# (tools/setup_android_signing.sh)
ci_build_android:
	@echo "🤖 Building Android Production Release..."
	dart run tools/check_build_env.dart --flavor production
	dart run tools/check_ssl_config.dart --release
	bash tools/setup_android_signing.sh
	cd apps/flutter_base_app && flutter build appbundle --flavor production -t lib/main.dart --release --obfuscate --split-debug-info=build/app/outputs/symbols
	@echo "📦 Checking Bundle Size..."
	./tools/check_bundle_size.sh 32

# ── 5. iOS Build & Decode ─────────────────────────────────────────────────
# Note: CI system must provide the variables of tools/setup_ios_signing.sh
ci_build_ios:
	@echo "🍎 Building iOS Production Release..."
	dart run tools/check_build_env.dart --flavor production
	dart run tools/check_ssl_config.dart --release
	bash tools/setup_ios_signing.sh
	cd apps/flutter_base_app && flutter build ipa --flavor production -t lib/main.dart --release --obfuscate --split-debug-info=build/ios/outputs/symbols

clean:
	@echo "🧹 Cleaning workspace..."
	melos run clean:deep
