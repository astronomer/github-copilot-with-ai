# GitHub Copilot With Astronomer AI

This repository is an educational [Astro](https://www.astronomer.io/docs/astro) project for demonstrating how [GitHub Copilot](https://github.com/features/copilot) can be paired with Astronomer's AI products and [Apache Airflow](https://airflow.apache.org/)-specific quality checks.

The project starts from a blank [`astro dev init`](https://www.astronomer.io/docs/astro/cli/astro-dev-init) scaffold and adds a simple CI/review pipeline that shows five ideas:

1. Use [Ruff](https://docs.astral.sh/ruff/) for both general Python linting and Airflow-specific [`AIR` rules](https://docs.astral.sh/ruff/rules/#airflow-air).
2. Use Astronomer's [`best_practices_pytests`](https://github.com/astronomer/best_practices_pytests) suite to validate DAG authoring patterns.
3. Request GitHub Copilot's native PR review from CI.
4. Install [Astronomer's agent skills](https://github.com/astronomer/agents) so GitHub Copilot has Airflow-aware review guidance.
5. Run [Otto](https://astronomer.io/otto) as an automated pull request reviewer.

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
| `.agents/skills/` | [Astronomer agent skills](https://github.com/astronomer/agents) installed for GitHub Copilot. |
| `.github/workflows/ci.yml` | Main [GitHub Actions](https://docs.github.com/en/actions) CI workflow for Ruff, pytests, Copilot review requests, and Copilot/agent setup checks. |
| `.github/workflows/otto-review.yml` | [Otto](https://astronomer.io/otto)-powered pull request review workflow. |
| `.github/copilot-instructions.md` | Repository instructions that guide GitHub Copilot. |
| `.github/prompts/astronomer-airflow-review.prompt.md` | Prompt for asking Copilot to review Airflow changes using Astronomer guidance. |
| `.github/otto-review/scripts/` | Helper scripts used by the Otto PR review workflow. |
| `Dockerfile` | [Astro Runtime](https://www.astronomer.io/docs/astro/runtime-image-architecture) image used for local development and CI DAG tests. |
| `requirements.txt` | Python dependencies for the Astro project. |
| `airflow_settings.yaml` | Local Airflow connections, variables, and pools for development. |

## CI/CD Example

The main CI workflow is `.github/workflows/ci.yml`. It runs on pull requests and pushes to `main`.

### 1. Ruff

The `Ruff` job intentionally runs two separate commands:

```bash
uvx ruff check dags tests .astro .github/otto-review/scripts
uvx ruff check --select AIR dags
```

The first command runs [Ruff](https://docs.astral.sh/ruff/)'s general Python linting rules across DAGs, tests, Astro-generated parse checks, and Otto review helper scripts.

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

The separate workflow `.github/workflows/otto-review.yml` runs [Otto](https://astronomer.io/otto) as an automated PR reviewer.

On eligible pull requests, the workflow:

1. Checks out the PR code.
2. Installs the [Astro CLI](https://www.astronomer.io/docs/astro/cli/overview).
3. Confirms the Astro CLI includes Otto with `--persona` support.
4. Gathers PR metadata, diff, and existing conversation context.
5. Builds a focused review prompt.
6. Runs [`astro otto`](https://astronomer.io/otto) with `--persona reviewer`.
7. Posts Otto's review back to the pull request.

The workflow intentionally skips draft PRs and PRs from forks. Forked PRs cannot safely access repository secrets.

### Required GitHub Secrets

The Otto review workflow requires these repository secrets:

```bash
gh secret set ASTRO_API_TOKEN --body '<your-org-scoped-astro-api-token>'
gh secret set ASTRO_ORGANIZATION --body '<your-astro-organization-id>'
```

`ASTRO_API_TOKEN` should be an [Astronomer](https://www.astronomer.io/) organization-scoped API token with LLM gateway access. `ASTRO_ORGANIZATION` is the Astronomer organization ID.

## Local Development

Start local Airflow with the [Astro CLI](https://www.astronomer.io/docs/astro/cli/overview):

```bash
astro dev start
```

The local Airflow UI opens at:

```text
http://localhost:8080
```

Run the fast local checks with:

```bash
uvx ruff check dags tests .astro .github/otto-review/scripts
uvx ruff check --select AIR dags
uvx --with pytest pytest -q tests/test_*.py
```

Run the same style of containerized test used in CI with Docker running:

```bash
docker build -t astro-dag-tests .
docker run --rm \
  -v "$PWD":/usr/local/airflow \
  -w /usr/local/airflow \
  astro-dag-tests \
  bash -lc "python -m pip install pytest && pytest -q tests"
```

## Why This Matters

Airflow projects are production software. DAG mistakes can cause scheduler slowdowns, accidental backfills, leaked credentials, duplicate DAG IDs, or non-idempotent data writes.

This repository shows how to combine deterministic CI checks with AI-assisted review:

- [Ruff](https://docs.astral.sh/ruff/) catches fast syntax/style issues and Airflow-specific [`AIR` rule](https://docs.astral.sh/ruff/rules/#airflow-air) violations.
- [Pytest](https://docs.pytest.org/) catches repeatable Airflow best-practice violations with Astronomer's [`best_practices_pytests`](https://github.com/astronomer/best_practices_pytests).
- [Copilot](https://github.com/features/copilot) provides native PR review and uses [Astronomer agent skills](https://github.com/astronomer/agents) for contextual developer assistance.
- [Otto](https://astronomer.io/otto) provides an automated Airflow-aware PR review.

Together, these checks create a practical feedback loop for data engineering teams building on [Astro](https://www.astronomer.io/docs/astro) and [Apache Airflow](https://airflow.apache.org/).
