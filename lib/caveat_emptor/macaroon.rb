require_relative "serialization"
require_relative "protocol/v1"

# Main Macaroon entry point
#
# There are three steps in accepting macaroons:
#
# 1. Validate -> Is this token structurally valid?
# 2. Verify -> Cryptographic authentication step
# 3. Authorize -> Do the caveats pass?
module CaveatEmptor
  class Macaroon
    attr_reader :protocol_version, :location, :id, :caveats, :signature

    def initialize(protocol_version:, location:, id:, caveats:, signature:)
      @protocol_version = protocol_version
      @location = location
      @id = id
      @caveats = caveats
      @signature = signature
    end

    def ==(other)
      other.is_a?(Macaroon) &&
        protocol_version == other.protocol_version &&
        location == other.location &&
        id == other.id &&
        caveats == other.caveats &&
        signature == other.signature
    end
    alias_method :eql?, :==

    def attenuate(**caveats)
      unless caveats.size == 1
        raise ArgumentError,
          "attenuate requires exactly one caveat keyword argument, got #{caveats.size}"
      end
      name, value = caveats.first
      caveat_string = CaveatEmptor.predicates.format_caveat(name, value)
      CaveatEmptor::Protocol::V1.attenuate(self, caveat_string)
    end
  end
end
