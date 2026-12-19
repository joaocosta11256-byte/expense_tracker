class RecurringEntriesController < ApplicationController
  before_action :set_recurring_entry, only: %i[ edit update destroy ]

  def index
    @recurring_entries = Current.user.recurring_entries.includes(:category).order(active: :desc, next_due_on: :asc)
  end

  def new
    @recurring_entry = RecurringEntry.new(starts_on: Date.current)
  end

  def edit
  end

  def create
    @recurring_entry = RecurringEntry.new(recurring_entry_params)

    if @recurring_entry.save
      @recurring_entry.post_due_entries
      redirect_to recurring_entries_path, notice: "Recurring entry was successfully created."
    else
      render :new, status: :unprocessable_content
    end
  end

  def update
    if @recurring_entry.revise(recurring_entry_params)
      redirect_to recurring_entries_path, notice: "Recurring entry was successfully updated.", status: :see_other
    else
      render :edit, status: :unprocessable_content
    end
  end

  def destroy
    @recurring_entry.destroy!
    redirect_to recurring_entries_path, notice: "Recurring entry was successfully deleted. Its past entries were kept.", status: :see_other
  end

  private
    def set_recurring_entry
      @recurring_entry = Current.user.recurring_entries.find(params.expect(:id))
    end

    # As in EntryParams: a category_id that isn't the user's resolves to nil and fails validation
    def recurring_entry_params
      params.expect(recurring_entry: [ :amount, :description, :frequency, :starts_on, :active, :category_id ]).tap do |attrs|
        attrs[:category] = Current.user.categories.find_by(id: attrs.delete(:category_id)) if attrs.key?(:category_id)
      end
    end
end
