# frozen_string_literal: true

RSpec.describe CaveatEmptor do
  it "has a version number" do
    expect(CaveatEmptor::VERSION).not_to be_nil
  end

  describe ".generate_key" do
    let(:bytes) { "\x00\x01\x02\x03\x04\x05\x06\x07\x08\x09\x0a\x0b\x0c\x0d\x0e\x0f\x10\x11\x12\x13\x14\x15\x16\x17\x18\x19\x1a\x1b\x1c\x1d\x1e\x1f".b }

    before do
      allow(SecureRandom).to receive(:bytes).with(32).and_return(bytes)
    end

    it "returns raw bytes by default" do
      expect(described_class.generate_key).to eq(bytes)
      expect(SecureRandom).to have_received(:bytes).with(32)
    end

    it "returns hex when format: :hex" do
      expect(described_class.generate_key(format: :hex)).to eq("000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f")
      expect(SecureRandom).to have_received(:bytes).with(32)
    end

    it "returns urlsafe base64 without padding when format: :base64" do
      expect(described_class.generate_key(format: :base64)).to eq("AAECAwQFBgcICQoLDA0ODxAREhMUFRYXGBkaGxwdHh8")
      expect(SecureRandom).to have_received(:bytes).with(32)
    end

    it "raises on unknown formats" do
      expect { described_class.generate_key(format: :nope) }.to raise_error(ArgumentError, /unknown format/)
    end
  end

  describe ".mint" do
    let(:root_key) { "root-key-bytes".b }
    let(:location) { "https://api.example.com/" }
    let(:id) { "client-7" }
    let(:macaroon) { instance_double(CaveatEmptor::Macaroon) }

    before do
      allow(CaveatEmptor::Protocol::V1).to receive(:mint).and_return(macaroon)
    end

    it "delegates to Protocol::V1.mint" do
      expect(described_class.mint(root_key: root_key, location: location, id: id)).to eq(macaroon)
      expect(CaveatEmptor::Protocol::V1).to have_received(:mint).with(root_key: root_key, location: location, id: id)
    end
  end

  describe ".attenuate" do
    let(:macaroon) { instance_double(CaveatEmptor::Macaroon) }
    let(:attenuated) { instance_double(CaveatEmptor::Macaroon) }
    let(:caveat) { "method = GET" }

    before do
      allow(CaveatEmptor::Protocol::V1).to receive(:attenuate).and_return(attenuated)
    end

    it "delegates to Protocol::V1.attenuate" do
      expect(described_class.attenuate(macaroon, caveat)).to eq(attenuated)
      expect(CaveatEmptor::Protocol::V1).to have_received(:attenuate).with(macaroon, caveat)
    end
  end

  describe ".verify!" do
    let(:root_key) { "root-key-bytes".b }
    let(:macaroon) { instance_double(CaveatEmptor::Macaroon) }
    let(:verified) { instance_double(CaveatEmptor::Macaroon) }

    before do
      allow(CaveatEmptor::Protocol::V1).to receive(:verify!).and_return(verified)
    end

    it "delegates to Protocol::V1.verify!" do
      expect(described_class.verify!(root_key, macaroon)).to eq(verified)
      expect(CaveatEmptor::Protocol::V1).to have_received(:verify!).with(root_key, macaroon)
    end
  end

  describe ".predicates" do
    after { described_class.instance_variable_set(:@predicates, nil) }

    it "returns a PredicateRegistry instance" do
      expect(described_class.predicates).to be_a(CaveatEmptor::PredicateRegistry)
    end

    it "returns the same registry across calls" do
      expect(described_class.predicates).to be(described_class.predicates)
    end

    it "lazily initializes a fresh registry on first access" do
      described_class.instance_variable_set(:@predicates, nil)
      registry = described_class.predicates
      expect(registry.names).to eq([])
    end
  end

  describe ".authorize!" do
    let(:root_key) { SecureRandom.bytes(32) }

    let(:macaroon) do
      CaveatEmptor::Protocol::V1.mint(
        root_key: root_key,
        location: "https://api.example.com",
        id: "client-7"
      )
    end

    before do
      described_class.predicates.register(:expires_at,
        description: "Token expires at the given time.",
        format: ->(time) { "expires_at #{time.utc.iso8601}" },
        authorize: ->(value, _ctx) { Time.now < Time.iso8601(value) })

      described_class.predicates.register(:method_in,
        description: "Request method must be in the listed methods.",
        format: ->(methods) { "method_in #{methods.map { |m| m.to_s.upcase }.join(",")}" },
        authorize: ->(value, ctx) { value.split(",").include?(ctx.fetch("REQUEST_METHOD")) })
    end

    after do
      described_class.instance_variable_set(:@predicates, nil)
    end

    describe "with no caveats" do
      it "returns the macaroon" do
        expect(described_class.authorize!(macaroon, {})).to eq(macaroon)
      end
    end

    describe "with a single satisfied caveat" do
      it "returns the macaroon" do
        attenuated = macaroon.attenuate(expires_at: Time.now + 60)
        expect(described_class.authorize!(attenuated, {})).to eq(attenuated)
      end
    end

    describe "with a single unsatisfied caveat" do
      it "raises AuthorizationError" do
        attenuated = macaroon.attenuate(expires_at: Time.now - 60)
        expect { described_class.authorize!(attenuated, {}) }
          .to raise_error(CaveatEmptor::AuthorizationError)
      end
    end

    describe "with multiple caveats" do
      it "returns the macaroon when all are satisfied" do
        attenuated = macaroon
          .attenuate(expires_at: Time.now + 60)
          .attenuate(method_in: [:get, :post])

        ctx = {"REQUEST_METHOD" => "GET"}
        expect(described_class.authorize!(attenuated, ctx)).to eq(attenuated)
      end

      it "raises AuthorizationError when any caveat is not satisfied" do
        attenuated = macaroon
          .attenuate(expires_at: Time.now + 60)
          .attenuate(method_in: [:get])

        ctx = {"REQUEST_METHOD" => "DELETE"}
        expect { described_class.authorize!(attenuated, ctx) }
          .to raise_error(CaveatEmptor::AuthorizationError)
      end

      it "raises AuthorizationError when the first caveat fails (short-circuit)" do
        attenuated = macaroon
          .attenuate(expires_at: Time.now - 60)
          .attenuate(method_in: [:get])

        ctx = {"REQUEST_METHOD" => "GET"}
        expect { described_class.authorize!(attenuated, ctx) }
          .to raise_error(CaveatEmptor::AuthorizationError)
      end
    end

    describe "context passing" do
      it "passes the context to each predicate's authorize lambda" do
        attenuated = macaroon.attenuate(method_in: [:get, :post])
        ctx = {"REQUEST_METHOD" => "POST"}
        expect(described_class.authorize!(attenuated, ctx)).to eq(attenuated)
      end
    end

    describe "error propagation from parsing" do
      it "raises UnknownPredicateError when a caveat references an unregistered predicate" do
        # Construct a macaroon with a raw caveat string (via the protocol layer)
        # that references a predicate the registry doesn't know about
        bad = CaveatEmptor::Protocol::V1.attenuate(macaroon, "not_registered some_value")

        expect { described_class.authorize!(bad, {}) }
          .to raise_error(CaveatEmptor::UnknownPredicateError, /not_registered/)
      end

      it "raises InvalidCaveatError when a caveat string is malformed" do
        bad = CaveatEmptor::Protocol::V1.attenuate(macaroon, "no_value_just_a_name")

        expect { described_class.authorize!(bad, {}) }
          .to raise_error(CaveatEmptor::InvalidCaveatError)
      end
    end

    describe "error propagation from predicate evaluation" do
      it "raises CaveatViolationError when a predicate's authorize lambda raises" do
        described_class.predicates.register(:buggy,
          description: "Always raises.",
          format: ->(v) { "buggy #{v}" },
          authorize: ->(_v, _ctx) { raise StandardError, "boom" })

        attenuated = macaroon.attenuate(buggy: "anything")
        expect { described_class.authorize!(attenuated, {}) }
          .to raise_error(CaveatEmptor::CaveatViolationError, /buggy/)
      end

      it "raises CaveatViolationError when context is missing required keys" do
        attenuated = macaroon.attenuate(method_in: [:get])
        # Context lacks REQUEST_METHOD
        expect { described_class.authorize!(attenuated, {}) }
          .to raise_error(CaveatEmptor::CaveatViolationError, /method_in/)
      end
    end

    describe "return value" do
      it "returns the macaroon on success (for chaining)" do
        attenuated = macaroon.attenuate(expires_at: Time.now + 60)
        result = described_class.authorize!(attenuated, {})
        expect(result).to be_a(CaveatEmptor::Macaroon)
        expect(result).to eq(attenuated)
      end
    end
  end
end
