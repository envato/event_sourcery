# frozen_string_literal: true

module EventSourcery
  module Memory
    # An event store that keeps events in an array, and passes each new event to
    # its listeners.
    #
    # Note: This is not persisted and is generally used for testing.
    class EventStore
      include EventSourcery::EventStore::EachByRange

      #
      # @param events [Array<Event>] Optional. Events to start with
      # @param event_builder [#build] Optional. Builds the stored events.
      #   Defaults to {Config#event_builder}
      def initialize(events = [], event_builder: EventSourcery.config.event_builder)
        @events = events
        @event_builder = event_builder
        @listeners = []
      end

      # Stores the given events, which must all belong to one aggregate, then
      # passes them to the listeners as they were given, without the ID and
      # version the store assigned.
      #
      # @param event_or_events [Event, Array<Event>] the event or events to
      #   store
      # @param expected_version [Integer, nil] Optional. The version the caller
      #   expects the aggregate to be at. If the aggregate is at a different
      #   version, nothing is stored. Defaults to `nil`, which skips the check.
      # @raise [ConcurrencyError] if the aggregate isn't at `expected_version`
      # @raise [AtomicWriteToMultipleAggregatesNotSupported] if the events
      #   belong to more than one aggregate
      # @return [true]
      def sink(event_or_events, expected_version: nil)
        events = Array(event_or_events)
        ensure_one_aggregate(events)

        raise ConcurrencyError if expected_version && version_for(events.first.aggregate_id) != expected_version

        events.each do |event|
          @events << @event_builder.build(
            id: @events.size + 1,
            aggregate_id: event.aggregate_id,
            type: event.type,
            version: next_version(event.aggregate_id),
            body: EventBodySerializer.serialize(event.body),
            created_at: event.created_at || Time.now.utc,
            uuid: event.uuid,
            correlation_id: event.correlation_id,
            causation_id: event.causation_id
          )
        end

        project_events(events)

        true
      end

      # Returns the events with an ID of at least `id`, in order.
      #
      # @param id [Integer] the ID to start from
      # @param event_types [Array<String>] Optional. If supplied, only retrieve
      #   events of these types.
      # @param limit [Integer] Optional. The most events to return. Defaults to
      #   1000.
      # @return [Array<Event>]
      def get_next_from(id, event_types: nil, limit: 1000)
        events =
          if event_types.nil?
            @events
          else
            @events.select { |e| event_types.include?(e.type) }
          end

        events.select { |event| event.id >= id }.first(limit)
      end

      # Returns the ID of the latest event.
      #
      # @param event_types [Array<String>] Optional. If supplied, only consider
      #   events of these types.
      # @return [Integer] the ID, or 0 if there are no matching events
      def latest_event_id(event_types: nil)
        events =
          if event_types.nil?
            @events
          else
            @events.select { |e| event_types.include?(e.type) }
          end

        events.empty? ? 0 : events.last.id
      end

      # Returns all events for the given aggregate, in order.
      #
      # @param id [#to_str] Aggregate ID (a UUID)
      # @return [Array<Event>]
      def get_events_for_aggregate_id(id)
        stringified_id = id.to_str
        @events.select { |event| event.aggregate_id == stringified_id }
      end

      # Returns the version the aggregate's next event will have.
      #
      # @param aggregate_id [#to_str] Aggregate ID (a UUID)
      # @return [Integer]
      def next_version(aggregate_id)
        version_for(aggregate_id) + 1
      end

      # Returns the aggregate's current version: the number of events stored for
      # it.
      #
      # @param aggregate_id [#to_str] Aggregate ID (a UUID)
      # @return [Integer]
      def version_for(aggregate_id)
        get_events_for_aggregate_id(aggregate_id).count
      end

      # Checks that all the events belong to one aggregate.
      #
      # @param events [Array<Event>]
      # @raise [AtomicWriteToMultipleAggregatesNotSupported] if they belong to
      #   more than one
      def ensure_one_aggregate(events)
        return if events.map(&:aggregate_id).uniq.one?

        raise AtomicWriteToMultipleAggregatesNotSupported
      end

      # Adds listeners to the store. Each listener's `process(event)` method is
      # called with every event passed to {#sink} afterwards.
      #
      # @param listeners [#process, Array<#process>] a listener or an array of
      #   listeners
      def add_listeners(listeners)
        @listeners.concat(Array(listeners))
      end

      private

      def project_events(events)
        events.each do |event|
          @listeners.each do |listener|
            listener.process(event)
          end
        end
      end
    end
  end
end
