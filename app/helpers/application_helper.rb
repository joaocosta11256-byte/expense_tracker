module ApplicationHelper
  def format_currency(amount)
    number_to_currency(amount, unit: "€", format: "%n %u")
  end
end
