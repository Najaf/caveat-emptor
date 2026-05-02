module CaveatEmptor
  Predicate = Struct.new(:name, :description, :format, :authorize, keyword_init: true)

  class PredicateRegistry
    def initialize
      @predicates = {}
    end

    def parse_caveats(caveat_strings)
      Array(caveat_strings).map do |caveat_string|
        identifier, value = caveat_string.split(" ", 2)
        raise "Error" unless registered?(identifier)
        Caveat.new(@predicates[identifier], value)
      end
    end

    def register(identifier, description:, format:, authorize:)
      @predicates[identifier] = Predicate.new(description, format, authorize)
    end

    def registered?(identifier)
      @predicates.key?(identifier)
    end

    def produce_caveat_string(identifier, value)
      raise "Error" unless registered?(identifier)
      predicate = @predicates[identifier]
      predicate.format.call(value)
    end
  end

  class Caveat
    def initialize(predicate:, value:)
      @predicate = predicate
      @value = value
    end

    def satisfies?(context)
      @predicate.authorize.call(@value, context)
    end
  end
end
