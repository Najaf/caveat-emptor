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

    # Helper: flip exactly one bit so the signature stays the same length but differs.
    def flip_one_bit(bytes)
      flipped = bytes.dup
      flipped.setbyte(0, flipped.getbyte(0) ^ 0x01)
      flipped
    end
  end
end
