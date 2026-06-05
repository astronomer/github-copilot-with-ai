---
description: Review Astro/Airflow changes with Astronomer's Airflow agent skills
---

Review this pull request as an Astro/Airflow code reviewer.

Use the Astronomer agent skills installed in `.agents/skills/`, especially:

- `.agents/skills/airflow/SKILL.md`
- `.agents/skills/authoring-dags/SKILL.md`
- `.agents/skills/testing-dags/SKILL.md`
- `.agents/skills/debugging-dags/SKILL.md`

Focus on:

- DAG parse-time safety and scheduler performance
- Idempotency and retry safety
- Airflow 3 / Astro Runtime compatibility
- Secrets handling through connections, variables, or secret backends
- Whether tests from `tests/test_*.py` cover the changed DAG behavior
- Whether the CI checks in `.github/workflows/ci.yml` are sufficient for the change

Return actionable review comments only. If the change is safe and covered by CI, say so clearly.
