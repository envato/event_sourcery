# frozen_string_literal: true

module EventSourcery
  module EventProcessing
    module ErrorHandlers
      # Error handler that reports each error, waits one second and retries,
      # forever.
      #
      # This is the default error handler.
      class ConstantRetry
        include EventSourcery::EventProcessing::ErrorHandlers::ErrorHandler

        # The seconds {#with_error_handling} waits before each retry.
        #
        # @api private
        DEFAULT_RETRY_INTERVAL = 1

        # @param processor_name [String] the name of the processor, used when
        #   reporting errors
        def initialize(processor_name:)
          @processor_name = processor_name
          @retry_interval = DEFAULT_RETRY_INTERVAL
        end

        # Runs the block. If it raises a `StandardError`, reports the error to
        # the log and {Config#on_event_processor_error}, waits one second and
        # runs the block again.
        def with_error_handling
          yield
        rescue StandardError => e
          report_error(e)
          sleep(@retry_interval)

          retry
        end
      end
    end
  end
end
