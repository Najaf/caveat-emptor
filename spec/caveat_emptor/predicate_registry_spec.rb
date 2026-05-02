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
end
