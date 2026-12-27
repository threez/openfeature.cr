# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Fixed

- `InMemory#flags=`, `Provider#remove_client`, `OpenFeature.add_hook` and
  `FlagEvaluationDetails.new` with single fields did not compile when called.
- `OpenFeature.provider` and `OpenFeature.client` raised a `KeyError` for a
  domain with its own provider when no default provider was set.
- `remove_handler` raised a `KeyError` for an event without handlers.
- Hooks were told that number flags are of type `String`.

## [0.3.1] - 2026-10-11

### Changed

- Bumped `ameba` dev dependency from `~> 1.6.0` to `~> 1.7.0` and fixed the
  resulting lint violations.
- Standardized the CI workflow into separate `lint` and `test` jobs using
  `actions/checkout@v4` and pinned Crystal version, with shard caching.
- Added `shards install` step to the GitHub Pages docs workflow.

### Added

- Added `fmtcheck`, `version`, and `tag` targets to the `Makefile`.
