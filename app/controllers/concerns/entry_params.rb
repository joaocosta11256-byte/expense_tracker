module EntryParams
  extend ActiveSupport::Concern

  private
    # A category_id that isn't the user's resolves to nil, so the entry fails validation instead of leaking into another account.
    def entry_params
      params.expect(entry: [ :amount, :date, :description, :category_id ]).tap do |attrs|
        attrs[:category] = Current.user.categories.find_by(id: attrs.delete(:category_id)) if attrs.key?(:category_id)
      end
    end
end
