# Changelog

## TestGenerator 0.9.1

- [`downloadTestData()`](https://darwin-eu.github.io/TestGenerator/reference/downloadTestData.md)
  reports unavailable or invalid MIMIC-IV archives and preserves cached
  data. The CRAN tests run without PhysioNet.

- [`patientsCDM()`](https://darwin-eu.github.io/TestGenerator/reference/patientsCDM.md)
  exposes CDM 5.4 episodes and event links and preserves `note_nlp`
  offsets.

- TestGenerator validates Excel, CSV and JSON data against the selected
  CDM version while allowing partial records and null values.

- [`readPatients()`](https://darwin-eu.github.io/TestGenerator/reference/readPatients.md)
  accepts individual CSV files and directories. CSV imports retain
  sparse numeric values.

- `extraTable` accepts named custom tables during import and CDM
  loading.

- Example workbooks use CDM 5.4 fields and preserve ICU visit data.

- CRAN submissions include the package and reverse dependency results
  from the release checks.

## TestGenerator 0.9.0

CRAN release: 2026-12-12

- [`patientsCDM()`](https://darwin-eu.github.io/TestGenerator/reference/patientsCDM.md)
  gains `keepConcepts` and `includeDescendants` to keep extra concepts
  (e.g. the concept sets of the cohorts under test) when the vocabulary
  is trimmed for remote databases. Concepts are resolved with
  [`omopgenerics::validateConceptSetArgument()`](https://darwin-eu.github.io/omopgenerics/reference/validateConceptSetArgument.html)
  against the full vocabulary, and their descendants, ancestors and
  “Maps to” targets are kept. The micro-population JSON is not modified.

- Release checks now run the pregnancy cohort on local Spark SQL.

- Tests release each temporary DuckDB file after use.

- PostgreSQL tests verify that disabling vocabulary trimming preserves
  unrelated concepts.

## TestGenerator 0.8.0

CRAN release: 2026-05-26

- Fixed missing `cdm_schema` attribute in `cdm_reference` when using
  remote databases (e.g., SQL Server).

- Implemented dynamic, unique schema names (prefixed with
  `cdm_testgenerator_`) to prevent database collisions.

- Fixed
  [`patientsCDM()`](https://darwin-eu.github.io/TestGenerator/reference/patientsCDM.md)
  to ensure the correct remote CDM reference is returned during the
  injection process.

- Added regression tests to verify `cdm_schema` attribute presence and
  `CohortConstructor` compatibility on SQL Server.

- Removed `DARWIN_` prefix from environment variables to run tests on
  SQL Server and Postgres.

## TestGenerator 0.7.0

CRAN release: 2026-04-30

- Support for PostgreSQL as a DBMS in
  [`patientsCDM()`](https://darwin-eu.github.io/TestGenerator/reference/patientsCDM.md)

- Added `RPostgres` to `Imports`

- Added
  [`skip_on_cran()`](https://testthat.r-lib.org/reference/skip.html) to
  several tests to avoid network dependencies during `R CMD check`

- Updated `.gitignore` and `.Rbuildignore`

## TestGenerator 0.6.0

CRAN release: 2026-04-16

- Support other database types next to duckdb: sqlserver and databricks

- Remove dependency on arrow

- [`generateTestTables()`](https://darwin-eu.github.io/TestGenerator/reference/generateTestTables.md)
  creates the most common used tables in the Excel sheet by default

## TestGenerator 0.5.0

CRAN release: 2026-01-14

- Support cdm version 5.4, this requires the latest version of
  CDMConnector

## TestGenerator 0.4.0

CRAN release: 2025-05-27

- Extra tables can be added through
  [`readPatients.xl()`](https://darwin-eu.github.io/TestGenerator/reference/readPatients.xl.md),
  that table then is pushed to “other tables” in the CDM reference using
  [`patientsCDM()`](https://darwin-eu.github.io/TestGenerator/reference/patientsCDM.md).

## TestGenerator 0.3.3

CRAN release: 2024-11-08

- `generateTestTable()` creates an Excel file with sheets that
  correspond to OMOP-CDM tables.

- [`patientsCDM()`](https://darwin-eu.github.io/TestGenerator/reference/patientsCDM.md)
  now accepts `cdmName` as argument to allow for custom cdm name.

- `getEmptyCDM()` returns an empty cdm object.

## TestGenerator 0.3.2

- Fixed bug related to empty tables pushed to the duckdb CDM.

## TestGenerator 0.3.1

CRAN release: 2024-05-28

- [`readPatients()`](https://darwin-eu.github.io/TestGenerator/reference/readPatients.md)
  now has a parameter to select either Excel or CSV files as an input.

- [`readPatients.xl()`](https://darwin-eu.github.io/TestGenerator/reference/readPatients.xl.md)
  and `readPatients.csv` are also exported functions for convenience.

- [`graphCohort()`](https://darwin-eu.github.io/TestGenerator/reference/graphCohort.md)
  provides a visualisation of cohort timelines.

- JSON files are saved in the testthat/testCases folder as default for
  better test self-containment.

- Tested with MIMIC database.

## TestGenerator 0.2.5

CRAN release: 2024-02-01

- Using omopgenerics for checking Excel data.

## TestGenerator 0.2.4

- Updated DESCRIPTION.

## TestGenerator 0.2.3

- Updated examples.

## TestGenerator 0.2.2

- Updated messages in functions.

## TestGenerator 0.2.1

- Updated documentation and vignette explaining sample data.

## TestGenerator 0.2.0

- Initial CRAN submission.

## TestGenerator 0.1.0

- Tests passed and finishes documentation.
