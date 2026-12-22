class InsightsController < ApplicationController
  def show
    @insights = SpendingInsights.new(Current.user, params[:month])
  end
end
