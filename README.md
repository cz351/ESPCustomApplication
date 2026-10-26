# ESPCustomApplication database definitions

Definition-only snapshot of `ESPCustomApplication` on SQL Server
`192.168.18.140,1433` (`SPDCDMSDBDV1\SANDBOXOT_SQL`), exported on
2026-10-26 from SQL Server 2019 (15.0.4470.1).

## Layout

Each SQL file defines one schema, table, stored procedure, or function.

| Directory | Files | Contents |
| --- | ---: | --- |
| `database/Schemas` | 5 | Four custom schemas (`esp`, `opentext`, `pingar`, `srp`) and a guarded definition for the existing `dbo` schema |
| `database/Tables` | 26 | Application tables, including indexes, keys, defaults, constraints, collations, and extended properties |
| `database/StoredProcedures` | 44 | Application stored procedures |
| `database/Functions` | 1 | Application function |

Object filenames use `schema.object.sql`; schema filenames use `schema.sql`.
Procedure and function source text is preserved from `sys.sql_modules`, with
the recorded `ANSI_NULLS` and `QUOTED_IDENTIFIER` settings prepended. Tables
are scripted with SQL Server Management Objects (SMO) targeting SQL Server
2019. Schema scripts retain the source owner (`dbo`).

## Deployment

Use a SQL Server client that recognizes `GO` batch separators, such as SSMS
or `sqlcmd`. Each file explicitly selects `[ESPCustomApplication]`; create
that database separately before running these scripts. Table storage uses
the `PRIMARY` filegroup.

1. Run the schema scripts.
2. Run the table scripts. The source database has no foreign keys, so table
   scripts do not require a foreign-key dependency order.
3. Provision any required objects outside this export's scope, then run the
   function script and stored procedure scripts in dependency order.

Table and module scripts are creation scripts, not idempotent migrations.
Do not run them over existing objects without an appropriate deployment
plan. These files were not executed against the source database.

## Scope and prerequisites

Only user-defined schemas and application tables, stored procedures, and
functions are included. System schemas, database roles, and the built-in
`guest` schema are excluded. Nine SQL Server diagram-support objects marked
with `microsoft_database_tools_support` are also excluded: `dbo.sysdiagrams`,
seven `dbo.sp_*diagram*` procedures, and `dbo.fn_diagramobjects`.

This is not a full database backup or a complete environment deployment.
It contains no table data, database creation/settings, logins, users,
permissions, SQL Agent jobs, or views. In particular, the existing view
`esp.projectjob_transactiondetail_latest` is outside the requested scope.
Provision it separately if required by the application. Stored module
dependencies also reference the `OTCS` and `Workspace` databases; those
databases and their required objects must be available separately. Dynamic
SQL can introduce additional runtime dependencies not visible in catalog
dependency metadata.

Export used only metadata reads and definition scripting. TLS encryption
remained enabled; the approved certificate-validation exception was scoped
to the export connections, with no machine trust or credential-store
changes. Credentials and connection helpers are not included in this repo.
