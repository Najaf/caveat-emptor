require "spec_helper"

RSpec.describe CaveatEmptor::DefaultPredicates do
  let(:registry) { CaveatEmptor::PredicateRegistry.new }

  before { described_class.register_into(registry) }

  describe "expires_at" do
    let(:expiry) { Time.utc(2026, 6, 1, 12, 0, 0) }

    describe "format" do
      it "produces a caveat string with the time in ISO 8601" do
        caveat = registry.format_caveat(:expires_at, expiry)
        expect(caveat).to eq("expires_at 2026-06-01T12:00:00Z")
      end

      it "produces output that round-trips through Time.iso8601" do
        caveat = registry.format_caveat(:expires_at, expiry)
        _name, value = caveat.split(" ", 2)
        expect(Time.iso8601(value)).to eq(expiry)
      end
    end

    describe "authorize" do
      it "is true when the current time is before the expiry" do
        caveat = registry.parse("expires_at 2099-01-01T00:00:00Z")
        expect(caveat.satisfies?({})).to be true
      end

      it "is false when the current time is after the expiry" do
        caveat = registry.parse("expires_at 2000-01-01T00:00:00Z")
        expect(caveat.satisfies?({})).to be false
      end

      it "is false when the current time is exactly at the expiry" do
        frozen_now = Time.utc(2026, 6, 1, 12, 0, 0)
        allow(Time).to receive(:now).and_return(frozen_now)

        caveat = registry.parse("expires_at 2026-06-01T12:00:00Z")
        expect(caveat.satisfies?({})).to be false
      end

      it "is true one second before the expiry" do
        frozen_now = Time.utc(2026, 6, 1, 11, 59, 59)
        allow(Time).to receive(:now).and_return(frozen_now)

        caveat = registry.parse("expires_at 2026-06-01T12:00:00Z")
        expect(caveat.satisfies?({})).to be true
      end

      it "is false one second after the expiry" do
        frozen_now = Time.utc(2026, 6, 1, 12, 0, 1)
        allow(Time).to receive(:now).and_return(frozen_now)

        caveat = registry.parse("expires_at 2026-06-01T12:00:00Z")
        expect(caveat.satisfies?({})).to be false
      end

      it "ignores the context — it only consults the system clock" do
        caveat = registry.parse("expires_at 2099-01-01T00:00:00Z")
        expect(caveat.satisfies?({some: "ignored", data: "here"})).to be true
      end

      it "raises CaveatViolationError when the value is not a parseable timestamp" do
        caveat = registry.parse("expires_at not-a-date")
        expect { caveat.satisfies?({}) }
          .to raise_error(CaveatEmptor::CaveatViolationError, /expires_at/)
      end
    end

    describe "round-trip" do
      it "format-then-authorize is true for a future time" do
        future = Time.now + (365 * 24 * 60 * 60)
        caveat_string = registry.format_caveat(:expires_at, future)
        caveat = registry.parse(caveat_string)
        expect(caveat.satisfies?({})).to be true
      end

      it "format-then-authorize is false for a past time" do
        past = Time.now - (365 * 24 * 60 * 60)
        caveat_string = registry.format_caveat(:expires_at, past)
        caveat = registry.parse(caveat_string)
        expect(caveat.satisfies?({})).to be false
      end
    end

    describe "registry metadata" do
      it "registers expires_at" do
        expect(registry.registered?(:expires_at)).to be true
      end

      it "has a description" do
        expect(registry.describe(:expires_at)).to be_a(String)
        expect(registry.describe(:expires_at)).not_to be_empty
      end
    end
  end
end
