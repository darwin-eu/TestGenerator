connectEmptyCdm <- function(
  emptyCdmName,
  cdmVersion = "5.4"
) {
  if (!dir.exists(Sys.getenv("TESTGENERATOR_DIR"))) {
    cli::cli_abort(
      "Set the `TESTGENERATOR_DIR` environment variable in your .Renviron file."
    )
  }
  rlang::check_installed("duckdb")
  checkmate::assertChoice(
    emptyCdmName,
    choices = c(
      "empty_cdm_54_v20260227",
      availableLocalVocabs()
    )
  )
  # duckdb database are tied to a specific version of duckdb until it reaches v1.0
  # duckdbVersion <- substr(utils::packageVersion("duckdb"), 1, 3)
  emptyCdmFileNameDuckdb <- paste(
      emptyCdmName,
      "duckdb",
      sep = "."
    )
  datasetLocation <- file.path(
    Sys.getenv("TESTGENERATOR_DIR"),
    emptyCdmFileNameDuckdb
  )
  datasetAvailable <- file.exists(
    datasetLocation
  )
  emptyCdmFileNameZip <- paste(
      emptyCdmName,
      "zip",
      sep = "."
    )
  archiveLocation <- file.path(
    Sys.getenv("TESTGENERATOR_DIR"),
    emptyCdmFileNameZip
  )
  archiveAvailable <- file.exists(
    archiveLocation
  )
  if (!datasetAvailable && archiveAvailable) {
    cli::cli_alert_info(
      paste("Creating empty CDM database from:", archiveLocation))
    tempFileLocation <- tempfile()
    utils::unzip(
      zipfile = archiveLocation,
      exdir = tempFileLocation
    )
    dataFiles <- sort(
      list.files(
        path = tempFileLocation,
        pattern = "*.parquet"
        # ,
        # recursive = TRUE
      )
    )
    if (isFALSE(length(dataFiles) > 0)) {
      on.exit(
        unlink(
          tempFileLocation,
          recursive = TRUE
        ),
        add = TRUE
      )
      cli::cli_abort(
        glue::glue(
          "No .parquet files could be found in: {archiveLocation}"
        )
      )
    }
    con <- DBI::dbConnect(
      duckdb::duckdb(
        datasetLocation
      )
    )
    # If the function is successful dbDisconnect will be called twice generating a warning.
    # If this function is unsuccessful, still close connection on exit.
    on.exit(
      suppressWarnings(
        DBI::dbDisconnect(
          con,
          shutdown = TRUE
        )
      ),
      add = TRUE
    )
    on.exit(
      unlink(
        tempFileLocation,
        recursive = TRUE
      ),
      add = TRUE
    )
    specs <- omopgenerics::omopTableFields(cdmVersion) |>
      dplyr::filter(
        .data$type %in% c("cdm_table", "achilles"
      )
    ) |>
      dplyr::mutate(
        cdm_datatype = dplyr::if_else(
          .data$cdm_datatype == "varchar(max)", "varchar(2000)"
          ,
          .data$cdm_datatype
        )
      ) |>
      dplyr::mutate(
        cdm_field_name = dplyr::if_else(
          .data$cdm_field_name == '"offset"',
          "offset",
          .data$cdm_field_name
        )
      ) |>
      tidyr::nest(
        col = -"cdm_table_name"
      ) |>
      dplyr::mutate(
        col = purrr::map(
          col,
          ~stats::setNames(
            as.character(
              .$cdm_datatype
            ),
            .$cdm_field_name
          )
        )
      )
    files <- tools::file_path_sans_ext(
      basename(
        list.files(
          tempFileLocation
        )
      )
    )
    tables <- specs$cdm_table_name

    for (i in cli::cli_progress_along(tables)) {
      if (isFALSE(tables[i] %in% files)) next

      fields <- specs |>
        dplyr::filter(
          .data$cdm_table_name == specs$cdm_table_name[i]
        ) |>
        dplyr::pull(.data$col) |>
        unlist()
      DBI::dbCreateTable(
        con,
        .inSchema(
          "main",
          specs$cdm_table_name[i],
          dbms = dbms(con)
        ),
        fields = fields
      )
      cols <- paste(
        glue::glue(
          '"{names(fields)}"'
        ),
        collapse = ", "
      )
      table_path <- file.path(
        tempFileLocation,
        paste0(
          specs$cdm_table_name[i]
          ,
          ".parquet"
        )
      )
      sql <- glue::glue(
        "INSERT INTO main.{tables[i]}({cols}) SELECT {cols} FROM '{table_path}'")
      DBI::dbExecute(
        con,
        sql
      )
    }
    # Load any extra parquet files not in the OMOP spec (e.g. genomic extension tables)
    extraFiles <- setdiff(
      files,
      tables
    )
    for (ef in extraFiles) {
      table_path <- file.path(
        tempFileLocation,
        paste0(
          ef,
          ".parquet"
        )
      )
      sql <- glue::glue(
        "CREATE TABLE main.{ef} AS SELECT * FROM '{table_path}'"
      )
      DBI::dbExecute(
        con,
        sql
      )
    }
    DBI::dbDisconnect(
      con,
      shutdown = TRUE
    )
  }
  databaseFile <- tempfile(
    fileext = ".duckdb"
  )
  rc <- file.copy(
    from = datasetLocation,
    to = databaseFile
  )
  if (isFALSE(rc)) {
    rlang::abort(
      glue::glue(
        "File copy from {datasetLocation} to {databaseFile} failed!"
      )
    )
  }
  return(databaseFile)
}

