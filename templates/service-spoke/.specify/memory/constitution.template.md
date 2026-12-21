# {{SERVICE_NAME}} local constitution

## Inheritance

This constitution extends the global constitution of `{{ORG}}/product-{{PRODUCT_NAME}}-home`
(`constitution.md`). Where they conflict, the global constitution wins. Rules here may only add constraints.

## Tech Stack

- _Language and version, framework, database, runtime (e.g. Python 3.12, FastAPI, Pydantic v2, PostgreSQL 16)._

## Approved Libraries

- _Libraries agents may add without asking. Anything else needs a human decision recorded in plan.md._

## Forbidden Patterns

- _e.g. raw SQL string building, `print` for logging, broad `except Exception`, network calls in unit tests._

## CLI Gates

Every command below must exit 0 before a PR is opened. One command per line; agents and CI run them in order.

```cli-gates
echo "replace with real gates, e.g. ruff check ."
```

## Contract Export

Gate C compares the service's API with the locked hub contract. The command below must print the service's
current OpenAPI document (JSON or YAML) to stdout, generated from the code, without starting a server.

```contract-export
echo "replace with e.g. python -c 'import json; from my_service.main import app; print(json.dumps(app.openapi()))'"
```
