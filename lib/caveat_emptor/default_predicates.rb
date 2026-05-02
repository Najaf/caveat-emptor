require "time"

module CaveatEmptor
  module DefaultPredicates
    def self.register_into(registry)
      registry.register(:expires_at,
        description: "Token expires at the given time (ISO 8601 UTC).",
        format: ->(time) { "expires_at #{time.utc.iso8601}" },
        authorize: ->(value, _ctx) { Time.now < Time.iso8601(value) })
      nil
    end
  end
end
