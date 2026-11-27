// Configure your import map in config/importmap.rb. Read more: https://github.com/rails/importmap-rails
import "@hotwired/turbo-rails"
import "controllers"

// The UMD build registers every chart type and exposes window.Chart, which Chartkick uses
import "chart.js"

import "chartkick"