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
end
