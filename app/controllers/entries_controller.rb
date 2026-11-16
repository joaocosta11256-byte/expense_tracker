class EntriesController < ApplicationController
  before_action :set_entry, only: %i[ show edit update destroy ]

  # GET /entries or /entries.json or /entries.csv
  def index
    @entries = Current.user.entries.in_month(params[:month]).includes(:category).order(date: :desc)

    respond_to do |format|
      format.html
      format.json
      format.csv do
        filename = params[:month].present? ? "entries-#{params[:month]}.csv" : "entries.csv"
        send_data Entry.to_csv(@entries), filename: filename, type: "text/csv"
      end
    end
  end

  # GET /entries/1 or /entries/1.json
  def show
  end

  # GET /entries/new
  def new
    @entry = Entry.new
  end

  # GET /entries/1/edit
  def edit
  end

  # POST /entries or /entries.json
  def create
    @entry = Entry.new(entry_params)

    respond_to do |format|
      if @entry.save
        format.html { redirect_to @entry, notice: "Entry was successfully created." }
        format.json { render :show, status: :created, location: @entry }
      else
        format.html { render :new, status: :unprocessable_content }
        format.json { render json: @entry.errors, status: :unprocessable_content }
      end
    end
  end

  # PATCH/PUT /entries/1 or /entries/1.json
  def update
    respond_to do |format|
      if @entry.update(entry_params)
        format.html { redirect_to @entry, notice: "Entry was successfully updated.", status: :see_other }
        format.json { render :show, status: :ok, location: @entry }
      else
        format.html { render :edit, status: :unprocessable_content }
        format.json { render json: @entry.errors, status: :unprocessable_content }
      end
    end
  end

  # DELETE /entries/1 or /entries/1.json
  def destroy
    @entry.destroy!

    respond_to do |format|
      format.html { redirect_to entries_path, notice: "Entry was successfully destroyed.", status: :see_other }
      format.json { head :no_content }
    end
  end

  private
    # Use callbacks to share common setup or constraints between actions.
    def set_entry
      @entry = Current.user.entries.find(params.expect(:id))
    end

    # Only allow a list of trusted parameters through.
    # A category_id that isn't the user's resolves to nil, so the entry fails validation instead of leaking into another account.
    def entry_params
      params.expect(entry: [ :amount, :date, :description, :category_id ]).tap do |attrs|
        attrs[:category] = Current.user.categories.find_by(id: attrs.delete(:category_id)) if attrs.key?(:category_id)
      end
    end
end
