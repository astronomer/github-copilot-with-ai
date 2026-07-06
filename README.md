# DAG Authoring Best Practices CI/CD Enforcement

This repository is an educational [Astro](https://www.astronomer.io/docs/astro) project for demonstrating how [GitHub Copilot](https://github.com/features/copilot) can be paired with Astronomer's AI products and [Apache Airflow](https://airflow.apache.org/)-specific quality checks.

The project starts from a blank [`astro dev init`](https://www.astronomer.io/docs/astro/cli/astro-dev-init) scaffold and adds a simple CI/review pipeline that shows five ideas:

1. Use [Ruff](https://docs.astral.sh/ruff/) for both general Python linting and Airflow-specific [`AIR` rules](https://docs.astral.sh/ruff/rules/#airflow-air).
2. Use Astronomer's [`best_practices_pytests`](https://github.com/astronomer/best_practices_pytests) suite to validate DAG authoring patterns.
3. Request GitHub Copilot's native PR review from CI.
4. Install [Astronomer's agent skills](https://github.com/astronomer/agents) so GitHub Copilot has Airflow-aware review guidance.
5. Run [Otto](https://astronomer.io/otto) as an automated pull request reviewer, using Astronomer's official [Otto review GitHub Action](https://github.com/astronomer/otto-review-action).

The first two are **deterministic**: they pass or fail the same way every time and need no AI service. The last three are **AI-assisted**. Of those, the first two (Copilot's native review and the agent skills) need only GitHub Copilot, while Otto additionally requires an Astronomer account (see the next section).

## Branches: Which Version Am I Looking At?

This project exists in two variants so teams can choose how much AI tooling they want:

| Branch | What it includes |
| --- | --- |
| `master` (this one) | The full demonstration, including **[Otto](https://astronomer.io/otto)** — Astronomer's hosted AI pull request reviewer. Otto requires an Astronomer organization, API token, and LLM gateway access. |
| The Otto-free branch (`remove-otto-dependency`) | Everything **except Otto**. It keeps the deterministic checks, GitHub Copilot's native review, and the Astronomer agent skills. It needs **no** Astronomer API token, organization, or LLM gateway — only GitHub Copilot. |

Use `master` if you have an Astronomer account and want to see the hosted Otto reviewer in action alongside GitHub Copilot. If you do not use Otto, switch to the Otto-free branch — the rest of the AI assistance comes entirely from GitHub Copilot, which most teams already have through GitHub.

## What This Repository Shows

This repository is intentionally small so the focus stays on the development workflow instead of application complexity.

It answers questions like:

- How can a data engineering team shift Airflow checks left into CI?
- How can Copilot be given Astronomer-specific Airflow guidance?
- What kinds of DAG best practices can be tested automatically?
- How can [Otto](https://astronomer.io/otto) review pull requests with Airflow context?
- What does a simple but realistic Astro project CI setup look like?

## Repository Layout

| Path | Purpose |
| --- | --- |
| `dags/` | [Airflow DAG](https://airflow.apache.org/docs/apache-airflow/stable/core-concepts/dags.html) source files. The project includes the default `example_astronauts` DAG and intentionally broken examples from [`best_practices_pytests`](https://github.com/astronomer/best_practices_pytests). |
| `tests/` | [Pytest](https://docs.pytest.org/) checks, including Astronomer's [`best_practices_pytests`](https://github.com/astronomer/best_practices_pytests). |
| `.agents/skills/` | [Astronomer agent skills](https://github.com/astronomer/agents) installed for GitHub Copilot (DAG authoring, testing, debugging, and general Airflow guidance). |
| `.github/workflows/ci.yml` | Main [GitHub Actions](https://docs.github.com/en/actions) CI workflow for Ruff, pytests, Copilot review requests, and Copilot/agent setup checks. |
| `.github/workflows/otto-review.yml` | [Otto](https://astronomer.io/otto)-powered pull request review workflow. It calls Astronomer's official [Otto review GitHub Action](https://github.com/astronomer/otto-review-action). |
| `.github/copilot-instructions.md` | Repository instructions that GitHub Copilot loads automatically. |
| `.github/prompts/astronomer-airflow-review.prompt.md` | A reusable prompt for asking Copilot to review Airflow changes using the Astronomer skills. |
| `skills-lock.json` | Manifest recording which Astronomer skills are installed and where they came from (see [Understanding the AI Pieces](#understanding-the-ai-pieces)). |
| `Dockerfile` | [Astro Runtime](https://www.astronomer.io/docs/astro/runtime-image-architecture) image used for local development and CI DAG tests. |
| `requirements.txt` | Python dependencies for the Astro project. |
| `airflow_settings.yaml` | Local Airflow connections, variables, and pools for development. |

## Understanding the AI Pieces

If you are new to AI coding tools, this section explains in plain language what each AI-related part does. There are two distinct kinds of AI here: **GitHub Copilot with the agent skills** (which read files in this repo as background knowledge) and **Otto** (a separate, hosted reviewer that runs in CI).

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

> **Note on the `af` CLI.** The skill files include example commands that start with `af` (for example, `af runs trigger-wait`). `af` is an optional command-line tool for operating a *live* Airflow instance. GitHub Copilot does **not** run these commands — it only reads the skills as guidance — so you do not need to install `af` for the Copilot review to work.

### What is Otto?

[Otto](https://astronomer.io/otto) is Astronomer's **hosted** AI agent. Unlike Copilot and the skills above — which run through GitHub or your editor and only read files — Otto runs inside CI (via the [Astro CLI](https://www.astronomer.io/docs/astro/cli/overview)) and calls Astronomer's LLM gateway to produce a full pull request review.

Because Otto is a hosted Astronomer service, it is the one component that requires an **Astronomer account**: an organization, an org-scoped API token, and LLM gateway access (provided as the `ASTRO_API_TOKEN` and `ASTRO_ORGANIZATION` secrets described in [Otto Pull Request Review](#otto-pull-request-review)). If you do not have an Astronomer account, use the Otto-free branch described above; everything else still works with GitHub Copilot alone.

### How the pieces fit together

1. `.github/copilot-instructions.md` is loaded **automatically** by Copilot for every suggestion and review in this repo. It sets the project's ground rules (lightweight DAG parsing, use connections not hardcoded secrets, prefer TaskFlow, and so on).
2. `.github/prompts/astronomer-airflow-review.prompt.md` is a prompt you can invoke in Copilot Chat to ask for a focused Airflow review that uses the skills.
3. The skills in `.agents/skills/` provide the deeper, topic-specific knowledge those instructions and prompts point to.
4. Separately, the Otto workflow (`.github/workflows/otto-review.yml`) runs the hosted Otto reviewer in CI and posts its review back to the pull request.

## CI/CD Example

The main CI workflow is `.github/workflows/ci.yml`. It runs on pull requests and pushes to `main`.

### 1. Ruff

The `Ruff` job intentionally runs two separate commands:

```bash
uvx ruff check dags tests .astro
uvx ruff check --select AIR dags
```

The first command runs [Ruff](https://docs.astral.sh/ruff/)'s general Python linting rules across DAGs, tests, and Astro-generated parse checks.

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

### 4. GitHub Copilot PR Review

The `Request Copilot review` job requests GitHub Copilot's native pull request review on eligible PRs.

The job runs only for non-draft pull requests from the same repository. Forked PRs are skipped because review workflows that use repository permissions should not run untrusted fork code with elevated access.

If Copilot code review is not enabled for the repository or organization, the job emits a GitHub Actions warning instead of failing the full CI pipeline.

### 5. Astronomer Agents For Copilot

The `Verify Copilot/Astronomer agent setup` job verifies that the repository includes the files needed for Copilot to use Astronomer's Airflow guidance:

- `.agents/skills/airflow/SKILL.md`
- `.agents/skills/authoring-dags/SKILL.md`
- `.agents/skills/testing-dags/SKILL.md`
- `.agents/skills/debugging-dags/SKILL.md`
- `.github/copilot-instructions.md`
- `.github/prompts/astronomer-airflow-review.prompt.md`

The [Astronomer agents repository](https://github.com/astronomer/agents) provides reusable skills and [MCP](https://modelcontextprotocol.io/) tooling for data engineering workflows. For GitHub Copilot, the skills are installed into `.agents/skills/` so Copilot can use them as repository context.

To review a pull request with Copilot and Astronomer's Airflow guidance, use the prompt in:

```text
.github/prompts/astronomer-airflow-review.prompt.md
```

That prompt tells Copilot to review the PR using Astronomer's Airflow authoring, testing, and debugging guidance.

## Otto Pull Request Review

The separate workflow `.github/workflows/otto-review.yml` runs [Otto](https://astronomer.io/otto) as an automated PR reviewer using Astronomer's official [Otto review GitHub Action](https://github.com/astronomer/otto-review-action) (see the [Otto code review docs](https://www.astronomer.io/docs/astro/otto-code-review)).

Earlier versions of this project drove Otto with a set of hand-written shell and Python scripts under `.github/otto-review/scripts/`. That is no longer necessary: the official action bundles all of that logic, so the entire workflow is now a single step:

```yaml
name: Otto PR Review

on:
  pull_request:
    types: [opened, synchronize, reopened, ready_for_review]

permissions:
  contents: read
  pull-requests: write

jobs:
  review:
    runs-on: ubuntu-latest
    steps:
      - name: Otto Review
        uses: astronomer/otto-review-action@v0.2.0
        with:
          astro-api-token: ${{ secrets.ASTRO_API_TOKEN }}
          astro-organization: ${{ secrets.ASTRO_ORGANIZATION }}
```

On eligible pull requests, the action:

1. Checks out the PR code with full history.
2. Installs the [Astro CLI](https://www.astronomer.io/docs/astro/cli/overview) and verifies it bundles Otto with the `reviewer` persona.
3. Gathers PR metadata, the base..head diff, and the existing conversation context.
4. Runs [`astro otto`](https://astronomer.io/otto) with `--persona reviewer`.
5. Posts Otto's review back to the pull request: a sticky summary comment, inline comments with commit suggestions where a fix is available, and a merge-gating verdict of `approve`, `comment`, or `request_changes`.

On re-runs (each push), the action edits its existing comments in place rather than re-posting duplicates.

The version committed here adds a few production-friendly guards around that single step — it skips draft PRs and PRs from forks (forked PRs cannot safely access repository secrets), sets a `concurrency` group so a rapid series of pushes does not review outdated commits, and applies a job timeout.

### Optional inputs

The action accepts optional inputs under `with:` to tune its behavior, including `model` (override the model), `allowed-tools` (customize the read-only tool allowlist), `max-diff-lines` (truncate large diffs, default `50000`), `dry-run` (post comments without a merge-gating verdict), and `resolve-token` (a PAT/App token so Otto can resolve review threads it considers addressed). See the [action's input documentation](https://github.com/astronomer/otto-review-action#inputs) for the full list.

### Required GitHub Secrets

The Otto review workflow requires these repository secrets:

```bash
gh secret set ASTRO_API_TOKEN --body '<your-org-scoped-astro-api-token>'
gh secret set ASTRO_ORGANIZATION --body '<your-astro-organization-id>'
```

`ASTRO_API_TOKEN` should be an [Astronomer](https://www.astronomer.io/) organization-scoped API token with LLM gateway access. `ASTRO_ORGANIZATION` is the Astronomer organization ID.

## Why This Matters

Airflow projects are production software. DAG mistakes can cause scheduler slowdowns, accidental backfills, leaked credentials, duplicate DAG IDs, or non-idempotent data writes.

This repository shows how to combine deterministic CI checks with AI-assisted review:

- [Ruff](https://docs.astral.sh/ruff/) catches fast syntax/style issues and Airflow-specific [`AIR` rule](https://docs.astral.sh/ruff/rules/#airflow-air) violations.
- [Pytest](https://docs.pytest.org/) catches repeatable Airflow best-practice violations with Astronomer's [`best_practices_pytests`](https://github.com/astronomer/best_practices_pytests).
- [Copilot](https://github.com/features/copilot) provides native PR review and uses [Astronomer agent skills](https://github.com/astronomer/agents) for contextual developer assistance.
- [Otto](https://astronomer.io/otto) provides an automated Airflow-aware PR review.

Together, these checks create a practical feedback loop for data engineering teams building on [Astro](https://www.astronomer.io/docs/astro) and [Apache Airflow](https://airflow.apache.org/).
