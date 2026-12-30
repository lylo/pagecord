# Rails sets the key digest after initialisation, so the old key can only be derived then.
Rails.application.config.after_initialize do |app|
  if previous_secret = ENV["PREVIOUS_SECRET_KEY_BASE"].presence
    SignedGlobalID.verifier.rotate(app.key_generator(previous_secret).generate_key("signed_global_ids"))
  end
end
