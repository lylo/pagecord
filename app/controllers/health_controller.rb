class HealthController < Rails::HealthController
  before_action { response.set_header "Revision", Rails.application.revision }
end
