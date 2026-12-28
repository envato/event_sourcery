# frozen_string_literal: true

module EventSourcery
  module EventStore
    module EventTypeSerializers
      # Stores event types as their class name, and falls back to the generic
      # {Event} class if the constant is not found.
      class ClassName
        # @param event_class [Class]
        # @return [String] the class name, e.g. `"ItemAdded"`
        def serialize(event_class)
          event_class.name
        end

        # @param event_type [String]
        # @return [Class] the event class, or {Event} if there is none
        def deserialize(event_type)
          Object.const_get(event_type)
        rescue NameError
          Event
        end
      end
    end
  end
end
