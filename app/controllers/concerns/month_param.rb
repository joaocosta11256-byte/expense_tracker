module MonthParam
  extend ActiveSupport::Concern

  included do
    helper_method :month_param
  end

  private
    # "2026-12", or nil for anything else, such as the hash and array in ?month[a]=b and ?month[]=x
    def month_param
      params[:month].to_s[SpendingInsights::MONTH_FORMAT]
    end
end
