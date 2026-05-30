describe('app', () => {
  beforeEach(() => {
    cy.visit('/')
    cy.contains('Total Sample Variants', { timeout: 20000 }).should('be.visible')
    cy.get('#app-sample_input-sample_dropdown').should('be.visible')
    cy.contains('[role="tab"]', 'Plot').should('have.attr', 'aria-selected', 'true')
  })

  it('loads the default sample and renders core controls', () => {
    cy.contains(/Variants:\s+SNVs=/).should('be.visible')
    cy.contains('Chromosome').should('be.visible')
    cy.contains('IMPACT Score').should('be.visible')
    cy.contains('button', 'IMPACT Step 1').should('be.visible')
    cy.contains('button', 'Download Annotations').scrollIntoView().should('be.visible')
  })

  it('renders the SNV, SV, and CNV tables for the selected sample', () => {
    cy.contains('[role="tab"]', 'SNV/Indel Table').click()
    cy.get('#app-main_panel-snv_table table.dataTable tbody tr', { timeout: 20000 })
      .should(($rows) => {
        expect($rows.length).to.be.greaterThan(0)
      })
    cy.contains('#app-main_panel-snv_table', 'VarInfo').should('be.visible')

    cy.contains('[role="tab"]', 'SV Table').click()
    cy.get('#app-main_panel-sv_table table.dataTable tbody tr', { timeout: 20000 })
      .should(($rows) => {
        expect($rows.length).to.be.greaterThan(0)
      })

    cy.contains('[role="tab"]', 'CNV Table').click()
    cy.get('#app-main_panel-cnv_table table.dataTable tbody tr', { timeout: 20000 })
      .should(($rows) => {
        expect($rows.length).to.be.greaterThan(0)
      })
  })
})
