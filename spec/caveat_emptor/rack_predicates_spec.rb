require "spec_helper"

RSpec.describe CaveatEmptor::RackPredicates do
  let(:registry) { CaveatEmptor::PredicateRegistry.new }

  before { described_class.register_into(registry) }

  describe "method_in" do
    describe "format" do
      it "uppercases methods and joins with commas" do
        caveat = registry.format_caveat(:method_in, [:get, :post, :head])
        expect(caveat).to eq("method_in GET,POST,HEAD")
      end

      it "accepts strings" do
        caveat = registry.format_caveat(:method_in, ["get", "POST"])
        expect(caveat).to eq("method_in GET,POST")
      end

      it "accepts a mix of symbols and strings" do
        caveat = registry.format_caveat(:method_in, [:get, "POST", :head])
        expect(caveat).to eq("method_in GET,POST,HEAD")
      end

      it "handles a single-element array" do
        caveat = registry.format_caveat(:method_in, [:get])
        expect(caveat).to eq("method_in GET")
      end
    end

    describe "authorize" do
      it "is true when REQUEST_METHOD is in the listed methods" do
        caveat = registry.parse("method_in GET,POST")
        expect(caveat.satisfies?({"REQUEST_METHOD" => "GET"})).to be true
      end

      it "is true for the last method in the list" do
        caveat = registry.parse("method_in GET,POST,DELETE")
        expect(caveat.satisfies?({"REQUEST_METHOD" => "DELETE"})).to be true
      end

      it "is false when REQUEST_METHOD is not in the listed methods" do
        caveat = registry.parse("method_in GET,POST")
        expect(caveat.satisfies?({"REQUEST_METHOD" => "DELETE"})).to be false
      end

      it "is case-sensitive on the request method" do
        caveat = registry.parse("method_in GET")
        expect(caveat.satisfies?({"REQUEST_METHOD" => "get"})).to be false
      end

      it "raises CaveatViolationError when REQUEST_METHOD is missing" do
        caveat = registry.parse("method_in GET")
        expect { caveat.satisfies?({}) }
          .to raise_error(CaveatEmptor::CaveatViolationError, /method_in/)
      end
    end

    describe "round-trip" do
      it "format-then-authorize is true for a request matching one of the listed methods" do
        caveat_string = registry.format_caveat(:method_in, [:get, :post])
        caveat = registry.parse(caveat_string)
        expect(caveat.satisfies?({"REQUEST_METHOD" => "GET"})).to be true
      end

      it "format-then-authorize is false for a request not matching any listed method" do
        caveat_string = registry.format_caveat(:method_in, [:get, :post])
        caveat = registry.parse(caveat_string)
        expect(caveat.satisfies?({"REQUEST_METHOD" => "DELETE"})).to be false
      end
    end
  end

  describe "path_eq" do
    describe "format" do
      it "produces an exact-path caveat" do
        caveat = registry.format_caveat(:path_eq, "/api/admin/users/23")
        expect(caveat).to eq("path_eq /api/admin/users/23")
      end
    end

    describe "authorize" do
      it "is true when PATH_INFO equals the value" do
        caveat = registry.parse("path_eq /api/admin/users/23")
        expect(caveat.satisfies?({"PATH_INFO" => "/api/admin/users/23"})).to be true
      end

      it "is false when PATH_INFO differs" do
        caveat = registry.parse("path_eq /api/admin/users/23")
        expect(caveat.satisfies?({"PATH_INFO" => "/api/admin/users/24"})).to be false
      end

      it "is false when PATH_INFO is a prefix of the caveat path" do
        caveat = registry.parse("path_eq /api/admin/users/23")
        expect(caveat.satisfies?({"PATH_INFO" => "/api/admin/users"})).to be false
      end

      it "is false when PATH_INFO extends the caveat path" do
        caveat = registry.parse("path_eq /api/admin/users")
        expect(caveat.satisfies?({"PATH_INFO" => "/api/admin/users/23"})).to be false
      end

      it "raises CaveatViolationError when PATH_INFO is missing" do
        caveat = registry.parse("path_eq /api")
        expect { caveat.satisfies?({}) }
          .to raise_error(CaveatEmptor::CaveatViolationError, /path_eq/)
      end
    end

    describe "round-trip" do
      it "format-then-authorize is true for a matching path" do
        caveat_string = registry.format_caveat(:path_eq, "/api/admin/users/23")
        caveat = registry.parse(caveat_string)
        expect(caveat.satisfies?({"PATH_INFO" => "/api/admin/users/23"})).to be true
      end
    end
  end

  describe "path_prefix" do
    describe "format" do
      it "produces a path-prefix caveat" do
        caveat = registry.format_caveat(:path_prefix, "/api/admin/")
        expect(caveat).to eq("path_prefix /api/admin/")
      end
    end

    describe "authorize" do
      it "is true when PATH_INFO starts with the prefix" do
        caveat = registry.parse("path_prefix /api/admin/")
        expect(caveat.satisfies?({"PATH_INFO" => "/api/admin/users/23"})).to be true
      end

      it "is true when PATH_INFO equals the prefix exactly" do
        caveat = registry.parse("path_prefix /api/admin/")
        expect(caveat.satisfies?({"PATH_INFO" => "/api/admin/"})).to be true
      end

      it "is false when PATH_INFO does not start with the prefix" do
        caveat = registry.parse("path_prefix /api/admin/")
        expect(caveat.satisfies?({"PATH_INFO" => "/api/public"})).to be false
      end

      it "is false when PATH_INFO is a prefix of the caveat prefix" do
        caveat = registry.parse("path_prefix /api/admin/")
        expect(caveat.satisfies?({"PATH_INFO" => "/api"})).to be false
      end

      it "raises CaveatViolationError when PATH_INFO is missing" do
        caveat = registry.parse("path_prefix /api/")
        expect { caveat.satisfies?({}) }
          .to raise_error(CaveatEmptor::CaveatViolationError, /path_prefix/)
      end
    end

    describe "round-trip" do
      it "format-then-authorize is true for a path matching the prefix" do
        caveat_string = registry.format_caveat(:path_prefix, "/api/admin/")
        caveat = registry.parse(caveat_string)
        expect(caveat.satisfies?({"PATH_INFO" => "/api/admin/users/23"})).to be true
      end
    end
  end

  describe "path_in" do
    describe "format" do
      it "joins paths with commas" do
        caveat = registry.format_caveat(:path_in, ["/api/admin", "/api/users", "/api/audit"])
        expect(caveat).to eq("path_in /api/admin,/api/users,/api/audit")
      end

      it "handles a single-element array" do
        caveat = registry.format_caveat(:path_in, ["/api/admin"])
        expect(caveat).to eq("path_in /api/admin")
      end
    end

    describe "authorize" do
      it "is true when PATH_INFO matches one of the listed paths" do
        caveat = registry.parse("path_in /api/admin,/api/users")
        expect(caveat.satisfies?({"PATH_INFO" => "/api/admin"})).to be true
      end

      it "is true for the last path in the list" do
        caveat = registry.parse("path_in /api/admin,/api/users,/api/audit")
        expect(caveat.satisfies?({"PATH_INFO" => "/api/audit"})).to be true
      end

      it "is false when PATH_INFO does not match any listed path" do
        caveat = registry.parse("path_in /api/admin,/api/users")
        expect(caveat.satisfies?({"PATH_INFO" => "/api/public"})).to be false
      end

      it "is false when PATH_INFO is a prefix of one of the listed paths" do
        caveat = registry.parse("path_in /api/admin/users")
        expect(caveat.satisfies?({"PATH_INFO" => "/api/admin"})).to be false
      end

      it "is false when PATH_INFO extends one of the listed paths" do
        caveat = registry.parse("path_in /api/admin,/api/users")
        expect(caveat.satisfies?({"PATH_INFO" => "/api/admin/secret"})).to be false
      end

      it "raises CaveatViolationError when PATH_INFO is missing" do
        caveat = registry.parse("path_in /api/admin")
        expect { caveat.satisfies?({}) }
          .to raise_error(CaveatEmptor::CaveatViolationError, /path_in/)
      end
    end

    describe "round-trip" do
      it "format-then-authorize is true for a path matching one of the listed paths" do
        caveat_string = registry.format_caveat(:path_in, ["/api/admin", "/api/users"])
        caveat = registry.parse(caveat_string)
        expect(caveat.satisfies?({"PATH_INFO" => "/api/admin"})).to be true
      end

      it "format-then-authorize is false for a path not matching any listed path" do
        caveat_string = registry.format_caveat(:path_in, ["/api/admin", "/api/users"])
        caveat = registry.parse(caveat_string)
        expect(caveat.satisfies?({"PATH_INFO" => "/api/public"})).to be false
      end
    end
  end

  describe "host_eq" do
    describe "format" do
      it "produces a host-equals caveat" do
        caveat = registry.format_caveat(:host_eq, "api.example.com")
        expect(caveat).to eq("host_eq api.example.com")
      end
    end

    describe "authorize" do
      it "is true when HTTP_HOST matches" do
        caveat = registry.parse("host_eq api.example.com")
        expect(caveat.satisfies?({"HTTP_HOST" => "api.example.com"})).to be true
      end

      it "is false when HTTP_HOST differs" do
        caveat = registry.parse("host_eq api.example.com")
        expect(caveat.satisfies?({"HTTP_HOST" => "evil.example.com"})).to be false
      end

      it "raises CaveatViolationError when HTTP_HOST is missing" do
        caveat = registry.parse("host_eq api.example.com")
        expect { caveat.satisfies?({}) }
          .to raise_error(CaveatEmptor::CaveatViolationError, /host_eq/)
      end
    end
  end

  describe "registry metadata" do
    %i[method_in path_eq path_prefix path_in host_eq].each do |name|
      it "registers #{name}" do
        expect(registry.registered?(name)).to be true
      end

      it "has a description for #{name}" do
        expect(registry.describe(name)).to be_a(String)
        expect(registry.describe(name)).not_to be_empty
      end
    end
  end
end
