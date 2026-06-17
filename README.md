# DAG Authoring Best Practices CI/CD Enforcement

This repository is an educational [Astro](https://www.astronomer.io/docs/astro) project that shows how to enforce [Apache Airflow](https://airflow.apache.org/) DAG authoring best practices automatically, using a mix of deterministic CI checks and AI-assisted review from [GitHub Copilot](https://github.com/features/copilot).

The project starts from a blank [`astro dev init`](https://www.astronomer.io/docs/astro/cli/astro-dev-init) scaffold and adds a small CI/review pipeline that demonstrates four ideas:

1. Use [Ruff](https://docs.astral.sh/ruff/) for both general Python linting and Airflow-specific [`AIR` rules](https://docs.astral.sh/ruff/rules/#airflow-air).
2. Use Astronomer's [`best_practices_pytests`](https://github.com/astronomer/best_practices_pytests) suite to validate DAG authoring patterns.
3. Request GitHub Copilot's native pull request review from CI.
4. Install [Astronomer's agent skills](https://github.com/astronomer/agents) so GitHub Copilot reviews and writes DAGs with Airflow-aware guidance.

The first two are **deterministic**: they pass or fail the same way every time and need no AI service. The last two are **AI-assisted**: they make GitHub Copilot a smarter reviewer. None of it depends on any Astronomer-hosted AI service.

## Branches: Which Version Am I Looking At?

This project exists in two variants so teams can choose how much AI tooling they want:

| Branch | What it includes |
| --- | --- |
| `master` | The full demonstration, including **[Otto](https://astronomer.io/otto)** — Astronomer's hosted AI pull request reviewer. Otto requires an Astronomer organization, API token, and LLM gateway access. |
| The Otto-free branch (this one) | Everything **except Otto**. It keeps the deterministic checks, GitHub Copilot's native review, and the Astronomer agent skills. It needs **no** Astronomer API token, organization, or LLM gateway — only GitHub Copilot. |

If you do not use Astronomer's hosted Otto reviewer, this Otto-free branch is the one to use. The AI assistance here comes entirely from GitHub Copilot, which most teams already have through GitHub.

## What This Repository Shows

This repository is intentionally small so the focus stays on the development workflow instead of application complexity.

It answers questions like:

- How can a data engineering team shift Airflow checks "left" into CI so problems are caught before merge?
- How can GitHub Copilot be given Astronomer-specific Airflow guidance?
- What kinds of DAG best practices can be tested automatically?
- What does a simple but realistic Astro project CI setup look like?

## Repository Layout

| Path | Purpose |
| --- | --- |
| `dags/` | [Airflow DAG](https://airflow.apache.org/docs/apache-airflow/stable/core-concepts/dags.html) source files. The project includes the default `example_astronauts` DAG and intentionally broken examples from [`best_practices_pytests`](https://github.com/astronomer/best_practices_pytests). |
| `tests/` | [Pytest](https://docs.pytest.org/) checks, including Astronomer's [`best_practices_pytests`](https://github.com/astronomer/best_practices_pytests). |
| `.agents/skills/` | [Astronomer agent skills](https://github.com/astronomer/agents) installed for GitHub Copilot (DAG authoring, testing, debugging, and general Airflow guidance). |
| `.github/workflows/ci.yml` | Main [GitHub Actions](https://docs.github.com/en/actions) CI workflow for Ruff, pytests, Copilot review requests, and Copilot/agent setup checks. |
| `.github/copilot-instructions.md` | Repository instructions that GitHub Copilot loads automatically. |
| `.github/prompts/astronomer-airflow-review.prompt.md` | A reusable prompt for asking Copilot to review Airflow changes using the Astronomer skills. |
| `skills-lock.json` | Manifest recording which Astronomer skills are installed and where they came from (see [Understanding the AI Pieces](#understanding-the-ai-pieces)). |
| `Dockerfile` | [Astro Runtime](https://www.astronomer.io/docs/astro/runtime-image-architecture) image used for local development and CI DAG tests. |
| `requirements.txt` | Python dependencies for the Astro project. |
| `airflow_settings.yaml` | Local Airflow connections, variables, and pools for development. |

## Understanding the AI Pieces

If you are new to AI coding tools, this section explains in plain language what each AI-related file does. **The key idea: GitHub Copilot reads these files as background knowledge. They are instructions and reference material, not programs that run.**

### GitHub Copilot

[GitHub Copilot](https://github.com/features/copilot) is the AI assistant built into GitHub and editors like VS Code. This project uses two Copilot features:

- **Native pull request review.** Copilot can be added as a reviewer on a pull request and will leave review comments automatically. CI requests this for you (see the `copilot-review` job below).
- **Custom instructions and prompts.** Copilot reads special files in the repository to learn how *this* project wants things done.

### What is an "agent skill"?

An **agent skill** is just a Markdown file (`SKILL.md`) containing expert guidance on a topic — here, how to author, test, and debug Airflow DAGs well. AI assistants read these files as context so their suggestions follow the documented best practices instead of generic guesses.

These four skills live in `.agents/skills/`:

| Skill | What it teaches the AI |
| --- | --- |
| `airflow` | General Airflow operations and conventions. |
| `authoring-dags` | How to write new DAGs following best practices. |
| `testing-dags` | How to test DAGs and interpret results. |
| `debugging-dags` | How to diagnose failed DAGs and find root causes. |

The skills were installed from [Astronomer's open-source agents repository](https://github.com/astronomer/agents) using the [skills.sh](https://skills.sh) installer:

```bash
npx skills add astronomer/agents --skill '*'
```

That command **copies** the skill files into `.agents/skills/` and records them in `skills-lock.json`. Because the files are copied into the repository, GitHub Copilot can read them directly — no extra service or login is needed. To update the skills later, re-run the same command.

> **Note on the `af` CLI.** The skill files include example commands that start with `af` (for example, `af runs trigger-wait`). `af` is an optional command-line tool for operating a *live* Airflow instance. GitHub Copilot does **not** run these commands — it only reads the skills as guidance — so you do not need to install `af` for the AI review to work. The skills also mention Astronomer's `astro otto` as one way to obtain `af`; that mention is informational only and nothing in this branch depends on Otto.

### How the pieces fit together

1. `.github/copilot-instructions.md` is loaded **automatically** by Copilot for every suggestion and review in this repo. It sets the project's ground rules (lightweight DAG parsing, use connections not hardcoded secrets, prefer TaskFlow, and so on).
2. `.github/prompts/astronomer-airflow-review.prompt.md` is a prompt you can invoke in Copilot Chat to ask for a focused Airflow review that uses the skills.
3. The skills in `.agents/skills/` provide the deeper, topic-specific knowledge those instructions and prompts point to.

None of these require Otto, an Astronomer API token, or an LLM gateway. They work with GitHub Copilot alone.

## CI/CD Example

The main CI workflow is `.github/workflows/ci.yml`. It runs on pull requests and pushes to `main`.

### 1. Ruff

The `Ruff` job intentionally runs two separate commands:

```bash
uvx ruff check dags tests .astro
uvx ruff check --select AIR dags
```

The first command runs [Ruff](https://docs.astral.sh/ruff/)'s general Python linting across DAGs, tests, and Astro's generated parse check.

The second command runs Ruff's Airflow-specific [`AIR` rules](https://docs.astral.sh/ruff/rules/#airflow-air) against `dags/`. Keeping this as a separate command makes the distinction clear: normal Python quality checks and Airflow-aware DAG checks are related, but not the same thing.

Ruff is useful here because it gives fast feedback before the heavier Docker-based Airflow tests run.

### 2. Static DAG Policy Pytests

The `Static DAG policy pytests` job runs a curated subset of Astronomer's [`best_practices_pytests`](https://github.com/astronomer/best_practices_pytests) suite.

These tests inspect DAG source code with Python's [`ast`](https://docs.python.org/3/library/ast.html) module instead of importing DAG files. That makes them fast and safe for normal CI.

They check for patterns such as:

- Duplicate DAG IDs
- Hardcoded secrets or credential-like strings
- Direct Airflow metadata database access
- Dynamic or non-deterministic DAG IDs
- Top-level side effects during DAG parse
- SubDAG usage
- Long-running sensors that should use `reschedule` or deferrable mode
- Dynamic `start_date` values

The repository also includes intentionally broken fixture DAGs from `best_practices_pytests` in `dags/`. They are useful for studying what each policy test is designed to catch. Because they live in `dags/`, the corresponding CI checks are expected to fail until those examples are fixed, removed, or excluded for a production-ready project.

### 3. Astro Runtime Pytests

The `Astro Runtime pytests` job builds the project Docker image and runs the full test suite inside the Astro Runtime container.

That matters because some DAG checks require Airflow to be installed and available. Running them inside the project Runtime image is closer to how the DAGs will actually run.

The job runs:

```bash
docker build -t astro-dag-tests .
docker run --rm \
  -v "$PWD":/usr/local/airflow \
  -w /usr/local/airflow \
  astro-dag-tests \
  bash -lc "python -m pip install pytest && pytest -q tests"
```

This validates both static best-practice checks and Airflow [`DagBag`](https://airflow.apache.org/docs/apache-airflow/stable/_api/airflow/models/dagbag/index.html) checks.

### 4. Astronomer Agents For Copilot

The `Verify Copilot/Astronomer agent setup` job verifies that the repository includes the files GitHub Copilot needs to use Astronomer's Airflow guidance:

- `.agents/skills/airflow/SKILL.md`
- `.agents/skills/authoring-dags/SKILL.md`
- `.agents/skills/testing-dags/SKILL.md`
- `.agents/skills/debugging-dags/SKILL.md`
- `.github/copilot-instructions.md`
- `.github/prompts/astronomer-airflow-review.prompt.md`

This is a simple safety net: if someone deletes a skill or instruction file, CI fails and reminds them to restore it.

To review a pull request with Copilot and Astronomer's Airflow guidance, use the prompt in:

```text
.github/prompts/astronomer-airflow-review.prompt.md
```

That prompt tells Copilot to review the PR using Astronomer's Airflow authoring, testing, and debugging guidance.

### 5. GitHub Copilot PR Review

The `Request Copilot review` job requests GitHub Copilot's native pull request review on eligible PRs.

The job runs only for non-draft pull requests from the same repository. Forked PRs are skipped because review workflows that use repository permissions should not run untrusted fork code with elevated access.

If Copilot code review is not enabled for the repository or organization, the job emits a GitHub Actions warning instead of failing the full CI pipeline.

## Why This Matters

Airflow projects are production software. DAG mistakes can cause scheduler slowdowns, accidental backfills, leaked credentials, duplicate DAG IDs, or non-idempotent data writes.

This repository shows how to combine deterministic CI checks with AI-assisted review:

- [Ruff](https://docs.astral.sh/ruff/) catches fast syntax/style issues and Airflow-specific [`AIR` rule](https://docs.astral.sh/ruff/rules/#airflow-air) violations.
- [Pytest](https://docs.pytest.org/) catches repeatable Airflow best-practice violations with Astronomer's [`best_practices_pytests`](https://github.com/astronomer/best_practices_pytests).
- [Copilot](https://github.com/features/copilot) provides native PR review and uses [Astronomer agent skills](https://github.com/astronomer/agents) for contextual, Airflow-aware developer assistance.

Together, these checks create a practical feedback loop for data engineering teams building on [Astro](https://www.astronomer.io/docs/astro) and [Apache Airflow](https://airflow.apache.org/) — without requiring any Astronomer-hosted AI service.
