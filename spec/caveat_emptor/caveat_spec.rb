require "spec_helper"

RSpec.describe CaveatEmptor::Caveat do
  let(:always_true_predicate) do
    CaveatEmptor::Predicate.new(
      name: "test",
      description: "Always satisfies.",
      format: ->(_) { "test whatever" },
      authorize: ->(_v, _ctx) { true }
    )
  end

  let(:always_false_predicate) do
    CaveatEmptor::Predicate.new(
      name: "test",
      description: "Never satisfies.",
      format: ->(_) { "test whatever" },
      authorize: ->(_v, _ctx) { false }
    )
  end

  describe "#satisfies?" do
    it "returns true when the predicate authorizes" do
      caveat = described_class.new(predicate: always_true_predicate, value: "anything")
      expect(caveat.satisfies?({})).to be true
    end

    it "returns false when the predicate does not authorize" do
      caveat = described_class.new(predicate: always_false_predicate, value: "anything")
      expect(caveat.satisfies?({})).to be false
    end

    it "passes the value to the predicate's authorize lambda" do
      received_value = nil
      capturing = CaveatEmptor::Predicate.new(
        name: "test",
        description: "Captures value.",
        format: ->(_) { "test whatever" },
        authorize: ->(v, _ctx) {
          received_value = v
          true
        }
      )

      described_class.new(predicate: capturing, value: "the-value").satisfies?({})
      expect(received_value).to eq("the-value")
    end

    it "passes the context to the predicate's authorize lambda" do
      received_ctx = nil
      capturing = CaveatEmptor::Predicate.new(
        name: "test",
        description: "Captures context.",
        format: ->(_) { "test whatever" },
        authorize: ->(_v, ctx) {
          received_ctx = ctx
          true
        }
      )

      ctx = {"REQUEST_METHOD" => "GET"}
      described_class.new(predicate: capturing, value: "v").satisfies?(ctx)
      expect(received_ctx).to eq(ctx)
    end

    it "lets CaveatEmptor errors propagate unchanged" do
      raising = CaveatEmptor::Predicate.new(
        name: "raising",
        description: "Raises CaveatEmptor::Error.",
        format: ->(_) { "raising whatever" },
        authorize: ->(_v, _ctx) { raise CaveatEmptor::Error, "intentional" }
      )

      caveat = described_class.new(predicate: raising, value: "v")
      expect { caveat.satisfies?({}) }.to raise_error(CaveatEmptor::Error, "intentional")
    end

    it "wraps non-CaveatEmptor errors as CaveatViolationError" do
      raising = CaveatEmptor::Predicate.new(
        name: "raising",
        description: "Raises a generic error.",
        format: ->(_) { "raising whatever" },
        authorize: ->(_v, _ctx) { raise "boom" }
      )

      caveat = described_class.new(predicate: raising, value: "v")
      expect { caveat.satisfies?({}) }
        .to raise_error(CaveatEmptor::CaveatViolationError, /raising/)
    end

    it "preserves the original exception as the cause when wrapping" do
      raising = CaveatEmptor::Predicate.new(
        name: "raising",
        description: "Raises a generic error.",
        format: ->(_) { "raising whatever" },
        authorize: ->(_v, _ctx) { raise ArgumentError, "boom" }
      )

      caveat = described_class.new(predicate: raising, value: "v")
      caveat.satisfies?({})
    rescue CaveatEmptor::CaveatViolationError => e
      expect(e.cause).to be_a(ArgumentError)
      expect(e.cause.message).to eq("boom")
    end
  end
end
