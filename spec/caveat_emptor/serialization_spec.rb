require "spec_helper"

RSpec.describe CaveatEmptor::Serialization do
  let(:macaroon) do
    CaveatEmptor::Macaroon.new(
      protocol_version: 1,
      location: "https://api.example.com/",
      id: "client-7",
      caveats: ["method = GET", "expires_at < 2026-04-26T00:00:00Z"],
      signature: ("\x00" * 31 + "\x01").b
    )
  end

  it "round-trips a macaroon through JSON" do
    encoded = described_class.serialize(macaroon)
    decoded = described_class.deserialize(encoded)
    expect(decoded).to eq(macaroon)
  end

  it "round-trips a macaroon with no caveats" do
    root = CaveatEmptor::Macaroon.new(
      protocol_version: 1,
      location: "x",
      id: "y",
      caveats: [],
      signature: ("\x00" * 32).b
    )
    expect(described_class.deserialize(described_class.serialize(root, format: :json))).to eq(root)
  end

  it "produces a base64url string with no padding" do
    encoded = described_class.serialize(macaroon, format: :json)
    expect(encoded).to match(/\A[A-Za-z0-9_-]+\z/)
  end
end
