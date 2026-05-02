module CaveatEmptor
  Predicate = Struct.new(:name, :description, :format, :authorize, keyword_init: true)

  class PredicateRegistry
    NAME_PATTERN = /\A[a-z][a-z0-9_]*\z/

    def initialize
      @predicates = {}
    end

    def register(name, description:, format:, authorize:)
      name = validate_name!(name)
      validate_description!(description)

      if @predicates.key?(name)
        raise CaveatEmptor::Error, "predicate '#{name}' is already registered"
      end

      @predicates[name] = Predicate.new(
        name: name, description: description, format: format, authorize: authorize
      )
      nil
    end

    def registered?(identifier)
      @predicates.key?(identifier.to_s)
    end

    def names
      @predicates.keys.sort
    end

    def describe(name)
      predicate_for(name).description
    end

    def format_caveat(name, value)
      predicate_for(name).format.call(value)
    end

    def parse(caveat_string)
      identifier, value = caveat_string.split(" ", 2)
      if identifier.nil? || identifier.empty? || value.nil?
        raise InvalidCaveatError, "malformed caveat string: #{caveat_string.inspect}"
      end
      Caveat.new(predicate: predicate_for(identifier), value: value)
    end

    def parse_all(caveat_strings)
      caveat_strings.map { |s| parse(s) }
    end

    private

    def predicate_for(name)
      key = name.to_s
      unless @predicates.key?(key)
        raise UnknownPredicateError, "predicate '#{key}' is not registered"
      end
      @predicates[key]
    end

    def validate_name!(name)
      unless name.is_a?(Symbol) || name.is_a?(String)
        raise ArgumentError, "name must be a Symbol or String, got #{name.class}"
      end
      name = name.to_s
      unless name.match?(NAME_PATTERN)
        raise ArgumentError, "name '#{name}' must match #{NAME_PATTERN.inspect}"
      end
      name
    end

    def validate_description!(description)
      unless description.is_a?(String) && !description.strip.empty?
        raise ArgumentError, "description must be a non-empty String"
      end
    end
  end

  class Caveat
    attr_reader :predicate, :value

    def initialize(predicate:, value:)
      @predicate = predicate
      @value = value
    end

    def satisfies?(context)
      @predicate.authorize.call(@value, context)
    rescue CaveatEmptor::Error
      raise
    rescue => e
      raise CaveatEmptor::CaveatViolationError,
        "predicate '#{@predicate.name}' raised #{e.class}: #{e.message}"
    end
  end
end
