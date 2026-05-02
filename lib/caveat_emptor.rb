# frozen_string_literal: true

require "base64"
require "securerandom"

require_relative "caveat_emptor/version"
require_relative "caveat_emptor/macaroon"
require_relative "caveat_emptor/predicate_registry"
require_relative "caveat_emptor/default_predicates"
require_relative "caveat_emptor/rack_predicates"

module CaveatEmptor
  class Error < StandardError; end

  class UnknownPredicateError < Error; end

  class InvalidCaveatError < Error; end

  class AuthorizationError < Error; end

  class CaveatViolationError < Error; end

  KEY_SIZE = 32

  def self.generate_key(format: :raw)
    bytes = SecureRandom.bytes(KEY_SIZE)

    case format
    when :raw then bytes
    when :hex then bytes.unpack1("H*")
    when :base64 then Base64.urlsafe_encode64(bytes, padding: false)
    else raise ArgumentError, "unknown format: #{format.inspect}"
    end
  end

  def self.mint(root_key:, location:, id:)
    Protocol::V1.mint(root_key: root_key, location: location, id: id)
  end

  def self.attenuate(macaroon, caveat)
    Protocol::V1.attenuate(macaroon, caveat)
  end

  def self.predicates
    @predicates ||= PredicateRegistry.new
  end

  def self.authorize!(macaroon, context)
    macaroon.caveats.each do |caveat_string|
      caveat = predicates.parse(caveat_string)
      unless caveat.satisfies?(context)
        raise AuthorizationError, "caveat not satisfied: #{caveat_string}"
      end
    end
    macaroon
  end

  def self.verify!(root_key, macaroon)
    Protocol::V1.verify!(root_key, macaroon)
  end
end
