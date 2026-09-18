# Zeitwerk's main autoloader isn't set up until the finisher stage, which
# runs after config/initializers/*.rb, so PhoneNumberStrategy can't be
# referenced directly here. Defer to config.to_prepare, which runs after
# autoloading is ready (this worked "by accident" under the old classic
# autoloader, which hooked const_missing much earlier in boot).
Rails.application.config.to_prepare do
  Warden::Strategies.add(:phone_number, PhoneNumberStrategy)
end
