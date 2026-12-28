# frozen_string_literal: true

module EventSourcery
  module EventStore
    # Polls an event store and passes each batch of new events to a block, until
    # a shutdown is requested. Event stream processors use it to follow the
    # event stream.
    class Subscription
      #
      # @param event_store [#get_next_from] Event store to read events from
      # @param poll_waiter [#poll] Polls the event store, such as
      #   {EventStore::PollWaiter}
      # @param from_event_id [Integer] Start reading events from this event ID
      # @param event_types [Array<String>] Optional. If specified, only
      #   subscribe to given event types.
      # @param on_new_events [Proc] Called with each batch of new events
      # @param subscription_master A subscription master instance (such as
      #   {EventStore::SignalHandlingSubscriptionMaster}) which orchestrates a
      #   graceful shutdown of the subscription, if one is requested.
      # @param events_table_name [Symbol] Unused.
      # @param batch_size [Integer] Optional. The most events to read at a time.
      #   Defaults to {Config#subscription_batch_size}.
      def initialize(event_store:,
                     poll_waiter:,
                     from_event_id:,
                     on_new_events:,
                     subscription_master:,
                     event_types: nil,
                     events_table_name: :events,
                     batch_size: EventSourcery.config.subscription_batch_size)
        @event_store = event_store
        @from_event_id = from_event_id
        @poll_waiter = poll_waiter
        @event_types = event_types
        @on_new_events = on_new_events
        @subscription_master = subscription_master
        @current_event_id = from_event_id - 1
        @batch_size = batch_size
      end

      # Listens for new events until the subscription master requests a
      # shutdown.
      #
      # @see EventStore::SignalHandlingSubscriptionMaster
      def start
        catch(:stop) do
          @poll_waiter.poll do
            read_events
          end
        end
      end

      private

      attr_reader :batch_size

      def read_events
        loop do
          @subscription_master.shutdown_if_requested
          events = @event_store.get_next_from(@current_event_id + 1, event_types: @event_types, limit: batch_size)
          break if events.empty?

          EventSourcery.logger.debug { "New events in subscription: #{events.inspect}" }
          @on_new_events.call(events)
          @current_event_id = events.last.id
          EventSourcery.logger.debug { "Position in stream: #{@current_event_id}" }
        end
      end
    end
  end
end
