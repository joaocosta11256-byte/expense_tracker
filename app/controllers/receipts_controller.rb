# The only way to a receipt: Active Storage's own routes are off (config/application.rb), as they serve a file
# to anyone who has its URL.
class ReceiptsController < ApplicationController
  before_action :set_entry
  rate_limit to: 20, within: 10.minutes, only: :create, by: -> { Current.user.id }, with: -> { redirect_to entry_path(@entry), alert: "Try again later." }

  def show
    receipt = @entry.receipt
    return redirect_to @entry, alert: "This entry has no receipt." unless receipt.attached?

    no_store
    send_data receipt.download, type: receipt.content_type, disposition: params[:download] ? :attachment : :inline,
      filename: "receipt-#{@entry.date.iso8601}.#{receipt.filename.extension}"
  rescue ActiveStorage::FileNotFoundError
    head :not_found
  end

  def create
    Entry::Receipt.attach(@entry, params[:file])
    redirect_to @entry, notice: "Receipt attached.", status: :see_other
  rescue Entry::Receipt::Error => error
    redirect_to @entry, alert: error.message, status: :see_other
  end

  def destroy
    @entry.receipt.purge_later
    redirect_to @entry, notice: "Receipt removed.", status: :see_other
  end

  private
    def set_entry
      @entry = Current.user.entries.find(params.expect(:entry_id))
    end
end
