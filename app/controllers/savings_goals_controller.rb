class SavingsGoalsController < ApplicationController
  before_action :set_savings_goal, only: %i[ show edit update destroy ]

  def index
    @savings_goals = Current.user.savings_goals.includes(:contributions).order(:name)
  end

  def show
    @contribution = SavingsContribution.new(date: Date.current)
  end

  def new
    @savings_goal = Current.user.savings_goals.build
  end

  def edit
  end

  def create
    @savings_goal = Current.user.savings_goals.build(savings_goal_params)

    if @savings_goal.save
      redirect_to @savings_goal, notice: "Savings goal was successfully created."
    else
      render :new, status: :unprocessable_content
    end
  end

  def update
    # Locked like the contributions, so a withdrawal at the same time can't overdraw the goal
    if @savings_goal.with_lock { @savings_goal.update(savings_goal_params) }
      redirect_to @savings_goal, notice: "Savings goal was successfully updated.", status: :see_other
    else
      render :edit, status: :unprocessable_content
    end
  end

  def destroy
    @savings_goal.destroy!
    redirect_to savings_goals_path, notice: "Savings goal was successfully deleted.", status: :see_other
  end

  private
    def set_savings_goal
      @savings_goal = Current.user.savings_goals.find(params.expect(:id))
    end

    def savings_goal_params
      params.expect(savings_goal: [ :name, :target_amount, :starting_amount, :target_date ])
    end
end
