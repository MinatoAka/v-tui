## Summary

<!-- What does this PR change and why? Link the issue it addresses: Closes # -->

## Type of change

- [ ] Bug fix
- [ ] New widget / feature
- [ ] Documentation
- [ ] Refactor / chore

## API impact

<!-- Public surface tiers are defined in docs/api.md. -->

- [ ] No public API change
- [ ] Stable API addition (new declaration classified in `docs/generate_docs.v`)
- [ ] Low-level API change only
- [ ] Breaking change to the Stable API (requires a major version bump; explain below)

## Checklist

- [ ] Tests added or updated (`v test ./vtui`)
- [ ] Generated docs regenerated (`v run docs/generate_docs.v`) and `docs/api.md` committed in sync
- [ ] `CHANGELOG.md` updated
- [ ] `README.md` updated if user-visible behavior changed
- [ ] Demo and examples still build (`v -o <bin> .`, `examples/hello`, `examples/counter`, `examples/bench`)
- [ ] Race detector CI passes (`.github/workflows/race.yml`; race runs stay in CI, not on Termux/ARM)

## Notes

<!-- Anything reviewers should know: platform limits, follow-ups, screenshots/tmux captures. -->
