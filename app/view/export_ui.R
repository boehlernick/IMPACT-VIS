box::use(
  shiny[
    NS,
    div,
    downloadButton,
    downloadHandler,
    moduleServer,
    observeEvent,
    outputOptions,
    reactive,
    tagList
  ],
  sf = shiny.fluent,
  utils[write.csv, zip],
)

box::use(
  app/logic/data_manager,
  app/logic/plot_cnv,
  app/logic/plot_sv,
)

resolve_value <- function(x) {
  if (is.null(x)) {
    return(NULL)
  }

  if (is.function(x)) {
    return(x())
  }

  x
}

state_table <- function(states, type = c("snv", "sv", "cnv")) {
  type <- match.arg(type)

  empty <- data.frame(
    state_key = character(0),
    export_key = character(0),
    Classification = character(0),
    Note = character(0),
    saved_at = character(0),
    stringsAsFactors = FALSE
  )

  if (is.null(states) || length(states) == 0) {
    return(empty)
  }

  keys <- names(states)
  if (is.null(keys)) {
    keys <- rep("", length(states))
  }

  rows <- lapply(seq_along(states), function(i) {
    entry <- states[[i]]
    state_key <- as.character(keys[[i]])
    variant_key <- if (!is.null(entry$VariantKey)) {
      as.character(entry$VariantKey)
    } else {
      state_key
    }

    export_key <- switch(
      type,
      snv = variant_key,
      sv = sub("^SV_", "", variant_key),
      cnv = sub("^CNV_", "", variant_key)
    )

    data.frame(
      state_key = state_key,
      export_key = export_key,
      Classification = if (!is.null(entry$Class)) as.character(entry$Class) else "Unselected",
      Note = if (!is.null(entry$Note)) as.character(entry$Note) else "",
      saved_at = if (!is.null(entry$saved_at)) as.character(entry$saved_at) else NA_character_,
      stringsAsFactors = FALSE
    )
  })

  out <- do.call(rbind, rows)
  out <- out[!is.na(out$export_key) & nzchar(out$export_key), , drop = FALSE]
  out <- out[!duplicated(out$export_key, fromLast = TRUE), , drop = FALSE]
  row.names(out) <- NULL
  out
}

add_annotation_columns <- function(df, id_col, states_df) {
  if (is.null(df) || !is.data.frame(df)) {
    return(data.frame())
  }

  if (!nrow(df)) {
    df$Classification <- character(0)
    df$Note <- character(0)
    df$saved_at <- character(0)
    return(df)
  }

  ids <- as.character(df[[id_col]])
  idx <- match(ids, states_df$export_key)

  df$Classification <- ifelse(
    !is.na(idx),
    states_df$Classification[idx],
    "Unselected"
  )
  df$Note <- ifelse(!is.na(idx), states_df$Note[idx], "")
  df$saved_at <- ifelse(!is.na(idx), states_df$saved_at[idx], NA_character_)
  df
}

bind_rows_fill <- function(dfs) {
  dfs <- Filter(is.data.frame, dfs)
  if (!length(dfs)) {
    return(data.frame())
  }

  all_names <- unique(unlist(lapply(dfs, names), use.names = FALSE))
  dfs <- lapply(dfs, function(df) {
    missing_names <- setdiff(all_names, names(df))
    for (nm in missing_names) {
      df[[nm]] <- rep(NA, nrow(df))
    }
    df[, all_names, drop = FALSE]
  })

  out <- do.call(rbind, dfs)
  row.names(out) <- NULL
  out
}

order_export_columns <- function(df, preferred_order) {
  if (is.null(df) || !is.data.frame(df) || !ncol(df)) {
    return(df)
  }

  ordered <- c(intersect(preferred_order, names(df)), setdiff(names(df), preferred_order))
  df[, ordered, drop = FALSE]
}

build_variant_key <- function(df) {
  ref <- if ("REF_dosage" %in% names(df)) {
    df$REF_dosage
  } else if ("REF" %in% names(df)) {
    df$REF
  } else {
    ""
  }

  alt <- if ("ALT_dosage" %in% names(df)) {
    df$ALT_dosage
  } else if ("ALT" %in% names(df)) {
    df$ALT
  } else {
    ""
  }

  ref[is.na(ref)] <- ""
  alt[is.na(alt)] <- ""
  paste0(df$Chromosome, "_", df$Position, "_", ref, "_", alt)
}

