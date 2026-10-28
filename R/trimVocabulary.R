# Internal: trim the vocabulary of a local DuckDB CDM, keeping the concepts
# used by the micro-population plus any extra concepts requested through
# `keepConcepts`.
#
# `keepConcepts` is resolved with omopgenerics::validateConceptSetArgument()
# against the full vocabulary (before trimming), so concept set expressions
# (descendants / excluded) behave as they would in CohortConstructor. The
# resolved concepts and their "Maps to" targets are placed in a temporary
# table so CDMConnector::cdmTrimVocabulary() treats them as used concepts
# (and therefore also keeps their ancestors).
.trimVocabulary <- function(cdm, keepConcepts = NULL, includeDescendants = TRUE) {
  checkmate::assertClass(cdm, "cdm_reference")
  checkmate::assertLogical(includeDescendants, len = 1, any.missing = FALSE)

  keepIds <- .resolveKeepConcepts(
    cdm = cdm,
    keepConcepts = keepConcepts,
    includeDescendants = includeDescendants
  )

  if (length(keepIds) == 0) {
    return(CDMConnector::cdmTrimVocabulary(cdm))
  }

  mappedIds <- cdm$concept_relationship |>
    dplyr::filter(
      .data$relationship_id == "Maps to",
      .data$concept_id_1 %in% !!keepIds
    ) |>
    dplyr::distinct(.data$concept_id_2) |>
    dplyr::pull("concept_id_2")
  keepIds <- unique(c(keepIds, as.integer(mappedIds)))

  cli::cli_alert_info(
    "Keeping {length(keepIds)} extra concept{?s} from {.arg keepConcepts} when trimming"
  )

  helperName <- omopgenerics::uniqueTableName()
  cdm <- omopgenerics::insertTable(
    cdm = cdm,
    name = helperName,
    table = dplyr::tibble(concept_id = as.integer(keepIds)),
    overwrite = TRUE,
    temporary = FALSE
  )
  on.exit(
    omopgenerics::dropSourceTable(cdm = cdm, name = helperName),
    add = TRUE
  )

  cdm <- CDMConnector::cdmTrimVocabulary(cdm)
  cdm[[helperName]] <- NULL
  cdm
}

# Internal: resolve `keepConcepts` into a vector of concept ids.
.resolveKeepConcepts <- function(cdm, keepConcepts, includeDescendants) {
  if (is.null(keepConcepts)) {
    return(integer(0))
  }
  if (is.numeric(keepConcepts)) {
    keepConcepts <- list(keep_concepts = keepConcepts)
  }

  isExpression <- inherits(keepConcepts, "concept_set_expression")
  codelist <- omopgenerics::validateConceptSetArgument(
    conceptSet = keepConcepts,
    cdm = cdm
  )
  ids <- as.integer(unique(unlist(codelist, use.names = FALSE)))

  # Plain codelists can be expanded with their descendants. Concept set
  # expressions already carry their own `descendants` flags.
  if (isTRUE(includeDescendants) && !isExpression && length(ids) > 0) {
    expression <- omopgenerics::newConceptSetExpression(list(
      keep_concepts = dplyr::tibble(
        concept_id = ids,
        excluded = FALSE,
        descendants = TRUE,
        mapped = FALSE
      )
    ))
    descendants <- omopgenerics::validateConceptSetArgument(
      conceptSet = expression,
      cdm = cdm
    )
    # Non-standard concepts are not in concept_ancestor, so keep the
    # original ids as well.
    ids <- unique(c(ids, as.integer(unlist(descendants, use.names = FALSE))))
  }

  ids[!is.na(ids) & ids != 0L]
}
