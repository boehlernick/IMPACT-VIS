# ─────────────────────────────────────────────────────────────────────────────
# File: app/view/main_panel.R
# ─────────────────────────────────────────────────────────────────────────────

box::use(
  dplyr[`%>%`],
  plotly[plotlyOutput, renderPlotly, subplot],
  SeqArray[...],
  shiny[...],
  sf = shiny.fluent,
  utils[head],
)

box::use(
  app/view/sample_input,
)


# Main Panel UI
#' @export
ui <- function(id) {
  ns <- NS(id)
  sf$Stack(
    # Debug for gds_path to show module communication
    textOutput(ns("gds_path_text")),
    # Debug for data()
    tableOutput(ns("data_preview")),
    plotlyOutput(ns("combinedPlot"))
  )
}

#' @export
server <- function(id, sample_input_data) {
  moduleServer(id, function(input, output, session) {
    message("main_panel module called")



    output$gds_path_text <- renderText({
      req(sample_input_data)
      paste0("Current GDS path: ", sample_input_data$gds_path())
    })
    
    
    
    ###### Static info to be packaged into logic module
    
    # Define tier_colors in the global scope
    tier_colors <- c("1" = "blue", "2" = "orange", "3" = "purple", "4" = "brown")
    
    # Define colors for CNV types
    cnv_colors <- c("Deletion" = "red", "Duplication" = "blue")
    
    # Define colors for SV types
    sv_colors <- c("Deletion" = "red", "Duplication" = "blue", "Insertion" = "purple", "Inversion" = "orange", "Translocation" = "gold", "Other" = "grey")
    
    # Standardized chromosome lengths for hg38 build
    chr_lengths <- data.frame(
      Chromosome = as.character(1:22),
      Length = c(248.96, 242.19, 198.30, 190.21, 181.54, 170.81, 159.35, 145.14, 138.39, 133.80,
                 135.09, 133.28, 114.36, 107.04, 101.99, 90.34, 83.26, 80.37, 58.62, 64.44, 46.71, 50.82)
    )
    chr_lengths$cum_length <- cumsum(chr_lengths$Length)
    chr_lengths$cum_start <- c(0, head(chr_lengths$cum_length, -1))
    
    
    # Midpoint test
    chr_lengths$Midpoint <- chr_lengths$cum_start + (chr_lengths$Length / 2)
    midpoints_df <- data.frame(
      Chromosome = chr_lengths$Chromosome,
      Midpoint = chr_lengths$Midpoint
    )
    
    ###### End of static logic module
    
    
    
    ###### Start of gds plotting module ######
    # Reactive expression to read the selected GDS file
    data <- reactive({
      req(sample_input_data$gds_path())
      if (sample_input_data$gds_path() == "") {
        return(NULL)
      }
      withProgress(message = 'Loading data...', value = 0, {
        incProgress(0.2)
        gdsfile <- seqOpen(paste0(sample_input_data$gds_path()))
        incProgress(0.5)
        impact_score <- seqGetData(gdsfile, "annotation/info/patho_score")
        chromosome <- seqGetData(gdsfile, "chromosome")
        position <- as.numeric(seqGetData(gdsfile, "position"))
        varinfo <- seqGetData(gdsfile, "annotation/info/FunctionalAnnotation/VarInfo")
        impact_score_calc <- seqGetData(gdsfile, "annotation/info/patho_score_calc")
        genes <- seqGetData(gdsfile, "annotation/info/FunctionalAnnotation/genecode_comprehensive_info")
        clinvar <- seqGetData(gdsfile, "annotation/info/FunctionalAnnotation/clnsig")
        clinvar[clinvar == ""] <- "No data available"
        bravo_af <- seqGetData(gdsfile, "annotation/info/FunctionalAnnotation/bravo_af")
        aloft_prediction <- seqGetData(gdsfile, "annotation/info/FunctionalAnnotation/aloft_description")
        aloft_score <- seqGetData(gdsfile, "annotation/info/FunctionalAnnotation/aloft_value")
        tier <- as.integer(substr(impact_score_calc, 6, 6))
        incProgress(0.8)
        genotype <- apply(seqGetData(gdsfile, "genotype"), 3, function(x) paste(x, collapse = "/"))
        shape <- apply(seqGetData(gdsfile, "genotype"), 3, function(x) ifelse(any(x == 0), "circle", "diamond"))
        seqClose(gdsfile)
        incProgress(1)
        data.frame(
          Chromosome = chromosome,
          Position = position,
          IMPACT_Score = impact_score,
          VarInfo = varinfo,
          Genes = genes,
          Tier = tier,
          IMPACT_Calc = impact_score_calc,
          ClinVar = clinvar,
          Genotype = genotype,
          Shape = shape,
          Bravo_AF = format(bravo_af, scientific = FALSE),
          ALoFT_Prediction = aloft_prediction,
          ALoFT_Score = aloft_score
        )
      })
    })
    
    # Simple debug output for data()
    output$data_preview <- renderTable({
      req(data())
      head(data())
    })
    
    
    
    
  })
}


