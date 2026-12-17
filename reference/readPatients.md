# Converts a sample of patients into Unit Testing Definition JSON file.

Converts a sample of patients into Unit Testing Definition JSON file.

## Usage

``` r
readPatients(
  filePath = NULL,
  testName = "test",
  outputPath = NULL,
  cdmVersion = "5.4",
  extraTable = FALSE
)
```

## Arguments

- filePath:

  Path to an Excel workbook, a CSV file or a directory of CSV files.

- testName:

  A name of the test population in character.

- outputPath:

  Path of the output file, if NULL, a folder will be created in the
  project folder inst/testCases.

- cdmVersion:

  cdm version, default "5.4".

- extraTable:

  Names of permitted custom tables. FALSE (default) accepts only OMOP
  tables. TRUE is shorthand for "pregnancy".

## Value

A JSON file with sample patients inside the project directory.

## Examples

``` r
filePath <- system.file("extdata", "testPatientsRSV.xlsx", package = "TestGenerator")
readPatients(filePath = filePath, outputPath = tempdir())
#> ✔ Unit Test Definition Created Successfully: 'test'
```
