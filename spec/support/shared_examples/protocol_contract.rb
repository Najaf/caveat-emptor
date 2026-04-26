RSpec.shared_examples "a macaroon protocol" do |protocol_module, version_number|
  describe "mint contract" do
    let(:root_key) { SecureRandom.bytes(32) }
    let(:location) { "https://api.example.com/" }
    let(:id) { "client-7" }

    subject(:macaroon) { protocol_module.mint(root_key: root_key, location: location, id: id) }

    it "returns a Macaroon" do
      expect(macaroon).to be_a(CaveatEmptor::Macaroon)
    end

    it "sets the protocol_version" do
      expect(macaroon.protocol_version).to eq(version_number)
    end

    it "preserves the location" do
      expect(macaroon.location).to eq(location)
    end

    it "preserves the id" do
      expect(macaroon.id).to eq(id)
    end

    it "starts with no caveats" do
      expect(macaroon.caveats).to eq([])
    end

    it "produces a deterministic signature for the same inputs" do
      twin = protocol_module.mint(root_key: root_key, location: location, id: id)
      expect(macaroon.signature).to eq(twin.signature)
    end

    it "produces different signatures for different root keys" do
      other_key = SecureRandom.bytes(32)
      other = protocol_module.mint(root_key: other_key, location: location, id: id)
      expect(macaroon.signature).not_to eq(other.signature)
    end

    it "produces different signatures for different ids" do
      other = protocol_module.mint(root_key: root_key, location: location, id: "different-id")
      expect(macaroon.signature).not_to eq(other.signature)
    end

    it "produces the same signature regardless of location" do
      other = protocol_module.mint(root_key: root_key, location: "https://different/", id: id)
      expect(macaroon.signature).to eq(other.signature)
    end

    describe ".verify!" do
      let(:macaroon) { described_class.mint(root_key: root_key, location: location, id: id) }

      it "returns the macaroon when verification succeeds" do
        expect(described_class.verify!(root_key, macaroon)).to eq(macaroon)
      end

      it "raises when the root key is wrong" do
        wrong_key = SecureRandom.bytes(32)
        expect { described_class.verify!(wrong_key, macaroon) }.to raise_error(StandardError)
      end

      it "raises when the signature has been tampered with" do
        tampered = CaveatEmptor::Macaroon.new(
          protocol_version: macaroon.protocol_version,
          location: macaroon.location,
          id: macaroon.id,
          caveats: macaroon.caveats,
          signature: flip_one_bit(macaroon.signature)
        )
        expect { described_class.verify!(root_key, tampered) }.to raise_error(StandardError)
      end

      it "raises when the id has been tampered with" do
        tampered = CaveatEmptor::Macaroon.new(
          protocol_version: macaroon.protocol_version,
          location: macaroon.location,
          id: "different-id",
          caveats: macaroon.caveats,
          signature: macaroon.signature
        )
        expect { described_class.verify!(root_key, tampered) }.to raise_error(StandardError)
      end

      it "succeeds when only the location has been changed" do
        relocated = CaveatEmptor::Macaroon.new(
          protocol_version: macaroon.protocol_version,
          location: "https://different-location/",
          id: macaroon.id,
          caveats: macaroon.caveats,
          signature: macaroon.signature
        )
        expect(described_class.verify!(root_key, relocated)).to eq(relocated)
      end
    end

    describe "mint and verify round-trip" do
      it "verifies a freshly-minted macaroon" do
        macaroon = described_class.mint(root_key: root_key, location: location, id: id)
        expect(described_class.verify!(root_key, macaroon)).to eq(macaroon)
      end

      it "verifies a freshly-minted macaroon with a different id" do
        macaroon = described_class.mint(root_key: root_key, location: location, id: "another-id")
        expect(described_class.verify!(root_key, macaroon)).to eq(macaroon)
      end
    end

    describe ".attenuate" do
      let(:root_macaroon) { described_class.mint(root_key: root_key, location: location, id: id) }

      it "returns a Macaroon" do
        attenuated = described_class.attenuate(root_macaroon, "method = GET")
        expect(attenuated).to be_a(CaveatEmptor::Macaroon)
      end

      it "preserves the protocol_version" do
        attenuated = described_class.attenuate(root_macaroon, "method = GET")
        expect(attenuated.protocol_version).to eq(root_macaroon.protocol_version)
      end

      it "preserves the location" do
        attenuated = described_class.attenuate(root_macaroon, "method = GET")
        expect(attenuated.location).to eq(root_macaroon.location)
      end

      it "preserves the id" do
        attenuated = described_class.attenuate(root_macaroon, "method = GET")
        expect(attenuated.id).to eq(root_macaroon.id)
      end

      it "appends the new caveat" do
        attenuated = described_class.attenuate(root_macaroon, "method = GET")
        expect(attenuated.caveats).to eq(["method = GET"])
      end

      it "appends to existing caveats in order" do
        once = described_class.attenuate(root_macaroon, "method = GET")
        twice = described_class.attenuate(once, "expires_at < 2026-04-26T00:00:00Z")
        expect(twice.caveats).to eq([
          "method = GET",
          "expires_at < 2026-04-26T00:00:00Z"
        ])
      end

      it "produces a different signature than the parent" do
        attenuated = described_class.attenuate(root_macaroon, "method = GET")
        expect(attenuated.signature).not_to eq(root_macaroon.signature)
      end

      it "does not mutate the parent macaroon" do
        original_caveats = root_macaroon.caveats
        original_signature = root_macaroon.signature

        described_class.attenuate(root_macaroon, "method = GET")

        expect(root_macaroon.caveats).to eq(original_caveats)
        expect(root_macaroon.signature).to eq(original_signature)
      end

      it "is deterministic for the same parent and caveat" do
        a = described_class.attenuate(root_macaroon, "method = GET")
        b = described_class.attenuate(root_macaroon, "method = GET")
        expect(a.signature).to eq(b.signature)
      end

      it "produces different signatures for different caveats" do
        a = described_class.attenuate(root_macaroon, "method = GET")
        b = described_class.attenuate(root_macaroon, "method = POST")
        expect(a.signature).not_to eq(b.signature)
      end

      it "produces different signatures for the same caveats in different orders" do
        forward = described_class.attenuate(
          described_class.attenuate(root_macaroon, "method = GET"),
          "expires_at < 2026-04-26T00:00:00Z"
        )
        reverse = described_class.attenuate(
          described_class.attenuate(root_macaroon, "expires_at < 2026-04-26T00:00:00Z"),
          "method = GET"
        )
        expect(forward.signature).not_to eq(reverse.signature)
      end
    end

    describe ".attenuate with verify!" do
      let(:root_macaroon) { described_class.mint(root_key: root_key, location: location, id: id) }

      it "verifies an attenuated macaroon" do
        attenuated = described_class.attenuate(root_macaroon, "method = GET")
        expect(described_class.verify!(root_key, attenuated)).to eq(attenuated)
      end

      it "verifies a deeply-attenuated macaroon" do
        chain = root_macaroon
        5.times { |i| chain = described_class.attenuate(chain, "caveat #{i}") }
        expect(described_class.verify!(root_key, chain)).to eq(chain)
      end

      it "rejects an attenuated macaroon when a caveat has been altered" do
        attenuated = described_class.attenuate(root_macaroon, "method = GET")
        tampered = CaveatEmptor::Macaroon.new(
          protocol_version: attenuated.protocol_version,
          location: attenuated.location,
          id: attenuated.id,
          caveats: ["method = POST"],
          signature: attenuated.signature
        )
        expect { described_class.verify!(root_key, tampered) }.to raise_error(StandardError)
      end

      it "rejects an attenuated macaroon when a caveat has been removed" do
        attenuated = described_class.attenuate(root_macaroon, "method = GET")
        stripped = CaveatEmptor::Macaroon.new(
          protocol_version: attenuated.protocol_version,
          location: attenuated.location,
          id: attenuated.id,
          caveats: [],
          signature: attenuated.signature
        )
        expect { described_class.verify!(root_key, stripped) }.to raise_error(StandardError)
      end

      it "rejects an attenuated macaroon when a caveat has been appended without re-HMACing" do
        attenuated = described_class.attenuate(root_macaroon, "method = GET")
        extended = CaveatEmptor::Macaroon.new(
          protocol_version: attenuated.protocol_version,
          location: attenuated.location,
          id: attenuated.id,
          caveats: attenuated.caveats + ["expires_at < 2026-04-26T00:00:00Z"],
          signature: attenuated.signature
        )
        expect { described_class.verify!(root_key, extended) }.to raise_error(StandardError)
      end

      it "rejects an attenuated macaroon when caveats have been reordered" do
        once = described_class.attenuate(root_macaroon, "method = GET")
        twice = described_class.attenuate(once, "expires_at < 2026-04-26T00:00:00Z")

        reordered = CaveatEmptor::Macaroon.new(
          protocol_version: twice.protocol_version,
          location: twice.location,
          id: twice.id,
          caveats: twice.caveats.reverse,
          signature: twice.signature
        )
        expect { described_class.verify!(root_key, reordered) }.to raise_error(StandardError)
      end
    end

    def flip_one_bit(bytes)
      flipped = bytes.dup
      flipped.setbyte(0, flipped.getbyte(0) ^ 0x01)
      flipped
    end
  end
end
