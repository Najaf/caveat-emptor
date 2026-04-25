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
  end
end
