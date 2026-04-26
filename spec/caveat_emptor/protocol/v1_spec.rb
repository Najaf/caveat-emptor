require "spec_helper"
require "securerandom"

RSpec.describe CaveatEmptor::Protocol::V1 do
  it_behaves_like "a macaroon protocol", described_class, 1

  describe "known-answer tests" do
  end
end
