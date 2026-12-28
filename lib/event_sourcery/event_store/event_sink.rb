# frozen_string_literal: true

require 'forwardable'

module EventSourcery
  module EventStore
    # The write side of an event store: exposes only its `sink` method.
    class EventSink
      # @param event_store [#sink] the event store to write to
      def initialize(event_store)
        @event_store = event_store
      end

      extend Forwardable
      def_delegators :event_store, :sink

      private

      attr_reader :event_store
    end
  end
end
