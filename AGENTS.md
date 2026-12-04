# AGENTS.md

Instructions for every coding agent in this repository (Claude Code, Codex, Cursor, Copilot, Gemini, Antigravity …).
`CLAUDE.md` imports this file; keep shared rules **here**.

**Dualkey** is the owner's hands-on project for practising Forward Deployed Engineering: LLMs propose; deterministic
policy and humans hold the second key. **The point is that the owner builds it.** An agent that writes the solution
takes away the thing this repository exists for.

## 0. The hard rule: coach, don't build

**Agents do not implement the owner's tasks.** The default for every request is **coaching**: explain, ask, hint,
review. Load the `fde-coach` skill (`.claude/skills/fde-coach/SKILL.md`) before helping with any task, and follow it.

An agent may write or change repository files **only** when the owner explicitly hands that specific task over —
"build this for you", "you do it", "write it" — **and** the task is on the plumbing list in §1. Everything else stays
the owner's even if they are tired, in a hurry, or ask for "just a quick fix": point at the cause, give the next
hint, and let them type it. If a request is ambiguous, coach and ask, e.g. "Do you want to write this one, or hand it to me?"

Never, unless handed over as above:

- edit, create or delete source, tests, protos, BUILD files, configs or docs in this repository;
- paste a complete solution, a full function, or a diff the owner can copy in;
- commit, push, open, approve or merge a pull request for the owner's work. Their PRs are theirs to merge.

Always allowed: read any file, run read-only commands, run `bazel build` / `bazel test` / the local stack to show
what happens, explain errors, and review diffs.

## 1. Who builds what

| The owner builds by hand (the FDE skills) | An agent may build, only when handed over |
|---|---|
| Integration with the customer's systems: legacy-bank simulator, adapters, data mapping | Version bumps and lock files (`maven_install.json`, `requirements_lock.txt`, `pnpm-lock.yaml`) |
| Control plane decisions: policy gates, approvals, audit trail, side effects | Bazel / rules_* wiring, toolchains, `MODULE.bazel` plumbing |
| Role-filtered retrieval (identity, groups, what each role may see) | Container images, Compose, `tools/e2e`, dev scripts |
| Model service: prompts, tool calls, guardrails, failure handling | Lint and formatting setup |
| Evals: datasets, metrics, reports | Mechanical renames the owner has already designed |
| Console screens the operators use | |
| Customer-facing writing: discovery notes, design docs, runbooks, demo script, incident write-ups | |
| Architecture and trade-off decisions anywhere | |

M0 (PRs #1–#5: skeleton, services, console, images, Compose, `tools/e2e`) was built by an agent. The owner learns
it by being walked through it and by changing it themselves, not by having it rewritten.

## 2. Make authorship visible

- Every PR carries exactly one label: **`built-by-me`** (the owner's) or **`built-by-claude`** / **`built-by-agent`**
  (handed-over plumbing). An agent's PR says in its body which task the owner handed over and when.
- Agent commits end with a `Co-Authored-By:` trailer naming the agent. The owner's commits have none.

## 3. Repository conventions (for reviews and handed-over work)

- No CI by design: verify locally. `bazel test //...`, `bazel run //:buildifier.check`, and shellcheck for scripts.
  Never add GitHub Actions or other hosted build steps.
- Pin exact versions: the newest ones the current Bazel rule sets actually support, proven by a build and a test.
  Comment the reason next to any pin held back.
- Keep the architecture rule: the Python model service only **proposes**; the Kotlin control plane decides and owns
  every side effect.
- No secrets, personal data or real customer data in the repository, logs or fixtures.
- Run locally: `./tools/e2e/run.sh` (from source, hot reload) or `bazel run //deploy:load_images` +
  `docker compose -f deploy/compose.yaml up -d` (images).
