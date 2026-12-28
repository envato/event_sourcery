# frozen_string_literal: true

module EventSourcery
  module EventProcessing
    # Turns a class into an event stream processor: it subscribes to an event
    # source, runs the handlers registered with {ClassMethods#process} for each
    # event, and records its position with a tracker.
    #
    # Including it registers the class in
    # {EventSourcery.event_stream_processor_registry}.
    module EventStreamProcessor
      def self.included(base)
        base.extend(ClassMethods)
        base.include(InstanceMethods)
        base.prepend(ProcessHandler)
        EventSourcery.event_stream_processor_registry.register(base)
        base.class_eval do
          @event_handlers = Hash.new { |hash, key| hash[key] = [] }
          @all_event_handler = nil
        end
      end

      # Instance methods for event stream processors.
      module InstanceMethods
        # @param tracker [#setup, #processed_event, #last_processed_event_id]
        #   records how far through the event stream the processor has got
        def initialize(tracker:)
          @tracker = tracker
        end
      end

      # Handles the processing of individual events with error handling.
      module ProcessHandler
        # Runs the handlers registered for the event's type, then the catch-all
        # handler, if any.
        #
        # @param event [Event] the event to process
        # @raise [EventProcessingError] if a handler raises; the handler's error
        #   is its `cause`
        def process(event)
          @_event = event
          handlers = (self.class.event_handlers[event.type] + [self.class.all_event_handler]).compact
          handlers.each do |handler|
            instance_exec(event, &handler)
          end
          @_event = nil
        rescue StandardError
          raise EventProcessingError.new(event: event, processor: self)
        end
      end

      # Class methods for configuring event stream processors.
      module ClassMethods
        # @return [Array<String>, nil] the event types with a handler, or `nil`
        #   if no handler names an event type
        attr_reader :processes_event_types

        # @return [Hash{String => Array<Proc>}] the handlers registered for each
        #   event type
        attr_reader :event_handlers

        # @return [Proc, nil] the catch-all handler, which runs for every event
        attr_reader :all_event_handler

        # Whether this processor has a handler for the given event type.
        #
        # A catch-all handler doesn't count: a processor that has only a
        # catch-all handler returns `nil`.
        #
        # @param event_type [#to_s] the event type to check
        # @return [Boolean, nil]
        def processes?(event_type)
          processes_event_types&.include?(event_type.to_s)
        end

        # Sets the processor's name when given one; otherwise returns it.
        #
        # The name identifies the processor to its tracker and in logs. It
        # defaults to the class name.
        #
        # @param name [String, Symbol] Optional. The name to set.
        # @return [String, Symbol] the processor's name
        def processor_name(name = nil)
          if name
            @processor_name = name
          else
            (defined?(@processor_name) && @processor_name) || self.name
          end
        end

        # Registers a block that processes events of the given classes.
        #
        # With no event classes, the block is a catch-all handler that runs for
        # every event. The block runs in the context of the processor instance.
        #
        # @param event_classes [Array<Class>] the event classes to process
        # @yieldparam event [Event] the event being processed
        # @raise [MultipleCatchAllHandlersDefined] if a catch-all handler is
        #   already registered
        def process(*event_classes, &block)
          if event_classes.empty?
            if @all_event_handler
              raise MultipleCatchAllHandlersDefined, 'Attempting to define multiple catch-all event handlers.'
            end

            @all_event_handler = block
          else
            @processes_event_types ||= []
            event_classes.each do |event_class|
              @processes_event_types << event_class.type
              @event_handlers[event_class.type] << block
            end
          end
        end
      end

      # @return [Array<String>, nil] the event types this processor has a
      #   handler for
      # @see ClassMethods#processes_event_types
      def processes_event_types
        self.class.processes_event_types
      end

      # Sets up the tracker to record this processor's position.
      def setup
        tracker.setup(processor_name)
      end

      # Resets this processor's position, so it processes the event stream again
      # from the beginning.
      def reset
        tracker.reset_last_processed_event_id(processor_name)
      end

      # @return [Integer] the ID of the last event this processor processed, or
      #   0 if none
      def last_processed_event_id
        tracker.last_processed_event_id(processor_name)
      end

      # @return [String, Symbol] this processor's name
      # @see ClassMethods#processor_name
      def processor_name
        self.class.processor_name
      end

      # @return [Boolean, nil] whether this processor has a handler for the
      #   given event type
      # @see ClassMethods#processes?
      def processes?(event_type)
        self.class.processes?(event_type)
      end

      # Processes events from the given event source, starting after the last
      # processed event, until the subscription master requests a shutdown.
      #
      # @param event_source [EventStore::EventSource] the event source to
      #   subscribe to
      # @param subscription_master [#shutdown_if_requested] stops the
      #   subscription when a shutdown is requested. Defaults to a
      #   {EventStore::SignalHandlingSubscriptionMaster}.
      def subscribe_to(event_source, subscription_master: EventStore::SignalHandlingSubscriptionMaster.new)
        setup
        event_source.subscribe(from_id: last_processed_event_id + 1,
                               event_types: processes_event_types,
                               subscription_master: subscription_master) do |events|
          process_events(events, subscription_master)
        end
      end

      # @return [Object] the tracker that records this processor's position
      attr_accessor :tracker

      private

      attr_reader :_event

      def process_events(events, subscription_master)
        events.each do |event|
          subscription_master.shutdown_if_requested
          process(event)
          tracker.processed_event(processor_name, event.id)
          EventSourcery.logger.debug { "[#{processor_name}] Processed event: #{event.inspect}" }
        end
        EventSourcery.logger.info { "[#{processor_name}] Processed up to event id: #{events.last.id}" }
      end
    end
  end
end
