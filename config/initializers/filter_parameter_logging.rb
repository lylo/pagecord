# Configure parameters to be partially matched (e.g. passw matches password) and filtered from the log file.
# Use this to limit dissemination of sensitive information.
# See the ActiveSupport::ParameterFilter documentation for supported notations and behaviors.
Rails.application.config.filter_parameters += [
  :passw, :secret, :token, :credential, :_key, :crypt, :salt, :certificate, :otp, :ssn, :code_verifier, /\Acode\z/
]

# Rails filters tokens from the query string and params, but not from the path.
module FilterTokensInPath
  def filtered_path
    super.sub(%r{(?<=/verify/|/password_resets/)[\w-]{20,}}, "[FILTERED]")
  end
end

ActionDispatch::Request.prepend FilterTokensInPath
