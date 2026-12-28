# frozen_string_literal: true

module EventSourcery
  module EventStore
    # Adds {#each_by_range} to an event store that implements `get_next_from`.
    module EachByRange
      # Yields events in order, starting from `from_event_id` and reading the
      # store in batches. Stops after the event whose ID is `to_event_id`, or
      # when the store runs out of events.
      #
      # If `event_types` excludes the event with ID `to_event_id`, it doesn't
      # stop there: it yields matching events up to the end of the store.
      #
      # @param from_event_id [Integer] the ID to start from
      # @param to_event_id [Integer] the ID of the event to stop after
      # @param event_types [Array<String>] Optional. Only yield events of these
      #   types.
      # @yieldparam event [Event]
      def each_by_range(from_event_id, to_event_id, event_types: nil)
        caught_up = false
        no_events_left = false
        event_id = from_event_id
        loop do
          events = get_next_from(event_id, event_types: event_types)
          no_events_left = true if events.empty?
          events.each do |event|
            yield event
            if event.id == to_event_id
              caught_up = true
              break
            end
          end
          event_id = events.last.id + 1 unless no_events_left
          break if caught_up || no_events_left
        end
      end
    end
  end
end
