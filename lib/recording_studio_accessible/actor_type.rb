# frozen_string_literal: true

module RecordingStudioAccessible
  module ActorType
    class << self
      def for(actor)
        base_class = actor.class.base_class
        return base_class.polymorphic_name if base_class.respond_to?(:polymorphic_name)

        base_class.name
      end

      def for_class(klass)
        base_class = klass.respond_to?(:base_class) ? klass.base_class : klass
        return base_class.polymorphic_name if base_class.respond_to?(:polymorphic_name)

        base_class.name
      end

      # nil stays unfiltered. An empty list stays empty. Strings, symbols,
      # classes, and arrays become polymorphic type names.
      def filter_names(actor_types)
        return if actor_types.nil?

        Array(actor_types).filter_map { |type| filter_name(type) }
      end

      private

      def filter_name(type)
        return if type.nil?

        normalized = type.is_a?(Class) ? for_class(type) : type.to_s
        normalized.to_s.strip.presence
      end
    end
  end
end
