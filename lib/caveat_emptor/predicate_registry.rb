module CaveatEmptor
  Predicate = Struct.new(:name, :description, :format, :authorize, keyword_init: true)

  class PredicateRegistry
    NAME_PATTERN = /\A[a-z_][a-z0-9_]*\z/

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

    def register(name, description:, format:, authorize:)
      name = validate_name!(name)
      validate_description!(description)

      if @predicates.key?(name)
        raise CaveatEmptor::Error, "predicate #{name.inspect} is already registered"
      end

      @predicates[name] = Predicate.new(
        name: name, description: description, format: format, authorize: authorize
      )
      nil
    end

    def registered?(identifier)
      @predicates.key?(identifier.to_sym)
    end

    def names
      @predicates.keys.map(&:to_s).sort
    end

    def describe(name)
      key = name.to_sym
      unless @predicates.key?(key)
        raise UnknownPredicateError, "predicate #{name.inspect} is not registered"
      end
      @predicates[key].description
    end

    def produce_caveat_string(identifier, value)
      raise "Error" unless registered?(identifier)
      predicate = @predicates[identifier]
      predicate.format.call(value)
    end

    private

    def validate_name!(name)
      unless name.is_a?(Symbol) || name.is_a?(String)
        raise ArgumentError, "name must be a Symbol or String, got #{name.class}"
      end
      unless name.to_s.match?(NAME_PATTERN)
        raise ArgumentError, "name #{name.inspect} must match #{NAME_PATTERN.inspect}"
      end
      name.to_sym
    end

    def validate_description!(description)
      unless description.is_a?(String) && !description.strip.empty?
        raise ArgumentError, "description must be a non-empty String"
      end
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
