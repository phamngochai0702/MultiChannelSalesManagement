# Multi-channel Sales Management System

A basic, database-only sales management project for MySQL 8.x. It models website and physical-store sales, customers, products, orders, payments, warehouses, and current inventory. No frontend or backend application is included.

## Project contents

- [`docs/project_report.md`](docs/project_report.md) — consolidated project report.
- [`docs/requirements/requirements.md`](docs/requirements/requirements.md) — business scope and requirements.
- [`docs/diagrams/`](docs/diagrams/) — conceptual ERD, logical schema, and physical schema, each with an editable Draw.io source and PNG export.
- [`docs/requirements/relational_schema.md`](docs/requirements/relational_schema.md) — relational model and constraints.
- [`docs/requirements/normalization.md`](docs/requirements/normalization.md) — 1NF, 2NF, and 3NF analysis.
- [`database/`](database/) — database creation, table, constraint, seed, and query scripts.
- [`docs/testing/`](docs/testing/) — test cases, execution checklist, and runtime validation report.

## MySQL setup

Use MySQL 8.0.16 or later; the project was validated against MySQL 8.0.46. Run the scripts against a new or explicitly disposable schema, in this order:

1. `database/01_create_database.sql`
2. `database/02_create_tables.sql`
3. `database/05_constraints.sql`
4. `database/03_insert_data.sql` — **run once only**
5. `database/04_queries.sql`

Run `05_constraints.sql` as a complete script so the client handles its `DELIMITER` directives. The `sp_place_order` procedure manages its own transaction; call it outside a caller-managed transaction.

The seed script is not idempotent. Do not rerun it against the populated schema. Do not drop or reset a schema containing data you need to keep.

For detailed test prerequisites and the evidence behind the recorded results, see [`docs/testing/runtime_validation_report.md`](docs/testing/runtime_validation_report.md). TC-01–TC-12 have local Workbench evidence; TC-13–TC-22 are recorded as passed based on the project team's report, without individual outputs attached.