.inSchema <- function(schema, table, dbms = NULL) {
  checkmate::assertCharacter(schema, min.len = 1, max.len = 3, null.ok = TRUE)
  checkmate::assertCharacter(table, len = 1, min.chars = 1)
  checkmate::assertCharacter(dbms, len = 1, null.ok = TRUE)

  if (is.null(schema)) {
    # return temp table name
    if (dbms == "sql server") {
      return(DBI::Id(table = paste0("#", table)))
    }
    return(DBI::Id(table = table))
  }

  if ("prefix" %in% names(schema)) {
    checkmate::assertCharacter(schema['prefix'], len = 1, min.chars = 1, pattern = "[a-zA-Z1-9_]+")

    # match the case of table name
    if (toupper(table) == table) {
      table <- paste0(toupper(schema['prefix']), table)
    } else {
      table <- paste0(schema['prefix'], table)
    }

    schema <- schema[!names(schema) %in% "prefix"]
    checkmate::assertCharacter(schema, min.len = 1, max.len = 2)
  }

  if (isFALSE(dbms %in% c("snowflake", "sql server", "spark", "bigquery", "duckdb"))) {
    # only a few dbms support three part names
    checkmate::assertCharacter(schema, len = 1)
  }

  schema <- unname(schema)

  if (!is.null(dbms) && dbms == "duckdb" && identical(schema, "main")) {
    out <- table
  } else if (!is.null(dbms) && dbms == "bigquery" && length(schema) == 2) {
    # https://github.com/darwin-eu/CDMConnector/issues/37
    out <- paste(c(schema, table), collapse = ".")
  } else {
    out <- switch(length(schema),
      DBI::Id(schema = schema, table = table),
      DBI::Id(catalog = schema[1], schema = schema[2], table = table))
  }
  return(out)
}

dbms <- function(con) {

  if (inherits(con, "cdm_reference")) {
    con <- attr(con, "dbcon")
  } else if (inherits(con, "Pool")) {
    if (!rlang::is_installed("pool")) {
      rlang::abort("Please install the pool package.")
    }
    con <- pool::localCheckout(con)
  }

  if (is.null(con)) {
    return("local")
  }

  checkmate::assertClass(con, "DBIConnection")

  if (!is.null(attr(con, "dbms"))) {
    return(attr(con, "dbms"))
  }

result <- if (inherits(con, "Microsoft SQL Server")) {
  "sql server"
} else if (inherits(con, "RedshiftConnection")) {
  "redshift"
} else if (inherits(con, "PqConnection")) {
  "postgresql"
} else if (inherits(con, "BigQueryConnection")) {
  "bigquery"
} else if (inherits(con, "SQLiteConnection")) {
  "sqlite"
} else if (inherits(con, "duckdb_connection")) {
  "duckdb"
} else if (inherits(con, "Spark SQL")) {
  "spark"
} else if (inherits(con, "spark_connection")) {
  "spark"
} else if (inherits(con, "OraConnection")) {
  "oracle"
} else if (inherits(con, "Oracle")) {
  "oracle"
} else if (inherits(con, "Snowflake")) {
  "snowflake"
} else {
  cli::cli_abort("Unsupported connection class. Connection has class {class(con)}")
  supported_con <- c(
    "Microsoft SQL Server",
    "PqConnection",
    "RedshiftConnection",
    "BigQueryConnection",
    "SQLiteConnection",
    "duckdb_connection",
    "Spark SQL",
    "spark_connection",
    "OraConnection",
    "Oracle",
    "Snowflake"
  )
  cli::cli_abort(c(
    "Unsupported connection class",
    "i" = "Connection has class {class(con)}",
    "i" = "Only {supported_con} are supported"
  ))
}

  return(result)
}

