// Tutorial initialization handler
// This ensures Cicerone steps are properly targeted after all DOM elements render

Shiny.addCustomMessageHandler('init_tutorial_debug', function(data) {
  console.log('Tutorial initialization requested with prefix:', data.ns_prefix);
  
  // Debug: Log which elements exist
  const elements = [
    data.ns_prefix + 'plot_settings-plot_settings',
    data.ns_prefix + 'filters-filters',
    data.ns_prefix + 'tooltip-tooltip'
  ];
  
  elements.forEach(el => {
    const found = document.getElementById(el);
    console.log('Element ' + el + ' exists:', !!found);
  });
});
