# frozen_string_literal: true

require "spec_helper"

RSpec.describe CaveatEmptor::Macaroon do
  subject(:macaroon) do
    described_class.new(
      protocol_version: 2,
      location: "https://example.com",
      id: "token-1234",
      caveats: ["account = 42"],
      signature: "abcdef1234567890"
    )
  end

  it "exposes protocol_version" do
    expect(macaroon.protocol_version).to eq(2)
  end

  it "exposes location" do
    expect(macaroon.location).to eq("https://example.com")
  end

  it "exposes id" do
    expect(macaroon.id).to eq("token-1234")
  end

  it "exposes caveats" do
    expect(macaroon.caveats).to eq(["account = 42"])
  end

  it "exposes signature" do
    expect(macaroon.signature).to eq("abcdef1234567890")
  end

  describe "#==" do
    let(:attrs) do
      {
        protocol_version: 1,
        location: "https://api.example.com",
        id: "client-7",
        caveats: ["method GET", "expiry 2026-04026"],
        signature: ("\x00" * 31 + "\x01").b
      }
    end

    let(:macaroon) { described_class.new(**attrs) }

    context "equivalence relation" do
      it "is reflexive" do
        expect(macaroon).to eq(macaroon)
      end

      it "is symmetric" do
        twin = described_class.new(**attrs)
        expect(macaroon == twin).to eq(twin == macaroon)
        expect(macaroon).to eq(twin)
      end

      it "is transitive" do
        a = described_class.new(**attrs)
        b = described_class.new(**attrs)
        c = described_class.new(**attrs)
        expect(a).to eq(b)
        expect(b).to eq(c)
        expect(a).to eq(c)
      end
    end

    context "value equality" do
      it "considers two macaroons equal when all fields match" do
        expect(described_class.new(**attrs)).to eq(described_class.new(**attrs))
      end
    end

    context "field differences" do
      it "is not equal when protocol version differs" do
        other = described_class.new(**attrs.merge(protocol_version: 2))
        expect(macaroon).not_to eq(other)
      end

      it "is not equal when location differs" do
        other = described_class.new(**attrs.merge(location: "https://other/"))
        expect(macaroon).not_to eq(other)
      end

      it "is not equal when id differs" do
        other = described_class.new(**attrs.merge(id: "different-id"))
        expect(macaroon).not_to eq(other)
      end

      it "is not equal when caveats differ in content" do
        other = described_class.new(**attrs.merge(caveats: ["method = POST"]))
        expect(macaroon).not_to eq(other)
      end

      it "is not equal when caveats differ in order" do
        reversed = described_class.new(**attrs.merge(caveats: attrs[:caveats].reverse))
        expect(macaroon).not_to eq(reversed)
      end

      it "is not equal when caveats differ in count" do
        one_more = described_class.new(**attrs.merge(caveats: attrs[:caveats] + ["extra"]))
        expect(macaroon).not_to eq(one_more)
      end

      it "is not equal when signature differs by a single byte" do
        different_sig = attrs[:signature].dup
        different_sig.setbyte(0, different_sig.getbyte(0) ^ 0x01)  # flip one bit
        other = described_class.new(**attrs.merge(signature: different_sig))
        expect(macaroon).not_to eq(other)
      end
    end

    context "type safety" do
      it "is not equal to nil" do
        expect(macaroon).not_to eq(nil)
      end

      it "does not raise when compared with arbitrary types" do
        expect { macaroon == "string" }.not_to raise_error
        expect { macaroon == 42 }.not_to raise_error
        expect { macaroon.nil? }.not_to raise_error
        expect { macaroon == [] }.not_to raise_error
      end
    end
  end

  describe "#attenuate" do
    let(:root_key) { SecureRandom.bytes(32) }
    let(:macaroon) do
      CaveatEmptor::Protocol::V1.mint(
        root_key: root_key,
        location: "https://api.example.com",
        id: "client-7"
      )
    end

    before do
      CaveatEmptor.predicates.register(:expires_at,
        description: "Token expires at the given time.",
        format: ->(time) { "expires_at #{time.utc.iso8601}" },
        authorize: ->(value, _ctx) { Time.now < Time.iso8601(value) })
    end

    after do
      # Reset the global registry so tests don't leak predicate registrations
      CaveatEmptor.instance_variable_set(:@predicates, nil)
    end

    it "returns a new Macaroon" do
      attenuated = macaroon.attenuate(expires_at: Time.now + 60)
      expect(attenuated).to be_a(described_class)
    end

    it "does not mutate the receiver" do
      original_caveats = macaroon.caveats
      original_signature = macaroon.signature
      macaroon.attenuate(expires_at: Time.now + 60)
      expect(macaroon.caveats).to eq(original_caveats)
      expect(macaroon.signature).to eq(original_signature)
    end

    it "appends the formatted caveat string to the new macaroon" do
      time = Time.utc(2026, 6, 1, 12, 0, 0)
      attenuated = macaroon.attenuate(expires_at: time)
      expect(attenuated.caveats).to eq(["expires_at 2026-06-01T12:00:00Z"])
    end

    it "advances the signature chain" do
      attenuated = macaroon.attenuate(expires_at: Time.now + 60)
      expect(attenuated.signature).not_to eq(macaroon.signature)
    end

    it "preserves location and id" do
      attenuated = macaroon.attenuate(expires_at: Time.now + 60)
      expect(attenuated.location).to eq(macaroon.location)
      expect(attenuated.id).to eq(macaroon.id)
    end

    it "preserves protocol_version" do
      attenuated = macaroon.attenuate(expires_at: Time.now + 60)
      expect(attenuated.protocol_version).to eq(macaroon.protocol_version)
    end

    it "supports chained attenuation" do
      CaveatEmptor.predicates.register(:other,
        description: "Other.",
        format: ->(v) { "other #{v}" },
        authorize: ->(_v, _ctx) { true })

      twice = macaroon
        .attenuate(expires_at: Time.now + 60)
        .attenuate(other: "value")

      expect(twice.caveats.length).to eq(2)
      expect(twice.caveats.last).to eq("other value")
    end

    it "rejects positional string arguments" do
      expect { macaroon.attenuate("expires_at 2026-06-01T12:00:00Z") }
        .to raise_error(ArgumentError)
    end

    it "rejects calls with no caveat" do
      expect { macaroon.attenuate }.to raise_error(ArgumentError)
    end

    it "rejects calls with multiple caveats" do
      CaveatEmptor.predicates.register(:other,
        description: "Other.",
        format: ->(v) { "other #{v}" },
        authorize: ->(_v, _ctx) { true })

      expect {
        macaroon.attenuate(expires_at: Time.now + 60, other: "value")
      }.to raise_error(ArgumentError, /one/)
    end

    it "raises UnknownPredicateError for unregistered predicates" do
      expect { macaroon.attenuate(not_registered: "value") }
        .to raise_error(CaveatEmptor::UnknownPredicateError, /not_registered/)
    end

    it "delegates to CaveatEmptor.attenuate rather than reaching into a protocol version" do
      allow(CaveatEmptor).to receive(:attenuate).and_call_original
      time = Time.utc(2026, 6, 1, 12, 0, 0)
      macaroon.attenuate(expires_at: time)
      expect(CaveatEmptor).to have_received(:attenuate)
        .with(macaroon, "expires_at 2026-06-01T12:00:00Z")
    end
  end
end
