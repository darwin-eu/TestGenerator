# \`updateVocab()\` will use an empty cdm and update the vocabulary tables

\`updateVocab()\` will use an empty cdm and update the vocabulary tables

## Usage

``` r
updateVocab(vocabPath, cdmVersion = "5.4")
```

## Arguments

- vocabPath:

  Name of duckdb vocabulary file

- cdmVersion:

  "5.4" or "5.3" supported in character

## Value

The path to the updated vocabulary ZIP file in `TESTGENERATOR_DIR`.

## Details

The function performs the following steps:

1.  Downloads or searches locally an empty cdm to a temp folder

2.  Asserts and loads vocabulary tables from the provided `vocabPath` in
    csv format

3.  Replaces vocabulary .parquet files in the unzipped empty cdm

4.  Zips empty cdm with empty vocabulary to the TESTGENERATOR_DIR
    location

## Examples

``` r
if (FALSE) { # \dontrun{
# Ensure your vocabulary files are in the specified folder
cdm <- updateVocab(
   vocabPath = "~/vocabulary_folder",
   cdmVersion = "5.4"
)
} # }
```
