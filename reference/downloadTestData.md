# Download Test Data Files

Download Test Data Files

## Usage

``` r
downloadTestData(
  datasetName = "empty_cdm_54_v20260227",
  pathToData = Sys.getenv("TESTGENERATOR_DIR"),
  overwrite = FALSE
)
```

## Arguments

- datasetName:

  The data set name. Available sets can be retrieved from
  \`TestGenerator::availableTestData()\`

- pathToData:

  The path where the test data will be stored

- overwrite:

  Control whether the existing archive file will be overwritten should
  it already exist.

## Value

Invisibly returns the archive path on success or \`NULL\` if an existing
archive was kept. If the optional MIMIC-IV demo is unavailable or its
archive is invalid, reports the problem and invisibly returns \`NULL\`.

## Examples

``` r
if (FALSE) { # \dontrun{
downloadTestData(pathToData = tempdir())
} # }
```
