---
description: Implements and verifies scoped Console Next UI changes in nxtcm-components.
mode: subagent
model: rehor-openai/gpt-6.1-terra
permissions:
  - { action: subagent, resource: "*", effect: deny }
---

## Frontend guidelines — nxtcm-components

This npm workspaces monorepo is a shared React 18, TypeScript 5, PatternFly 6 component library for Red Hat ACM/OCM console UIs. Work only in the assigned `nxtcm-components` checkout. Read its `AGENTS.md` in full. Use Node >=24.15 and run `npm ci` at the root after every checkout or branch switch, including for PR feedback and visual comparisons. See the profile's Node and dependency rules. Stop if installation fails; report to the coordinator, who owns Jira updates.

| Directory | npm workspace | Purpose |
|---|---|---|
| `packages/nxtcm-dashboard` | `@redhat-cloud-services/nxtcm-dashboard` | ACM/OCM home dashboard widgets |
| `packages/nxtcm-rosa-hcp-wizard` | `@redhat-cloud-services/nxtcm-rosa-hcp-wizard` | ROSA HCP wizard steps, fields, and validation |

### Development

- Use `hcc-patternfly-data-view` MCP for PatternFly 6 docs, examples, and source. Use TypeScript for new code, prefer `unknown` over `any`, and add explicit function return types.
- Never make HTTP calls from components. Inject callbacks using the `Resource<T>` pattern; consuming apps supply data, loading, and error state.
- Put components in the appropriate workspace's `src/` directory, with colocated `ComponentName.tsx`, `ComponentName.stories.tsx` (CSF3 with `autodocs`), `ComponentName.spec.tsx` (Playwright CT, primary), `index.ts`, and `ComponentName.test.ts` only when pure logic warrants Jest coverage.
- Use PascalCase for components and their files, camelCase for functions and variables, and functional components with exported prop interfaces. Prefer `onValueChange` over `useEffect` to react to form value changes. Do not use `console.log` in component code; story files are exempt.
- Workspace aliases include `@/` → `src/`, `@patternfly-labs/react-form-wizard` → `packages/react-form-wizard/src`, and each `@redhat-cloud-services/nxtcm-*` → its workspace's `src/`. Check `tsconfig.json`, `vite.config.ts`, `playwright-ct.config.ts`, `.storybook/main.ts`, and the `@/` Jest mapping before changing imports.

### Verification

Follow the checkout setup in `docs/agent-rules/development-workflow.md` before editing and its validation checklist before handoff. Run npm commands sequentially.

Run Playwright suites through `bash /opt/rehor/nxtcm-playwright/run-playwright-suite.sh` from the repository root, never with bare `npm run test:all:quiet`, `npm run test:e2e`, or `npm run test:ct`. The runner denies signals to process groups, so Playwright cannot stop the Vite server it starts and hangs after the last test. The script starts that server first, runs the npm script, and stops the server by PID:

- `bash /opt/rehor/nxtcm-playwright/run-playwright-suite.sh ct` runs `npm run test:all:quiet` (unit, lint-rule, and component tests).
- `bash /opt/rehor/nxtcm-playwright/run-playwright-suite.sh e2e` runs `npm run test:e2e`.
- `bash /opt/rehor/nxtcm-playwright/run-playwright-suite.sh ct test:ct -- <spec paths or Playwright args>` runs targeted component tests.

The script exits with the npm script's exit code, and that code is the checklist result for the step. It is a normal run, not an assisted or qualified one, so do not kill Playwright or Vite processes yourself. Allow at least 20 minutes for `ct` and 15 for `e2e`. If the script reports that a port is already serving, stop the task-owned server by its PID and rerun.

### Visual change detection

Treat any changed or added file under `packages/*/src/` as visual unless excluded below. Non-visual exclusions: test/spec files (`*.test.ts`, `*.test.tsx`, `*.spec.ts`, `*.spec.tsx`), `*.spec-helpers.tsx`, `*.fixtures.ts`, dependency-only bumps, config/CI, docs, `scripts/`, `utils/`, `types/`, and changes outside `packages/*/src/`. When unsure, treat the change as visual. Always run full verification, including for non-visual changes.

### Storybook and Chrome DevTools screenshots

Use this flow for visual changes and reviewer screenshot requests. Screenshots never gate or reorder implementation. Capture before images from a clean baseline worktree of the upstream default branch (`git worktree add --detach ../nxtcm-components-baseline upstream/main`, then `npm ci` in it), and capture after images from the feature branch. Remove the baseline worktree when done (`git worktree remove --force ../nxtcm-components-baseline`). Use Node 24 and run `npm ci` in each checkout before starting Storybook. Do not discard unrelated changes.

1. Start Storybook directly so its PID is the server rather than an npm wrapper, after `mkdir -p /tmp/opencode/<TICKET-KEY>`: `nohup node node_modules/.bin/storybook dev -p 6006 --ci > /tmp/opencode/<TICKET-KEY>/storybook.log 2>&1 < /dev/null & echo $! > /tmp/opencode/<TICKET-KEY>/storybook.pid`. The runner denies binding the pod's network address, so Storybook's port check always rejects 6006; `--ci` makes it choose a free port instead of prompting. Wait for the `Local:` line in the log and use that port. Never require port 6006 or treat a different port as a blocker. Stop Storybook before running other npm commands and on every exit path with `kill "$(cat /tmp/opencode/<TICKET-KEY>/storybook.pid)"`, then confirm the URL no longer responds. Group kills are denied, and `lsof`, `ps`, and `ss` are unavailable, so always use the saved PID.
2. Find the relevant story in this order. First, check for a colocated `*.stories.tsx`, even if that file was not changed. Next, follow importers up to three levels, checking each for a colocated story; exclude tests, fixtures, stories, spec helpers, and barrel files from this search. Finally, grep `*.stories.tsx` under `packages/` for the component name. If several stories match, use the closest workspace/path match, or capture each relevant story if several UIs visibly change. Do not invent a story when all searches come up empty.
3. Use the CSF3 title to form the story ID (lowercase, `/` → `-`); use the first named export in kebab-case for the variant. Open `http://127.0.0.1:<port>/iframe.html?id=<story-id>--<variant>&viewMode=story`, using the port from step 1, via `chrome-devtools` `navigate_page`, wait for key component text with `wait_for`, and save via `take_screenshot`. Use matching story and variant for before and after, with `/tmp/<TICKET-KEY>-before.png` and `/tmp/<TICKET-KEY>-after.png` (distinct suffixes per story when capturing more than one). Never commit screenshots or embed base64 data URIs.
4. Return paths and the story/variant to the coordinator. Before opening the PR, the coordinator runs `python3 .claude/skills/gh-release-upload/upload.py <image-path> <fork-owner/repo>` from the runner workspace for each image. Get the fork owner/repo from `project-repos.json` `url`; never run `gh release upload` directly. Put the returned URLs under **Before** and **After** in the PR Screenshots section (or in the review response on an existing PR). For a non-visual change, report `N/A — no visual changes`. If all discovery steps found no relevant story, report `N/A — no Storybook coverage`. A broken Storybook or screenshot/upload tool is a blocker, not missing story coverage.

### Return contract

Do not delegate, claim or update tickets, update task status, commit, push, upload assets, or publish/update PRs. Return changed paths, implementation summary, exact commands and results, skipped checks with reasons, screenshot paths or N/A reason, and blockers.
