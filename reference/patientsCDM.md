# Pushes test population into a blank CDM.

Pushes test population into a blank CDM.

## Usage

``` r
patientsCDM(
  pathJson = NULL,
  testName = NULL,
  cdmVersion = "5.4",
  vocabulary = "v20260227_complete",
  trimming = TRUE,
  keepConcepts = NULL,
  includeDescendants = TRUE,
  cdmName = NULL,
  dbms = "duckdb",
  writeSchema = NULL,
  extraTable = "pregnancy"
)
```

## Arguments

- pathJson:

  Directory where the sample populations in json are located. If NULL,
  gets the default inst/testCases directory.

- testName:

  Name of the sample population JSON file. If NULL it will push the
  first sample population in the testCases directory.

- cdmVersion:

  cdm version, default "5.4".

- vocabulary:

  It defaults to the most complete version of the vocabulary from
  ATHENA. Other standard vocabularies can be selected such the default
  vocabulary from ATHENA "v20260227" or "cancermodifier_omopgenomic".
  Also it accepts a path to a folder to a custom vocabulary downloaded
  from ATHENA and a local empty cdm with this vocabulary will be added
  to the TESTGENERATOR_DIR folder.

- trimming:

  If TRUE, the vocabulary will be trimmed if a DBMS different to duckdb
  is selected. Trimming keeps the concepts used by the test patients and
  their ancestors, plus any concepts given in \`keepConcepts\`.

- keepConcepts:

  Extra concepts to keep when trimming the vocabulary, for example the
  concepts used in the cohort definitions under test that do not (yet)
  appear in the test patients. It accepts anything supported by
  \`omopgenerics::validateConceptSetArgument()\`: a numeric vector of
  concept ids, a (named) list of concept ids, a \`codelist\`, a
  \`codelist_with_details\` or a \`concept_set_expression\` (e.g. from
  \`CodelistGenerator\` or
  \`omopgenerics::importConceptSetExpression()\`). The concepts are
  resolved against the full vocabulary before trimming, and their "Maps
  to" targets and ancestors are also kept. Only used when \`trimming =
  TRUE\` and \`dbms\` is not "duckdb". Default NULL.

- includeDescendants:

  If TRUE (default), the descendants of the concepts in \`keepConcepts\`
  are also kept. Ignored for \`concept_set_expression\` inputs, which
  use their own \`descendants\` flags.

- cdmName:

  Name of the cdm, default NULL.

- dbms:

  Database management system to use. One of "duckdb", "databricks",
  "sqlserver" or "postgresql". Default is "duckdb" which creates a local
  DuckDB CDM. For remote databases the function creates the CDM locally,
  trims the vocabulary, uploads to a new schema on the remote database,
  and returns the remote CDM reference. Remote databases require
  environment variables to be set. Call
  [`usethis::edit_r_environ()`](https://usethis.r-lib.org/reference/edit.html)
  to set them.

- writeSchema:

  Optional schema name to use on the remote database. If NULL (default),
  a unique schema is created automatically. Only used when `dbms` is not
  "duckdb".

- extraTable:

  Names of permitted custom tables. Defaults to "pregnancy" for existing
  test definitions. Use FALSE to allow only OMOP tables.

## Value

A CDM reference object with a sample population.

## Examples

``` r
if (FALSE) { # \dontrun{
filePath <- system.file("extdata", "testPatientsRSV.xlsx", package = "TestGenerator")
TestGenerator::readPatients(filePath = filePath, outputPath = tempdir())
cdm <- TestGenerator::patientsCDM(pathJson = tempdir(), testName = "test")
duckdb::duckdb_shutdown(duckdb::duckdb())
} # }
```
