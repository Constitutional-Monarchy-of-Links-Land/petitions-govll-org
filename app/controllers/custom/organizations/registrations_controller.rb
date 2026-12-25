load Rails.root.join("app", "controllers", "organizations", "registrations_controller.rb")

# GovLL: sign-up can be paused (Setting "govll.signup_closed") while email is not working.
class Organizations::RegistrationsController
  prepend_before_action :govll_signup_closed, only: [:new, :create]

  private

    def govll_signup_closed
      render "govll/signup_closed", layout: "devise" if Setting["govll.signup_closed"].present?
    end
end