build_snv_export <- function(gds_df, gds_path, snv_states) {
  states_df <- state_table(snv_states, type = "snv")
  curated_keys <- states_df$export_key[states_df$Classification != "Unselected"]

  if (!length(curated_keys)) {
    return(data.frame())
  }

  loaded_df <- data.frame()
  if (is.data.frame(gds_df) && nrow(gds_df) > 0) {
    loaded_df <- gds_df
    if (!"VariantKey" %in% names(loaded_df)) {
      loaded_df$VariantKey <- build_variant_key(loaded_df)
    }

    loaded_df <- add_annotation_columns(loaded_df, "VariantKey", states_df)
    loaded_df <- loaded_df[
      loaded_df$Classification != "Unselected",
      ,
      drop = FALSE
    ]
  }

  loaded_keys <- if ("VariantKey" %in% names(loaded_df)) {
    as.character(loaded_df$VariantKey)
  } else {
    character(0)
  }

  missing_keys <- setdiff(curated_keys, loaded_keys)
  reloaded_df <- data.frame()
  if (length(missing_keys) > 0 && !is.null(gds_path) && nzchar(gds_path) && file.exists(gds_path)) {
    reloaded_df <- tryCatch(
      data_manager$load_gds_data_by_keys(gds_path, missing_keys),
      error = function(e) data.frame()
    )

    if (is.data.frame(reloaded_df) && nrow(reloaded_df) > 0) {
      reloaded_df <- add_annotation_columns(reloaded_df, "VariantKey", states_df)
      reloaded_df <- reloaded_df[
        reloaded_df$Classification != "Unselected",
        ,
        drop = FALSE
      ]
    } else {
      reloaded_df <- data.frame()
    }
  }

  out <- bind_rows_fill(list(loaded_df, reloaded_df))
  if (is.data.frame(out) && nrow(out) > 0 && "VariantKey" %in% names(out)) {
    out <- out[!duplicated(as.character(out$VariantKey)), , drop = FALSE]
    ord <- match(curated_keys, as.character(out$VariantKey))
    ord <- ord[!is.na(ord)]
    out <- out[ord, , drop = FALSE]
  }

  order_export_columns(
    out,
    c(
      "VariantKey",
      "Classification",
      "Note",
      "saved_at",
      "Chromosome",
      "Position",
      "IMPACT_Score",
      "Tier",
      "VarInfo",
      "Genes",
      "REF_dosage",
      "ALT_dosage",
      "ClinVar",
      "ClinVar_Disease",
      "Bravo_AF"
    )
  )
}

build_sv_export <- function(paths, sv_states) {
  states_df <- state_table(sv_states, type = "sv")
  sv_path <- if (is.list(paths) && !is.null(paths$sv)) paths$sv else NULL

  loaded_df <- data.frame()
  if (!is.null(sv_path) && nzchar(sv_path) && file.exists(sv_path)) {
    loaded_df <- tryCatch(plot_sv$load_sv_data(sv_path), error = function(e) data.frame())

    if (is.data.frame(loaded_df) && nrow(loaded_df) > 0 &&
        "AnnotSV_ID" %in% names(loaded_df)) {
      loaded_df <- add_annotation_columns(loaded_df, "AnnotSV_ID", states_df)
      loaded_df <- loaded_df[
        loaded_df$Classification != "Unselected",
        ,
        drop = FALSE
      ]
    } else {
      loaded_df <- data.frame()
    }
  }

  out <- bind_rows_fill(list(loaded_df))
  order_export_columns(
    out,
    c(
      "AnnotSV_ID",
      "Classification",
      "Note",
      "saved_at",
      "Type",
      "Chr",
      "Start",
      "End",
      "SV_length",
      "Gene_name",
      "Gene_count",
      "ACMG_class",
      "AnnotSV_ranking_criteria",
      "READ_SUPPORT_FILTERING"
    )
  )
}

