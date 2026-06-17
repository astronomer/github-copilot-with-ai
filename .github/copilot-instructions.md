# GitHub Copilot Instructions

This is an Astro project running Apache Airflow on Astronomer Runtime.

When reviewing or generating code in this repository:

- Use the Astronomer Airflow skills in `.agents/skills/` for DAG authoring, testing, and debugging guidance.
- Keep DAG files lightweight at parse time: no network calls, database calls, or expensive computation at module import.
- Prefer Airflow connections and variables over hardcoded credentials or environment-specific values.
- Prefer deterministic, idempotent task behavior based on Airflow run context instead of wall-clock time.
- For Python task logic, prefer TaskFlow `@task` functions unless an operator's configuration surface is needed.
- Before approving DAG changes, check whether the relevant Ruff checks and DAG best-practice pytests should catch the pattern.

The skills in `.agents/skills/` are guidance you read as context. The `af` CLI commands they show are for operating a live Airflow instance and are optional — they are not required for you to apply this guidance, and nothing in this repository depends on Astronomer's Otto agent.
