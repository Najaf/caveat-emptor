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
  end
end
