# frozen_string_literal: true

module RecordingStudioAccessible
  # Positional roles_for(recording) returns declared role names.
  # Keyword roles_for(actor:, recordings:) returns each recording's effective role.
  module RolesFor
    module_function

    def call(*args, **kwargs)
      return effective_roles(args, kwargs) if kwargs.key?(:actor) || kwargs.key?(:recordings)

      declared_names(args, kwargs)
    end

    def effective_roles(args, kwargs)
      raise ArgumentError, "roles_for(actor:, recordings:) does not take a recording" if args.any?

      unknown = kwargs.keys - BATCH_KEYS
      raise ArgumentError, "unknown keywords: #{unknown.join(', ')}" if unknown.any?

      Authorization.roles_for(actor: kwargs[:actor], recordings: kwargs[:recordings])
    end

    def declared_names(args, kwargs)
      raise ArgumentError, "wrong number of arguments (given #{args.length}, expected 0..1)" if args.length > 1
      raise ArgumentError, "unknown keywords: #{kwargs.keys.join(', ')}" if kwargs.any?

      Roles.names_for(args.first)
    end

    BATCH_KEYS = %i[actor recordings].freeze
    private_constant :BATCH_KEYS
  end
end
