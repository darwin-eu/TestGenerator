
<!-- README.md is generated from README.Rmd. Please edit that file -->

# TestGenerator

<!-- badges: start -->

[![R-CMD-check](https://github.com/darwin-eu/TestGenerator/actions/workflows/R-CMD-check.yaml/badge.svg)](https://github.com/darwin-eu/TestGenerator/actions/workflows/R-CMD-check.yaml)
[![codecov](https://codecov.io/github/darwin-eu/TestGenerator/branch/main/graph/badge.svg)](https://app.codecov.io/github/darwin-eu/TestGenerator?branch=main)
[![CRAN
status](https://www.r-pkg.org/badges/version/TestGenerator)](https://CRAN.R-project.org/package=TestGenerator)
[![PostgreSQL
Test](https://github.com/darwin-eu-dev/TestGenerator/actions/workflows/postgresql-test.yml/badge.svg)](https://github.com/darwin-eu-dev/TestGenerator/actions/workflows/postgresql-test.yml)
[![SQL Server
Test](https://github.com/darwin-eu-dev/TestGenerator/actions/workflows/sqlserver-test.yml/badge.svg)](https://github.com/darwin-eu-dev/TestGenerator/actions/workflows/sqlserver-test.yml)
[![Databricks
Test](https://github.com/darwin-eu-dev/TestGenerator/actions/workflows/databricks-test.yml/badge.svg)](https://github.com/darwin-eu-dev/TestGenerator/actions/workflows/databricks-test.yml)
<!-- badges: end -->

Did my cohort pick the correct number of patients? Am I calculating an
intersection in the right way? Is that the expected value for treatment
duration? It only takes one incorrect parameter to get incoherent
results in a pharmacoepidemiological study, and testing calculations on
huge, complex databases is very challenging.

That is where TestGenerator can help: it lets you push a small set of
synthetic patient data into a blank CDM reference with a complete
vocabulary. You can then use this controlled implementation to test
specific calculations before running them on a large, complex database.

This package is based on the unit tests written for the [Erasmus MC
Ranitidine
Study](https://github.com/mi-erasmusmc/RanitidineStudy/blob/master/unitTesting_README.md).

## Installation

Install the released version from CRAN:

``` r
install.packages("TestGenerator")
```

## Basic workflow

TestGenerator starts from a small patient dataset. If you have an
`OPENAI_API_KEY`, you can easily generate a set of synthetic patients
with [PatientGenerator](https://github.com/OHDSI/PatientGenerator).

You can also write manually a test set using an Excel workbook, with one
sheet per OMOP-CDM table, or load a folder of CSV files, each file
representing a table (such as the
[MIMIC-IV](https://physionet.org/content/mimiciv/3.1/)).

For help creating an Excel input from scratch, see the [start from a
Blank Excel
Template](https://darwin-eu.github.io/TestGenerator/articles/gettingStarted.html#start-from-a-blank-excel-template)
section of the website.

From here, use `TestGenerator::readPatients()` to convert the data into
a JSON file, which becomes an OMOP-CDM representation of your synthetic
test patients.

``` r
TestGenerator::readPatients(
  filePath = "inst/extdata/icu_sample_population.xlsx",
  testName = "icu_sample",
  cdmVersion = "5.4"
)
```

TestGenerator is meant to be used with the `testthat` package. The JSON
representation of your patients will be saved by default in the tests
folder at `testthat::test_path("testCases")`.

You can also read Excel and CSV data directly:

``` r
TestGenerator::readPatients.xl(
  filePath = "inst/extdata/icu_sample_population.xlsx",
  testName = "icu_sample",
  cdmVersion = "5.4"
)

TestGenerator::readPatients.csv(
  filePath = "inst/extdata/icu_sample_population_csv",
  testName = "icu_sample",
  cdmVersion = "5.4",
  reduceLargeIds = FALSE
)
```

## Create a test CDM reference

Use `patientsCDM()` to load a test set in JSON format into a blank
OMOP-CDM reference. By default, this creates a local DuckDB CDM with the
small patient population and the vocabulary needed for testing.

``` r
cdm <- TestGenerator::patientsCDM(
  testName = "icu_sample",
  cdmVersion = "5.4"
)
```

TestGenerator looks for the JSON file in `tests/testthat/testCases`, or
you can use the `pathJson` parameter to define a custom location.

## Use it in a package test

The most useful workflow is to save your JSON test cases in
`tests/testthat/testCases`, build a CDM inside a `testthat` function and
define your expectations.

``` r

testthat::test_that("cohort construction returns the expected patients", {

  cdm <- TestGenerator::patientsCDM(
    cdmVersion = "5.4"
  )

  withr::defer(
    DBI::dbDisconnect(
      CDMConnector::cdmCon(cdm),
      shutdown = TRUE
      )
  )

  cohort_set <- CDMConnector::readCohortSet(
    system.file(
      "extdata",
      "test_cohorts",
      package = "TestGenerator"
      )
  )

  cdm <- CDMConnector::generateCohortSet(
    cdm = cdm,
    cohortSet = cohort_set,
    name = "test_cohorts"
  )

  result <- cdm[["test_cohorts"]] |>
    dplyr::collect()

  testthat::expect_equal(
    sort(unique(result$subject_id)),
    c(1, 2, 4, 5, 6, 7)
  )
})
```

The exact expectation should come from the micro-population you
designed. Good tests usually check subject counts, inclusion or
exclusion rules, cohort dates, or treatment durations that are easy to
verify by hand.
