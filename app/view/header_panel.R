# File: app/view/header_panel.R────────────────────────────────────────────
# Import required functions
box::use(
  sf = shiny.fluent,
  shiny[NS, moduleServer, renderText, textOutput, tags],
)

box::use(
  app/logic/data_manager[load_gds_data, load_sv_data, load_cnv_data],
  app/view/tutorial_button,
)

#' @export
ui <- function(id) {
  ns <- NS(id)

  sf$Stack(
    horizontal = TRUE,
    verticalAlign = "center",
    style = list(
      height = "60px",
      padding = 5,
      backgroundColor = "#8DD3EE",
      borderBottom = "2px solid #e1dfdd"
    ),
    children = list(
      # Wrap logo in a div with ID for tutorial targeting
      tags$div(
        id = ns("logo_area"),
        sf$Image(
          src = "static/IMPACT_transparent.png",
          style = "width: 100px"
        )
      ),
      # Spacer
      sf$Stack(style = list(flex = 1)),
      # Centered variant counts section
      sf$Stack(
        horizontal = FALSE,
        verticalAlign = "center",
        horizontalAlign = "center",
        style = list(
          textAlign = "center",
          marginRight = "20px"
        ),
        children = list(
          sf$Text(
            "Total Sample Variants",
            variant = "medium",
            style = list(
              fontWeight = "bold",
              textDecoration = "underline",
              marginBottom = "5px"
            )
          ),
          tags$div(
            id = ns("header_counts"),
            textOutput(ns("header_counts_text"))
          )
        )
      ),
      # Tutorial button
      tutorial_button$ui(ns("tutorial")),
      # Icons on the right
      tags$a(
        href = "https://github.com/boehlernick/IMPACT-VIS",
        target = "_blank",
        title = "GitHub Repository",
        tags$img(
          src = "static/images/github-icon.svg",
          alt = "GitHub",
          style = "width: 24px; height: 24px; margin-right: 10px; cursor: pointer; opacity: 0.7; transition: opacity 0.2s;"
        )
      ),
      tags$a(
        href = "https://boehlernick.github.io/IMPACT-VIS/",
        target = "_blank",
        title = "Documentation",
        tags$img(
          src = "static/images/documentation-icon.svg",
          alt = "Documentation",
          style = "width: 24px; height: 24px; margin-right: 10px; cursor: pointer; opacity: 0.7; transition: opacity 0.2s;"
        )
      )
    )
  )
}

#' @export
server <- function(id, sample_input_data = NULL, parent_ns_prefix = "app-") {
  moduleServer(id, function(input, output, session) {
    # Initialize tutorial button server
    tutorial_button$server("tutorial", parent_ns_prefix = parent_ns_prefix)

    # Count variants in each file type for current sample
    output$header_counts_text <- renderText({
      if (is.null(sample_input_data)) {
        return("Variants: SNVs=0 | SVs=0 | CNVs=0")
      }

      snv_count <- 0
      sv_count <- 0
      cnv_count <- 0

      try({
        paths <- sample_input_data$sample_file_paths()
        if (!is.null(paths)) {
          # Count SNVs/Indels from GDS file
          if (!is.null(paths$snv) && file.exists(paths$snv)) {
            gds_df <- load_gds_data(paths$snv, num_variants = 500000)
            if (!is.null(gds_df) && is.data.frame(gds_df)) {
              snv_count <- nrow(gds_df)
            }
          }

          # Count SVs from TSV file
          if (!is.null(paths$sv) && file.exists(paths$sv)) {
            sv_df <- load_sv_data(paths$sv)
            if (!is.null(sv_df) && is.data.frame(sv_df)) {
              sv_count <- nrow(sv_df)
            }
          }

          # Count CNVs from TXT file
          if (!is.null(paths$cnv) && file.exists(paths$cnv)) {
            cnv_df <- load_cnv_data(paths$cnv, include_failed = TRUE)
            if (!is.null(cnv_df) && is.data.frame(cnv_df)) {
              cnv_count <- nrow(cnv_df)
            }
          }
        }
      }, silent = TRUE)

      # Format SNV count display: show ">500000" if at or above limit
      snv_display <- if (snv_count >= 500000) ">500000" else as.character(snv_count)
      paste0("Variants: SNVs=", snv_display, " | SVs=", sv_count, " | CNVs=", cnv_count)
    })
  })
}
