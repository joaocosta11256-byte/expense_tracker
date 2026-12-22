class DashboardController < ApplicationController
  include MonthParam

  def index
    @dashboard = Dashboard.new(Current.user, month_param)
  end
end
