box::use(
  shiny[fluidPage, titlePanel],
)
box::use(
  app/view/snv_indel_module[ui, server]
)


#' @export
ui <- function(request) {
  fluidPage(
    titlePanel("SNV/Indel Genome Viewer"),
    ui("snv_indel")
  )
}


#' @export
server <- function(input, output, session) {
  server("snv_indel")
}

