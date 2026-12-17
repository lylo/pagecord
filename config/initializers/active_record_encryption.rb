# Active Record encryption keys are derived from secret_key_base, so rotating it
# makes every encrypted column unreadable.
Rails.application.config.active_record.encryption.then do |encryption|
  generator = Rails.application.key_generator

  encryption.primary_key = generator.generate_key("active record encryption primary key", 32).unpack1("H*")
  encryption.deterministic_key = generator.generate_key("active record encryption deterministic key", 32).unpack1("H*")
  encryption.key_derivation_salt = generator.generate_key("active record encryption key derivation salt", 32).unpack1("H*")
end
