class SavingsContributionsController < ApplicationController
  before_action :set_savings_goal

  def create
    @contribution = SavingsContribution.new(contribution_params.merge(savings_goal: @savings_goal, withdrawal: params.key?(:withdraw)))

    if @savings_goal.with_lock { @contribution.save }
      redirect_to @savings_goal, notice: @contribution.withdrawal ? "Money withdrawn." : "Money added."
    else
      render "savings_goals/show", status: :unprocessable_content
    end
  end

  def destroy
    if @savings_goal.with_lock { @savings_goal.contributions.find(params.expect(:id)).destroy }
      redirect_to @savings_goal, notice: "Contribution was successfully deleted.", status: :see_other
    else
      redirect_to @savings_goal, alert: "That money was already withdrawn. Delete the withdrawal first.", status: :see_other
    end
  end

  private
    def set_savings_goal
      @savings_goal = Current.user.savings_goals.find(params.expect(:savings_goal_id))
    end

    def contribution_params
      params.expect(savings_contribution: [ :amount, :date ])
    end
end
