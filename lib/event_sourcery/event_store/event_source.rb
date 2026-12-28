# frozen_string_literal: true

module EventSourcery
  module EventStore
    # The read side of an event store: exposes only its methods for reading and
    # subscribing to events.
    class EventSource
      # @param event_store [Object] the event store to read from
      def initialize(event_store)
        @event_store = event_store
      end

      extend Forwardable
      def_delegators :event_store,
                     :get_next_from,
                     :latest_event_id,
                     :get_events_for_aggregate_id,
                     :each_by_range,
                     :subscribe

      private

      attr_reader :event_store
    end
  end
end
