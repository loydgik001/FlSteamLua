# Release Notes

Read this when preparing release copy or carrying out an explicitly requested release. These rules do not authorize committing, tagging, publishing, or changing repository history.

- Verify the last actually published stable release tag before preparing a release. Compare its tree with the final code being released, including working-tree changes that will enter the release commit.
- Describe net user-visible changes between those two states. Commit messages, intermediate builds, and development notes are evidence to inspect, not a changelog to copy.
- Keep entries brief and describe one change per bullet. Omit statements about unchanged or preserved behavior. Do not use semicolons. Split independent changes into separate bullets.
- A capability absent from the preceding published tag is an addition. Fold its implementation, subsequent fixes, redesigns, and refinements into one Added entry; development-stage defects do not become separate release fixes.
- Use Fixed for defective behavior that already shipped in the preceding stable release, and Improved for changes to an existing capability. Group related changes by final behavior and avoid repeating one change under several categories.
- Omit abandoned approaches, reverted changes, temporary diagnostics, internal implementation steps, and routine analysis/test/build work from user-facing notes.
- Include a compatibility or upgrade note only for a concrete impact of the final release. Do not add speculative warnings or claim a migration was required for a development-only state.
- Keep Chinese and English notes equivalent. Use the matching `CHANGELOG.md` section for every release destination and the bundled update notes; do not generate a competing user-facing history from commit trailers.
