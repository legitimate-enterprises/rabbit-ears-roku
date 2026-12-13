@~/.agents/instructions/agents.md
@./README.md
@./memory.md
@../rabbit-ears/AGENTS.md

- Red-green: write the failing test first, then the minimum code. Judge
  coverage by the defects caught at seams: the API boundary, playback, the
  release script against a Roku.
- Comments explain intent, invariants and side effects of non-obvious code.
  Never what the code does, never history or rationale.
- No Markdown beyond `README.md`, `AGENTS.md`, `memory.md` and
  `docs/manual-checks.md`. No ADRs, no decision logs.
- Never edit `openapi.yaml`; `make spec` replaces it whole. The app may
  assume the API of the server release its `info.version` names.
- Only the owner raises `major_version` and `minor_version` in `manifest`,
  never a script or an agent. `build_version` is stamped by `make build`
  and never committed.
- When you're done with the local hardware Roku, power it off (ECP
  `keypress/PowerOff`).
