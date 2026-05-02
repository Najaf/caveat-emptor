# CaveatEmptor

Experimental Ruby gem implementing macaroon tokens (cryptographic bearer credentials whose authority can be narrowed by appending caveats). First-party caveats only; third-party support is planned. Not production-ready — see the warning in [README.md](README.md).

## Public API

All four entry points live on the top-level `CaveatEmptor` module and delegate to `CaveatEmptor::Protocol::V1`:

- `CaveatEmptor.generate_key(format: :raw | :hex | :base64)` — 32-byte root key
- `CaveatEmptor.mint(root_key:, location:, id:)` — returns a `Macaroon`
- `CaveatEmptor.attenuate(macaroon, caveat)` — returns a *new* `Macaroon` with one more caveat (parent is not mutated)
- `CaveatEmptor.verify!(root_key, macaroon)` — returns the macaroon, or raises on signature mismatch

A `Macaroon` is a value object with `protocol_version`, `location`, `id`, `caveats` (array of strings), and `signature` (32 raw bytes).

## Architecture

- `lib/caveat_emptor.rb` — module facade. Keep it thin; it should only delegate to the current protocol version.
- `lib/caveat_emptor/macaroon.rb` — data class, no behavior beyond equality.
- `lib/caveat_emptor/protocol/v1.rb` — all crypto lives here. Future protocol versions go in sibling modules under `Protocol::`.
- `lib/caveat_emptor/serialization.rb` — framed encoding: 1 format byte + payload, then urlsafe-base64 (no padding). Format `0x01` = JSON; `0x02` is reserved for msgpack and currently raises.
- `bin/` — `generate-key`, `mint`, `attenuate`, `verify`, `console`, `setup`. CLI scripts that shell pipelines can compose. Not packaged in the gem (gemspec ships only `lib/`).

The `Protocol::V1` namespace is intentional — versioning is part of the design. When changing crypto behavior, add `Protocol::V2` rather than mutating V1.

## Crypto chain (V1)

- HMAC-SHA256 throughout, via `OpenSSL::HMAC`. Verification uses `OpenSSL.fixed_length_secure_compare`.
- Initial signature: `HMAC(root_key, version_byte || id_length_be32 || id_bytes)`.
- Each attenuation: `signature_n = HMAC(signature_{n-1}, caveat_n)`. Verification re-runs the chain.
- `location` is **not** signed — it can be changed without breaking verification (it's a hint).
- Caveats are opaque strings to this library. It does not parse, validate, or enforce them — that's the calling application's job. A caveat predicate registry is on [TODO.md](TODO.md).

## Development

- `bundle exec rspec` — tests
- `bundle exec standardrb` — lint (`--fix` to autofix)
- `bundle exec rake` — runs both
- Ruby `>= 3.1.0` (see `.standard.yml` and the gemspec)

## Testing patterns

Protocol behavior is tested through `spec/support/shared_examples/protocol_contract.rb` (`it_behaves_like "a macaroon protocol", described_class, version_number`). When adding `Protocol::V2`, reuse this shared example so it inherits the full contract — determinism, tampering detection across signature/id/caveats, immutability of attenuate, location-not-signed, etc. Add new tests *to the shared example* if they describe protocol-level invariants, not just to the V1 spec.

## State of the project

Marked experimental. See [TODO.md](TODO.md) for the active backlog (descriptive errors, end-to-end security testing, libmacaroon compatibility, third-party caveats, predicate registry). `verify!` currently raises a bare `"Verification failed"` — descriptive errors are a known gap.
