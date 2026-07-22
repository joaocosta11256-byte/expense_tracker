// Configure your import map in config/importmap.rb. Read more: https://github.com/rails/importmap-rails
import "@hotwired/turbo-rails"

import { Chart, registerables } from "chart.js"
Chart.register(...registerables)
window.Chart = Chart

import "chartkick"