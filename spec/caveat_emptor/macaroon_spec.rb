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
end
