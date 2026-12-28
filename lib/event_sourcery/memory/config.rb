# frozen_string_literal: true

module EventSourcery
  # In-memory event store, tracker and projector, for tests and development.
  # Nothing is persisted.
  module Memory
    # The in-memory components an application shares, each created on first use.
    class Config
      # @return [Tracker] the tracker in-memory projectors use by default
      attr_accessor :event_tracker
      attr_writer :event_store, :event_source, :event_sink

      # Creates a configuration with a new {Tracker}.
      def initialize
        @event_tracker = Memory::Tracker.new
      end

      # @return [EventStore] the shared in-memory event store
      def event_store
        @event_store ||= EventStore.new
      end

      # @return [EventSourcery::EventStore::EventSource] the read side of
      #   {#event_store}
      def event_source
        @event_source ||= ::EventSourcery::EventStore::EventSource.new(event_store)
      end

      # @return [EventSourcery::EventStore::EventSink] the write side of
      #   {#event_store}
      def event_sink
        @event_sink ||= ::EventSourcery::EventStore::EventSink.new(event_store)
      end
    end

    # Configures the in-memory components by yielding their {Config} to the
    # block.
    #
    # @yieldparam config [Config]
    def self.configure
      yield config
    end

    # @return [Config] the in-memory configuration, created on first use
    def self.config
      @config ||= Config.new
    end
  end
end
