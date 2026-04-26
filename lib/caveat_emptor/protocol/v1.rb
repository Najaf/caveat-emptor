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

      def verify!(root_key, macaroon)
        challenge_signature = macaroon.signature
        computed_signature = compute_expected_signature(root_key, macaroon)
        raise "Verification failed" unless secure_compare(challenge_signature, computed_signature)
        macaroon
      end

      def compute_expected_signature(root_key, macaroon)
        computed_signature = initial_signature(root_key, macaroon.id)
        macaroon.caveats.each do |caveat|
          computed_signature = OpenSSL::HMAC.digest(HMAC_ALGORITHM, computed_signature, caveat)
        end
        computed_signature
      end

      def initial_signature(root_key, id)
        OpenSSL::HMAC.digest(HMAC_ALGORITHM, root_key, version_prefixed_id(id))
      end

      def secure_compare(a, b)
        OpenSSL.fixed_length_secure_compare(a, b)
      end

      def version_prefixed_id(id)
        [VERSION].pack("C") + [id.bytesize].pack("N") + id.b
      end
    end
  end
end
