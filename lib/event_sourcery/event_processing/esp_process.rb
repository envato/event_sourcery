# frozen_string_literal: true

module EventSourcery
  module EventProcessing
    # Runs one event stream processor in the current process. {ESPRunner} forks
    # a child process for each processor and runs it with an ESPProcess.
    class ESPProcess
      # The `after_fork` hook used when none is given: does nothing.
      DEFAULT_AFTER_FORK = ->(event_processor) {}

      # @param event_processor [EventStreamProcessor] the processor to run
      # @param event_source [EventStore::EventSource] the event source it
      #   subscribes to
      # @param subscription_master [#shutdown_if_requested] stops the
      #   subscription when a shutdown is requested. Defaults to a
      #   {EventStore::SignalHandlingSubscriptionMaster}, which requests one
      #   when the process receives `TERM` or `INT`.
      # @param after_fork [Proc] Optional. Called with the processor before it
      #   starts.
      def initialize(event_processor:,
                     event_source:,
                     subscription_master: EventStore::SignalHandlingSubscriptionMaster.new,
                     after_fork: nil)
        @event_processor = event_processor
        @event_source = event_source
        @subscription_master = subscription_master
        @after_fork = after_fork || DEFAULT_AFTER_FORK
      end

      # Names the process after the processor's class, calls the `after_fork`
      # hook, then subscribes the processor to the event source until a shutdown
      # is requested.
      #
      # The configured error handler deals with errors. If an exception escapes
      # it, this logs the exception, passes it to
      # {Config#on_event_processor_critical_error}, and raises it again.
      def start
        name_process
        @after_fork.call(@event_processor)
        error_handler.with_error_handling do
          EventSourcery.logger.info("Starting #{processor_name}")
          subscribe_to_event_stream
          EventSourcery.logger.info("Stopping #{processor_name}")
        end
      rescue Exception => e # rubocop:disable Lint/RescueException
        EventSourcery.logger.fatal("An unhandled exception occurred in #{processor_name}")
        EventSourcery.logger.fatal(e)
        EventSourcery.config.on_event_processor_critical_error.call(e, processor_name)
        raise e
      end

      private

      def processor_name
        @event_processor.processor_name.to_s
      end

      def error_handler
        @error_handler ||= EventSourcery.config.error_handler_class.new(processor_name: processor_name)
      end

      def name_process
        Process.setproctitle(@event_processor.class.name)
      end

      def subscribe_to_event_stream
        @event_processor.subscribe_to(@event_source,
                                      subscription_master: @subscription_master)
      end
    end
  end
end
