module EntriesHelper
  def entry_field_class(entry, attribute)
    [ "block w-full rounded-xl border bg-white px-3 py-2 mt-2 shadow-sm",
      entry.errors[attribute].any? ? "border-red-400 focus:outline-red-600" : "border-surface-300 focus:outline-primary-500" ]
  end
end
