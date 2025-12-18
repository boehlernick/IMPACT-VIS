# Tutorial step definitions and Cicerone guide builder for IMPACT-VIS

box::use(
  cicerone[Cicerone],
)

#' Build the IMPACT-VIS tutorial guide
#'
#' Creates a Cicerone guide with all tutorial steps that walk the user
#' through the main features of the IMPACT-VIS application.
#'
#' @param ns_prefix The namespace prefix for module IDs (e.g., "app-")
#' @return Cicerone guide object
#' @export
build_tutorial <- function(ns_prefix = "app-") {
  guide <- Cicerone$new(
    id = "impact-vis-tutorial",
    opacity = 0.5,
    animate = TRUE,
    allow_close = TRUE,
    close_btn_text = "Skip Tutorial",
    prev_btn_text = "Previous",
    next_btn_text = "Next",
    done_btn_text = "Finish"
  )


  # Step 1: Welcome
  guide$step(
    el = paste0(ns_prefix, "header_panel-logo_area"),
    title = "Welcome to IMPACT-VIS",
    description = paste0(
      "IMPACT-VIS is an interactive visualization tool for exploring ",
      "genomic variants from the IMPACT pipeline.",
      "<br><br>",
      "This tutorial will guide you through the main features. ",
      "Click <strong>Next</strong> to continue or <strong>Skip Tutorial</strong> to exit."
    ),
    position = "bottom"
  )

  # Step 2: Sample selection
  guide$step(
    el = paste0(ns_prefix, "sample_input-sample_dropdown"),
    title = "Select a Sample",
    description = paste0(
      "Choose which sample to analyze from this dropdown.",
      "<br><br>",
      "Samples are automatically loaded from the <code>app/data/</code> directory. ",
      "Each sample should have SNV (.gds), SV (.tsv), and CNV (.txt) files."
    ),
    position = "right"
  )

  # Step 3: Variant counts
  guide$step(
    el = paste0(ns_prefix, "header_panel-header_counts"),
    title = "Variant Counts",
    description = paste0(
      "This area displays the total number of SNVs, SVs, and CNVs ",
      "loaded for the currently selected sample.",
      "<br><br>",
      "Counts update automatically when you switch samples."
    ),
    position = "bottom"
  )

  # Step 4: Main Plot (moved up to show visualization early)
  guide$step(
    el = paste0(ns_prefix, "main_panel-combinedPlot"),
    title = "Interactive Plot",
    description = paste0(
      "The main visualization area displays three stacked plots:",
      "<ul>",
      "<li><strong>Top</strong>: SNV/Indel variants (IMPACT score vs. position)</li>",
      "<li><strong>Middle</strong>: Structural Variants (SV type vs. position)</li>",
      "<li><strong>Bottom</strong>: Copy Number Variants (CNV segments vs. position)</li>",
      "</ul>",
      "<br>",
      "<strong>Interactions:</strong>",
      "<ul>",
      "<li>Hover to see variant details</li>",
      "<li>Click a point to open the variant modal</li>",
      "<li>Drag to zoom, double-click to reset</li>",
      "</ul>"
    ),
    position = "left"
  )

  # Step 5: Plot Display section
  # Note: ToggleSection IDs have double namespace due to ns(id) pattern
  guide$step(
    el = paste0(ns_prefix, "plot_settings-", ns_prefix, "plot_settings"),
    title = "Plot Display Settings",
    description = paste0(
      "Expand this section to customize the visualization:",
      "<ul>",
      "<li>Select specific chromosomes or view all</li>",
      "<li>Limit the number of variants displayed</li>",
      "<li>Toggle dynamic Y-axis scaling</li>",
      "<li>Adjust jitter to separate overlapping points</li>",
      "</ul>"
    ),
    position = "right"
  )

  # Step 6: Variant Filtering
  guide$step(
    el = paste0(ns_prefix, "filters-", ns_prefix, "filters"),
    title = "Variant Filtering",
    description = paste0(
      "Apply filters to focus on variants of interest:",
      "<ul>",
      "<li><strong>Quick Filters Tab</strong>: Preset IMPACT workflows (hover over each step to see what filters are applied)</li>",
      "<li><strong>Advanced Filters Tab</strong>: ClinVar, Genotype, Genes, ACMG, and more custom options</li>",
      "</ul>"
    ),
    position = "right"
  )

  # Step 7: Tooltip Variables
  guide$step(
    el = paste0(ns_prefix, "tooltip-", ns_prefix, "tooltip"),
    title = "Customize Tooltips",
    description = paste0(
      "Control which fields appear when you hover over variants in the plot.",
      "<br><br>",
      "Click to expand and check/uncheck the fields you want to see. ",
      "Changes apply immediately."
    ),
    position = "right"
  )

  # Step 8: Export
  guide$step(
    el = paste0(ns_prefix, "export-download_annotations_btn"),
    title = "Export Results",
    description = paste0(
      "Download your annotations and variant classifications.",
      "<br><br>",
      "User annotations (classifications, notes) are saved per-sample ",
      "and can be exported as CSV."
    ),
    position = "right"
  )

  # Step 9: Finish
  guide$step(
    el = paste0(ns_prefix, "header_panel-logo_area"),
    title = "You're Ready!",
    description = paste0(
      "You've completed the IMPACT-VIS tutorial!",
      "<br><br>",
      "For more details, visit the ",
      "<a href='https://boehlernick.github.io/IMPACT-VIS/' target='_blank'>",
      "documentation</a>.",
      "<br><br>",
      "Click <strong>Finish</strong> to start exploring your data."
    ),
    position = "bottom"
  )

  guide
}