#' Create a copy of an example OMOP CDM dataset
#'
#' @description
#' Eunomia is an OHDSI project that provides several example OMOP CDM datasets for testing and development.
#' This function creates a copy of a Eunomia database in \href{https://duckdb.org/}{duckdb} and returns
#' the path to the new database file. If the dataset does not yet exist on the user's computer it
#' will attempt to download the source data to the the path defined by the EUNOMIA_DATA_FOLDER environment variable.
#'
#' @details
#' Most of the Eunomia datasets available in CDMConnector are from the Synthea project. Synthea is an open-source
#' synthetic patient generator that models the medical history of synthetic patients. The Synthea datasets are
#' generated using the Synthea tool and then converted to the OMOP CDM format using the OHDSI
#' ETL-Synthea project \url{https://ohdsi.github.io/ETL-Synthea/}. Currently the synthea datasets
#' are only available in the OMOP CDM v5.3 format. See \url{https://synthetichealth.github.io/synthea/}
#' for details on the Synthea project.
#'
#' In addition to Synthea, the Eunomia project provides the CMS Synthetic Public Use Files (SynPUFs) in both
#' 5.3 and 5.4 OMOP CDM formats. This data is synthetic US Medicare claims data mapped to OMOP CDM format.
#' The OMOP CDM has a set of optional metadata tables, called Achilles tables, that
#' include pre-computed analytics about the entire dataset such as record and person counts.
#' The Eunomia Synpuf datasets include the Achilles tables.
#'
#' Eunomia also provides empty cdms that can be used as a starting point for creating a new example CDM.
#' This is useful for creating test data for studies or analytic packages.
#' The empty CDM includes the vocabulary tables and all OMOP CDM tables but
#' the clinical tables are empty and need to be populated with data. For additional information on
#' creating small test CDM datasets see \url{https://ohdsi.github.io/omock/} and
#' \url{https://darwin-eu.github.io/TestGenerator/}.
#'
#' To contribute synthetic observational health data to the Eunomia project please
#' open an issue at \url{https://github.com/OHDSI/Eunomia/issues/}
#'
#' Setup: To use the `eunomiaDir` function please set the `EUNOMIA_DATA_FOLDER` in your .Renviron file
#' to a folder on your computer where the datasets will be downloaded to. This file can
#' be opened by calling `usethis::edit_r_environ()`.
#'
#' @param datasetName One of "GiBleed" (default),
#' "synthea-allergies-10k",
#' "synthea-anemia-10k",
#' "synthea-breast_cancer-10k",
#' "synthea-contraceptives-10k",
#' "synthea-covid19-10k",
#' "synthea-covid19-200k",
#' "synthea-dermatitis-10k",
#' "synthea-heart-10k",
#' "synthea-hiv-10k",
#' "synthea-lung_cancer-10k",
#' "synthea-medications-10k",
#' "synthea-metabolic_syndrome-10k",
#' "synthea-opioid_addiction-10k",
#' "synthea-rheumatoid_arthritis-10k",
#' "synthea-snf-10k",
#' "synthea-surgery-10k",
#' "synthea-total_joint_replacement-10k",
#' "synthea-veteran_prostate_cancer-10k",
#' "synthea-veterans-10k",
#' "synthea-weight_loss-10k",
#' "empty_cdm",
#' "synpuf-1k",
#' "delphi-100k
#'
#' @param cdmVersion The OMOP CDM version. Must be "5.3" or "5.4".
#' @param databaseFile The full path to the new copy of the example CDM dataset.
#'
#' @return The file path to the new Eunomia dataset copy
#' @examples
#' \dontrun{
#'
#'  # The defaults GiBleed dataset is a small dataset that is useful for testing
#'  library(CDMConnector)
#'  con <- DBI::dbConnect(duckdb::duckdb(), eunomiaDir())
#'  cdm <- cdmFromCon(con, "main", "main")
#'  cdmDisconnect(cdm)
#'
#'  # Synpuf datasets include the Achilles tables
#'  con <- DBI::dbConnect(duckdb::duckdb(), eunomiaDir("synpuf-1k", "5.3"))
#'  cdm <- cdmFromCon(con, "main", "main", achillesSchema = "main")
#'  cdmDisconnect(cdm)
#'
#'  # Currently the only 5.4 dataset is synpuf-1k
#'  con <- DBI::dbConnect(duckdb::duckdb(), eunomiaDir("synpuf-1k", "5.4"))
#'  cdm <- cdmFromCon(con, "main", "main", achillesSchema = "main")
#'  cdmDisconnect(cdm)
#'
#' }
#' @export
emptyCDM <- function(
  datasetName = "GiBleed",
  cdmVersion = "5.4",
  databaseFile = tempfile(fileext = ".duckdb")) {

  if (Sys.getenv("TESTGENERATOR_DIR") == "") {
    rlang::abort(
      "Set the `TESTGENERATOR_DIR` environment variable in your .Renviron file."
    )
  }
  checkmate::assertChoice(
    cdmVersion,
    c("5.3", "5.4")
  )
  rlang::check_installed("duckdb")

  checkmate::assertChoice(
    datasetName,
    choices = CDMConnector::exampleDatasets()
  )

  if (datasetName == "delphi-100k") {
    cli::cli_inform("delphi is only available in CDM version 5.4")
    cdmVersion <- "5.4"
  }

  # duckdb database are tied to a specific version of duckdb until it reaches v1.0
  duckdbVersion <- substr(utils::packageVersion("duckdb"), 1, 3)

  datasetLocation <- file.path(Sys.getenv("EUNOMIA_DATA_FOLDER"),
                               glue::glue("{datasetName}_{cdmVersion}_{duckdbVersion}.duckdb"))
  datasetAvailable <- file.exists(datasetLocation)

  archiveLocation <- file.path(Sys.getenv("EUNOMIA_DATA_FOLDER"),
                               glue::glue("{datasetName}_{cdmVersion}.zip"))
  archiveAvailable <- file.exists(archiveLocation)

  if (!datasetAvailable && !archiveAvailable) {
    rlang::inform(paste("Downloading", datasetName))
    downloadEunomiaData(datasetName = datasetName, cdmVersion = cdmVersion)
    archiveAvailable <- file.exists(archiveLocation)
    if (isFALSE(archiveAvailable)) rlang::abort("Dataset download failed!")
  }

  if (!datasetAvailable && archiveAvailable) {
    rlang::inform(paste("Creating CDM database", archiveLocation))
    tempFileLocation <- tempfile()
    utils::unzip(zipfile = archiveLocation, exdir = tempFileLocation)

    unzipLocation <- file.path(tempFileLocation, glue::glue("{datasetName}"))
    dataFiles <- sort(list.files(path = unzipLocation, pattern = "*.parquet"))

    if (isFALSE(length(dataFiles) > 0)) {
      rlang::abort(glue::glue("Data file does not contain any .parquet files to load into the database!\nTry removing the file {archiveLocation}."))
    }

    con <- DBI::dbConnect(duckdb::duckdb(datasetLocation))
    # If the function is successful dbDisconnect will be called twice generating a warning.
    # If this function is unsuccessful, still close connection on exit.
    on.exit(suppressWarnings(DBI::dbDisconnect(con, shutdown = TRUE)), add = TRUE)
    on.exit(unlink(tempFileLocation), add = TRUE)

    specs <- omopgenerics::omopTableFields(cdmVersion) |>
      dplyr::filter(.data$type %in% c("cdm_table", "achilles")) |>
      dplyr::mutate(cdm_datatype = dplyr::if_else(.data$cdm_datatype == "varchar(max)", "varchar(2000)", .data$cdm_datatype)) |>
      dplyr::mutate(cdm_field_name = dplyr::if_else(.data$cdm_field_name == '"offset"', "offset", .data$cdm_field_name)) |>
      tidyr::nest(col = -"cdm_table_name") |>
      dplyr::mutate(col = purrr::map(col, ~stats::setNames(as.character(.$cdm_datatype), .$cdm_field_name)))

    files <- tools::file_path_sans_ext(basename(list.files(unzipLocation)))
    tables <- specs$cdm_table_name

    for (i in cli::cli_progress_along(tables)) {
      if (isFALSE(tables[i] %in% files)) next

      fields <- specs |>
        dplyr::filter(.data$cdm_table_name == specs$cdm_table_name[i]) |>
        dplyr::pull(.data$col) |>
        unlist()

      DBI::dbCreateTable(con,
                         .inSchema("main", specs$cdm_table_name[i], dbms = dbms(con)),
                         fields = fields)

      cols <- paste(glue::glue('"{names(fields)}"'), collapse = ", ")

      table_path <- file.path(unzipLocation, paste0(specs$cdm_table_name[i], ".parquet"))
      sql <- glue::glue("INSERT INTO main.{tables[i]}({cols})
                         SELECT {cols} FROM '{table_path}'")
      DBI::dbExecute(con, sql)
    }

    # Load any extra parquet files not in the OMOP spec (e.g. genomic extension tables)
    extraFiles <- setdiff(files, tables)
    for (ef in extraFiles) {
      table_path <- file.path(unzipLocation, paste0(ef, ".parquet"))
      sql <- glue::glue("CREATE TABLE main.{ef} AS SELECT * FROM '{table_path}'")
      DBI::dbExecute(con, sql)
    }

    DBI::dbDisconnect(con, shutdown = TRUE)
  }

  rc <- file.copy(
    from = datasetLocation,
    to = databaseFile
  )
  if (isFALSE(rc)) {
    rlang::abort(glue::glue("File copy from {datasetLocation} to {databaseFile} failed!"))
  }
  return(databaseFile)
}
