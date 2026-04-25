require "json"
require "base64"

module CaveatEmptor
  module Serialization
    FORMATS = {
      json: 0x01,
      msgpack: 0x02
    }

    class << self
      def serialize(macaroon, format: :json)
        framed = FORMATS[format].chr + encode_json(macaroon)
        Base64.urlsafe_encode64(framed, padding: false)
      end

      def deserialize(macaroon)
        raw = Base64.urlsafe_decode64(macaroon)
        format = raw.getbyte(0)
        raise "Only JSON format implemented" unless format == FORMATS[:json]
        payload_bytes = raw.byteslice(1..)
        decode_json(payload_bytes)
      end

      private

      def encode_json(macaroon)
        JSON.generate(
          {
            protocol_version: macaroon.protocol_version,
            location: macaroon.location,
            id: macaroon.id,
            caveats: macaroon.caveats,
            signature: Base64.strict_encode64(macaroon.signature)
          }
        ).b
      end

      def decode_json(payload_bytes)
        json = JSON.parse(payload_bytes)
        Macaroon.new(
          protocol_version: json["protocol_version"],
          location: json["location"],
          id: json["id"],
          caveats: json["caveats"],
          signature: Base64.strict_decode64(json["signature"])
        )
      end
    end
  end
end
