# frozen_string_literal: true

module EventSourcery
  module EventStore
    # Builds an event from stored event data: finds the event class for the
    # stored type, creates the event, and upcasts it with {Event.upcast}.
    class EventBuilder
      # @param event_type_serializer [#deserialize] finds the event class for a
      #   type string
      def initialize(event_type_serializer:)
        @event_type_serializer = event_type_serializer
      end

      # @param event_data [Hash] the event's attributes, including `type`
      # @return [Event] the event, after upcasting
      def build(**event_data)
        type = event_data.fetch(:type)
        klass = event_type_serializer.deserialize(type)
        upcast(klass.new(**event_data))
      end

      private

      attr_reader :event_type_serializer

      def upcast(event)
        event.class.upcast(event)
      end
    end
  end
end
