# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [0.4.0] - 2026-12-27

### Fixed

- Flag evaluation no longer raises when the provider or a hook fails, or when
  the flag has another type. As the specification demands, it returns the
  default value; the details carry the reason `ERROR`, the error code and the
  message. Code that rescued provider errors must check the details instead,
  or use an `error` hook.
- `error` and `finally` hooks also run when a `before` hook raises, and all of
  them run even if one raises.
- `after`, `error` and `finally` hooks run in reverse order (invocation,
  client, global), as the specification demands.
- An event handler that raises no longer keeps the other handlers from
  running. The exception is logged.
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
