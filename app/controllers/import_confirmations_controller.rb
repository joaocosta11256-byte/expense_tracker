class ImportConfirmationsController < ApplicationController
  # Not the `live` scope: a confirmed import is no longer live, and a repeated POST must find it to say so
  def create
    import = Current.user.imports.find(params.expect(:import_id))
    result = Import::Confirmation.new(import).call(params[:digest].to_s)

    case result.status
    when :added then redirect_to entries_path, notice: "#{helpers.pluralize(result.count, 'entry')} added.", status: :see_other
    when :already then redirect_to entries_path, notice: "This statement was already imported: #{helpers.pluralize(result.count, 'entry')} added.", status: :see_other
    when :unmapped then redirect_to import, alert: "Choose the columns first.", status: :see_other
    when :nothing then redirect_to import, alert: "No row is ready to be added.", status: :see_other
    when :changed then redirect_to import, alert: "The preview changed since you looked at it. Check it and confirm again.", status: :see_other
    end
  end
end
