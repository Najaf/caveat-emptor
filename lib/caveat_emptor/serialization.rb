require "json"
require "base64"

module CaveatEmptor
  module Seralization
    FORMAT_JSON = 0x01
    FORMAT_MSGPACK = 0x02

    def serialize(macaroon, format: FORMAT_JSON)
      framed = format.chr + encode_json(macaroon)
      Base64.urlsafe_encode64(framed)
    end

    def deserialize(macaroon)
      raw = Base64.urlsafe_decode64(macaroon)
      raw.getbyte(0)
      raw.byteslice(1..)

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
