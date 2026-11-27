class DashboardController < ApplicationController
  def index
    @dashboard = Dashboard.new(Current.user, params[:month])
  end
end
