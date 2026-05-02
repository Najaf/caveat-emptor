module CaveatEmptor
  module RackPredicates
    def self.register_into(registry)
      registry.register(:method_in,
        description: "HTTP request method (REQUEST_METHOD) must be one of the listed methods.",
        format: ->(methods) { "method_in #{methods.map { |m| m.to_s.upcase }.join(",")}" },
        authorize: ->(value, context) { value.split(",").include?(context.fetch("REQUEST_METHOD")) })

      registry.register(:path_eq,
        description: "Request path (PATH_INFO) must equal the given path.",
        format: ->(path) { "path_eq #{path}" },
        authorize: ->(value, context) { context.fetch("PATH_INFO") == value })

      registry.register(:path_prefix,
        description: "Request path (PATH_INFO) must start with the given prefix.",
        format: ->(prefix) { "path_prefix #{prefix}" },
        authorize: ->(value, context) { context.fetch("PATH_INFO").start_with?(value) })

      registry.register(:path_in,
        description: "Request path (PATH_INFO) must equal one of the listed paths.",
        format: ->(paths) { "path_in #{paths.join(",")}" },
        authorize: ->(value, context) { value.split(",").include?(context.fetch("PATH_INFO")) })

      registry.register(:host_eq,
        description: "Request host (HTTP_HOST) must equal the given host.",
        format: ->(host) { "host_eq #{host}" },
        authorize: ->(value, context) { context.fetch("HTTP_HOST") == value })

      nil
    end
  end
end
