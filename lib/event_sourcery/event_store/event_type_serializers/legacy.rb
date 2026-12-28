# frozen_string_literal: true

module EventSourcery
  module EventStore
    module EventTypeSerializers
      # Stores whatever type is passed to {Event#initialize}, and builds every
      # stored event as a generic {Event}.
      #
      # Use it in applications that create events as `Event.new(type: ...)`
      # instead of defining a class for each event type.
      class Legacy
        # @return [nil] so that events keep the type they were created with
        def serialize(_event_class)
          nil
        end

        # @return [Class] always {Event}
        def deserialize(_event_type)
          Event
        end
      end
    end
  end
end