build_cnv_export <- function(paths, cnv_states) {
  states_df <- state_table(cnv_states, type = "cnv")
  cnv_path <- if (is.list(paths) && !is.null(paths$cnv)) paths$cnv else NULL

  loaded_df <- data.frame()
  if (!is.null(cnv_path) && nzchar(cnv_path) && file.exists(cnv_path)) {
    loaded_df <- tryCatch(plot_cnv$load_cnv_data(cnv_path), error = function(e) data.frame())

    if (is.data.frame(loaded_df) && nrow(loaded_df) > 0 && "ID" %in% names(loaded_df)) {
      loaded_df <- add_annotation_columns(loaded_df, "ID", states_df)
      loaded_df <- loaded_df[
        loaded_df$Classification != "Unselected",
        ,
        drop = FALSE
      ]
    } else {
      loaded_df <- data.frame()
    }
  }

  out <- bind_rows_fill(list(loaded_df))
  order_export_columns(
    out,
    c(
      "ID",
      "Classification",
      "Note",
      "saved_at",
      "Type",
      "Chr",
      "Start",
      "End",
      "Size",
      "QC",
      "Notes"
    )
  )
}

# UI
ui <- function(id) {
  ns <- NS(id)
  tagList(
    sf$DefaultButton.shinyInput(
      inputId = ns("download_annotations_btn"),
      text = "Download Annotations",
      iconProps = list(iconName = "Download")
    ),
    div(
      style = "display: none;",
      downloadButton(ns("download_annotations"), label = "")
    )
  )
}

# SERVER
server <- function(
    id,
    selected_sample_id = NULL,
    sample_file_paths = NULL,
    gds_data = NULL,
    snv_states = NULL,
    sv_states = NULL,
    cnv_states = NULL) {
  moduleServer(id, function(input, output, session) {
    observeEvent(input$download_annotations_btn, {
      session$sendCustomMessage(
        "trigger_download_annotations",
        list(downloadId = session$ns("download_annotations"))
      )
    })

    selected <- reactive({
      resolve_value(selected_sample_id)
    })

    export_tables <- reactive({
      paths <- resolve_value(sample_file_paths)
      snv_path <- if (is.list(paths) && !is.null(paths$snv)) paths$snv else NULL

      list(
        snv = build_snv_export(resolve_value(gds_data), snv_path, resolve_value(snv_states)),
        sv = build_sv_export(paths, resolve_value(sv_states)),
        cnv = build_cnv_export(paths, resolve_value(cnv_states))
      )
    })

    output$download_annotations <- downloadHandler(
      filename = function() {
        sel <- selected()
        sel_part <- if (!is.null(sel) && length(sel) > 0 && nzchar(sel[1])) {
          paste0(paste(utils::head(sel, 3), collapse = "-"), if (length(sel) > 3) "-etc" else "")
        } else {
          "all"
        }

        paste0("variant_annotations_", sel_part, "_", Sys.Date(), ".zip")
      },
      contentType = "application/zip",
      content = function(file) {
        tables <- export_tables()
        temp_dir <- tempfile("impact-vis-export-")
        dir.create(temp_dir, recursive = TRUE)

        csv_specs <- list(
          list(name = "snv_indel_annotations.csv", data = tables$snv),
          list(name = "sv_annotations.csv", data = tables$sv),
          list(name = "cnv_annotations.csv", data = tables$cnv)
        )

        export_files <- character(0)
        for (spec in csv_specs) {
          if (is.null(spec$data) || !is.data.frame(spec$data) || !nrow(spec$data)) {
            next
          }

          out_path <- file.path(temp_dir, spec$name)
          write.csv(spec$data, out_path, row.names = FALSE, na = "")
          export_files <- c(export_files, spec$name)
        }

        if (!length(export_files)) {
          out_path <- file.path(temp_dir, "no_curated_variants.csv")
          write.csv(
            data.frame(
              Message = "No curated variants available for export.",
              stringsAsFactors = FALSE
            ),
            out_path,
            row.names = FALSE
          )
          export_files <- "no_curated_variants.csv"
        }

        old_wd <- getwd()
        on.exit(setwd(old_wd), add = TRUE)
        setwd(temp_dir)
        zip(zipfile = file, files = export_files)
      }
    )

    outputOptions(output, "download_annotations", suspendWhenHidden = FALSE)
  })
}
