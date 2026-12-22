# Creates an entry from the dashboard's quick entry dialog and answers with Turbo Streams that refresh
# the charts and budget bars in place. Kept apart from EntriesController because Turbo accepts streams on
# every form submission, so EntriesController#create would otherwise stop redirecting from /entries/new.
class QuickEntriesController < ApplicationController
  include EntryParams
  include MonthParam

  def create
    @entry = Entry.new(entry_params)
    @dashboard = Dashboard.new(Current.user, month_param)

    if @entry.save
      respond_to do |format|
        format.turbo_stream { flash.now[:notice] = "Entry was successfully created." }
        format.html { redirect_to root_path(month: @dashboard.month), notice: "Entry was successfully created." }
      end
    else
      respond_to do |format|
        format.turbo_stream { render :form, status: :unprocessable_content }
        format.html { redirect_to root_path(month: @dashboard.month), alert: @entry.errors.full_messages.to_sentence }
      end
    end
  end
end
