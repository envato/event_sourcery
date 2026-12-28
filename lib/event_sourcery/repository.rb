# frozen_string_literal: true

module EventSourcery
  # Loads aggregate instances from an event source and saves their new events to
  # an event sink.
  #
  # Refer to
  # {https://github.com/envato/event_sourcery_todo_app/blob/31e200f4a2a65be5d847a66a20e23a334d43086b/app/commands/todo/amend.rb#L26 EventSourceryTodoApp}
  # for a more complete example.
  # @example
  #  repository = EventSourcery::Repository.new(
  #    event_source: EventSourceryTodoApp.event_source,
  #    event_sink: EventSourceryTodoApp.event_sink,
  #  )
  #
  #  aggregate = repository.load(Aggregates::Todo, command.aggregate_id)
  #  aggregate.amend(command.payload)
  #  repository.save(aggregate)
  class Repository
    # Creates a repository and loads an aggregate instance with it.
    #
    # @param aggregate_class [Class] the aggregate class, which includes
    #   {AggregateRoot}
    # @param aggregate_id [#to_str] UUID of the aggregate instance to be loaded
    # @param event_source [EventStore::EventSource] event source to load the
    #   aggregate's events from
    # @param event_sink [EventStore::EventSink] event sink to save the
    #   aggregate's new events to
    # @return [AggregateRoot] the loaded aggregate
    def self.load(aggregate_class, aggregate_id, event_source:, event_sink:)
      new(event_source: event_source, event_sink: event_sink)
        .load(aggregate_class, aggregate_id)
    end

    # @param event_source [EventStore::EventSource] event source to load
    #   aggregates' events from
    # @param event_sink [EventStore::EventSink] event sink to save aggregates'
    #   new events to
    def initialize(event_source:, event_sink:)
      @event_source = event_source
      @event_sink = event_sink
    end

    # Loads an aggregate instance by replaying its events.
    #
    # @param aggregate_class [Class] the aggregate class, which includes
    #   {AggregateRoot}
    # @param aggregate_id [#to_str] UUID of the aggregate instance to be loaded
    # @return [AggregateRoot] the loaded aggregate
    def load(aggregate_class, aggregate_id)
      events = event_source.get_events_for_aggregate_id(aggregate_id)
      aggregate_class.new(aggregate_id, events)
    end

    # Saves the aggregate's new events to the event sink, then clears them from
    # the aggregate.
    #
    # It passes the version the aggregate had when it was loaded as the expected
    # version, so it fails if another save for the aggregate happened in
    # between.
    #
    # @param aggregate [AggregateRoot] the aggregate instance to be saved
    # @raise [ConcurrencyError] if the aggregate changed since it was loaded
    def save(aggregate)
      new_events = aggregate.changes
      if new_events.any?
        event_sink.sink(new_events,
                        expected_version: aggregate.version - new_events.count)
      end
      aggregate.clear_changes
    end

    private

    attr_reader :event_source, :event_sink
  end
end
