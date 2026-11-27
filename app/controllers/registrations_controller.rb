class RegistrationsController < ApplicationController
  include PendingTwoFactor

  allow_unauthenticated_access
  before_action :redirect_signed_in_user
  rate_limit to: 10, within: 3.minutes, only: :create, with: -> { redirect_to new_registration_path, alert: "Try again later." }

  def new
    @user = User.new
  end

  def create
    @user = User.new(params.expect(user: [ :email_address, :password, :password_confirmation ]))

    if @user.save
      begin_two_factor_for @user
    else
      render :new, status: :unprocessable_content
    end
  end
end
