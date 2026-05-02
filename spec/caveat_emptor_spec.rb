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
end
