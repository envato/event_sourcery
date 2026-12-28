# frozen_string_literal: true

module EventSourcery
  module EventProcessing
    module ErrorHandlers
      # Error handler that reports each error and retries, forever, waiting
      # longer each time the same event fails again.
      #
      # The wait starts at one second and doubles each time the same event
      # fails, up to 64 seconds. It goes back to one second when a different
      # event fails, or when an error isn't tied to an event.
      class ExponentialBackoffRetry
        include EventSourcery::EventProcessing::ErrorHandlers::ErrorHandler

        # The seconds {#with_error_handling} waits before the first retry.
        #
        # @api private
        DEFAULT_RETRY_INTERVAL = 1

        # The most seconds {#with_error_handling} waits before a retry.
        #
        # @api private
        MAX_RETRY_INTERVAL = 64

        # @param processor_name [String] the name of the processor, used when
        #   reporting errors
        def initialize(processor_name:)
          @processor_name = processor_name
          @retry_interval = DEFAULT_RETRY_INTERVAL
          @error_event_uuid = nil
        end

        # Runs the block. If it raises a `StandardError`, reports the error to
        # the log and {Config#on_event_processor_error}, waits, and runs the
        # block again.
        def with_error_handling
          yield
        rescue StandardError => e
          report_error(e)
          update_retry_interval(e)
          sleep(@retry_interval)
          EventSourcery.logger.info do
            "Retrying #{@processor_name} with error: #{e.message} at interval=#{@retry_interval}"
          end
          retry
        end

        private

        def update_retry_interval(error)
          if error.instance_of?(EventSourcery::EventProcessingError)
            if @error_event_uuid == error.event.uuid
              @retry_interval *= 2 if @retry_interval < MAX_RETRY_INTERVAL
            else
              @error_event_uuid = error.event.uuid
              @retry_interval = DEFAULT_RETRY_INTERVAL
            end
          else
            @retry_interval = DEFAULT_RETRY_INTERVAL
          end
        end
      end
    end
  end
end
