require "spec_helper"

RSpec.describe CaveatEmptor::PredicateRegistry do
  subject(:registry) { described_class.new }

  let(:noop_format) { ->(_) { "noop value" } }
  let(:noop_authorize) { ->(_, _) { true } }

  let(:valid_args) do
    {
      description: "A test predicate.",
      format: noop_format,
      authorize: noop_authorize
    }
  end

  describe "#register" do
    describe "name" do
      it "accepts a Symbol" do
        expect { registry.register(:expires_at, **valid_args) }.not_to raise_error
      end

      it "accepts a String" do
        expect { registry.register("expires_at", **valid_args) }.not_to raise_error
      end

      it "rejects names with uppercase characters" do
        expect { registry.register(:Expires_At, **valid_args) }
          .to raise_error(ArgumentError, /name/)
      end

      it "rejects names with hyphens" do
        expect { registry.register(:"expires-at", **valid_args) }
          .to raise_error(ArgumentError, /name/)
      end

      it "rejects names starting with a digit" do
        expect { registry.register(:"1expires", **valid_args) }
          .to raise_error(ArgumentError, /name/)
      end

      it "rejects names containing spaces" do
        expect { registry.register(:"expires at", **valid_args) }
          .to raise_error(ArgumentError, /name/)
      end

      it "rejects names with non-ASCII characters" do
        expect { registry.register(:éxpires, **valid_args) }
          .to raise_error(ArgumentError, /name/)
      end

      it "rejects empty names" do
        expect { registry.register(:"", **valid_args) }
          .to raise_error(ArgumentError, /name/)
      end

      it "rejects duplicate registrations of the same name" do
        registry.register(:expires_at, **valid_args)
        expect { registry.register(:expires_at, **valid_args) }
          .to raise_error(CaveatEmptor::Error, /already registered/)
      end

      it "treats Symbol and String forms as the same name for duplicate detection" do
        registry.register(:expires_at, **valid_args)
        expect { registry.register("expires_at", **valid_args) }
          .to raise_error(CaveatEmptor::Error, /already registered/)
      end
    end

    describe "description" do
      it "is required" do
        expect {
          registry.register(:test_predicate, format: noop_format, authorize: noop_authorize)
        }.to raise_error(ArgumentError)
      end

      it "rejects nil" do
        expect {
          registry.register(:test_predicate, description: nil, format: noop_format, authorize: noop_authorize)
        }.to raise_error(ArgumentError, /description/)
      end

      it "rejects empty strings" do
        expect {
          registry.register(:test_predicate, description: "", format: noop_format, authorize: noop_authorize)
        }.to raise_error(ArgumentError, /description/)
      end

      it "rejects whitespace-only strings" do
        expect {
          registry.register(:test_predicate, description: "   ", format: noop_format, authorize: noop_authorize)
        }.to raise_error(ArgumentError, /description/)
      end
    end

    describe "format and authorize" do
      it "requires a format" do
        expect {
          registry.register(:test_predicate, description: "Test.", authorize: noop_authorize)
        }.to raise_error(ArgumentError)
      end

      it "requires an authorize" do
        expect {
          registry.register(:test_predicate, description: "Test.", format: noop_format)
        }.to raise_error(ArgumentError)
      end
    end

    describe "return value" do
      it "returns nil" do
        expect(registry.register(:test_predicate, **valid_args)).to be_nil
      end
    end
  end

  describe "#registered?" do
    before { registry.register(:expires_at, **valid_args) }

    it "returns true for a registered predicate (Symbol)" do
      expect(registry.registered?(:expires_at)).to be true
    end

    it "returns true for a registered predicate (String)" do
      expect(registry.registered?("expires_at")).to be true
    end

    it "returns false for an unregistered predicate" do
      expect(registry.registered?(:not_registered)).to be false
    end

    it "returns false for an empty registry" do
      empty_registry = described_class.new
      expect(empty_registry.registered?(:anything)).to be false
    end
  end

  describe "#names" do
    it "returns an empty array when nothing is registered" do
      expect(registry.names).to eq([])
    end

    it "returns the registered names as Strings" do
      registry.register(:expires_at, **valid_args)
      expect(registry.names).to eq(["expires_at"])
    end

    it "returns names sorted alphabetically" do
      registry.register(:zebra, **valid_args)
      registry.register(:alpha, **valid_args)
      registry.register(:mango, **valid_args)
      expect(registry.names).to eq(["alpha", "mango", "zebra"])
    end
  end

  describe "#describe" do
    before do
      registry.register(:expires_at,
        description: "Token expires at the given time.",
        format: noop_format,
        authorize: noop_authorize)
    end

    it "returns the description for a registered predicate (Symbol)" do
      expect(registry.describe(:expires_at)).to eq("Token expires at the given time.")
    end

    it "returns the description for a registered predicate (String)" do
      expect(registry.describe("expires_at")).to eq("Token expires at the given time.")
    end

    it "raises UnknownPredicateError for an unregistered predicate" do
      expect { registry.describe(:not_registered) }
        .to raise_error(CaveatEmptor::UnknownPredicateError, /not_registered/)
    end
  end

  describe "#format_caveat" do
    before do
      registry.register(:expires_at,
        description: "Token expires at the given time.",
        format: ->(time) { "expires_at #{time.iso8601}" },
        authorize: noop_authorize)
    end

    it "returns the caveat string produced by the predicate's format lambda" do
      time = Time.utc(2026, 6, 1, 12, 0, 0)
      expect(registry.format_caveat(:expires_at, time)).to eq("expires_at 2026-06-01T12:00:00Z")
    end

    it "accepts a String name" do
      time = Time.utc(2026, 6, 1, 12, 0, 0)
      expect(registry.format_caveat("expires_at", time)).to eq("expires_at 2026-06-01T12:00:00Z")
    end

    it "raises UnknownPredicateError for an unregistered predicate" do
      expect { registry.format_caveat(:not_registered, "anything") }
        .to raise_error(CaveatEmptor::UnknownPredicateError, /not_registered/)
    end

    it "passes the value through to the predicate's format lambda unchanged" do
      received = nil
      registry.register(:capturing,
        description: "Captures.",
        format: ->(v) {
          received = v
          "capturing #{v}"
        },
        authorize: noop_authorize)

      registry.format_caveat(:capturing, "the-value")
      expect(received).to eq("the-value")
    end
  end

  describe "#parse" do
    before { registry.register(:expires_at, **valid_args) }

    it "returns a Caveat for a well-formed caveat string" do
      caveat = registry.parse("expires_at 2026-06-01T12:00:00Z")
      expect(caveat).to be_a(CaveatEmptor::Caveat)
    end

    it "resolves the predicate by name" do
      caveat = registry.parse("expires_at 2026-06-01T12:00:00Z")
      expect(caveat.predicate.name).to eq("expires_at")
    end

    it "extracts the value portion of the caveat" do
      caveat = registry.parse("expires_at 2026-06-01T12:00:00Z")
      expect(caveat.value).to eq("2026-06-01T12:00:00Z")
    end

    it "splits on the first space only — values can contain spaces" do
      registry.register(:multi_word,
        description: "Test.",
        format: noop_format,
        authorize: noop_authorize)
      caveat = registry.parse("multi_word value with spaces")
      expect(caveat.value).to eq("value with spaces")
    end

    it "raises InvalidCaveatError for a caveat string with no space" do
      expect { registry.parse("expires_at") }
        .to raise_error(CaveatEmptor::InvalidCaveatError, /expires_at/)
    end

    it "raises InvalidCaveatError for an empty caveat string" do
      expect { registry.parse("") }
        .to raise_error(CaveatEmptor::InvalidCaveatError)
    end

    it "raises UnknownPredicateError when the predicate is not registered" do
      expect { registry.parse("not_registered some value") }
        .to raise_error(CaveatEmptor::UnknownPredicateError, /not_registered/)
    end
  end

  describe "#parse_all" do
    before { registry.register(:expires_at, **valid_args) }

    it "returns an empty array for an empty input array" do
      expect(registry.parse_all([])).to eq([])
    end

    it "returns an array of Caveats" do
      caveats = registry.parse_all([
        "expires_at 2026-06-01T12:00:00Z",
        "expires_at 2026-07-01T12:00:00Z"
      ])
      expect(caveats.length).to eq(2)
      expect(caveats).to all(be_a(CaveatEmptor::Caveat))
    end

    it "preserves the order of input caveats" do
      caveats = registry.parse_all([
        "expires_at first-value",
        "expires_at second-value",
        "expires_at third-value"
      ])
      expect(caveats.map(&:value)).to eq(["first-value", "second-value", "third-value"])
    end

    it "raises on the first malformed caveat" do
      expect {
        registry.parse_all([
          "expires_at 2026-06-01T12:00:00Z",
          "malformed_no_space",
          "expires_at 2026-07-01T12:00:00Z"
        ])
      }.to raise_error(CaveatEmptor::InvalidCaveatError)
    end

    it "raises on the first unknown predicate" do
      expect {
        registry.parse_all([
          "expires_at 2026-06-01T12:00:00Z",
          "not_registered some value"
        ])
      }.to raise_error(CaveatEmptor::UnknownPredicateError)
    end
  end
end
