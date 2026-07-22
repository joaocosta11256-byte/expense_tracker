json.extract! entry, :id, :amount, :date, :description, :category_id, :created_at, :updated_at
json.url entry_url(entry, format: :json)
