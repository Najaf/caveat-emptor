require "securerandom"
require "openssl"

module CaveatEmptor
  module Protocol
    module V1
      VERSION = 1
      HMAC_ALGORITHM = "SHA256"

      module_function

      def mint(root_key:, location:, id:)
        Macaroon.new(
          location: location,
          id: id,
          caveats: [],
          signature: initial_signature(root_key, id),
          protocol_version: 1
        )
      end

      def initial_signature(root_key, id)
        OpenSSL::HMAC.digest(HMAC_ALGORITHM, root_key, version_prefixed_id(id))
      end

      def version_prefixed_id(id)
        [VERSION].pack("C") + [id.bytesize].pack("N") + id.b
      end
    end
  end
end
