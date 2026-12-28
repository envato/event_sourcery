# frozen_string_literal: true

module EventSourcery
  module EventProcessing
    module ErrorHandlers
      # The interface every error handler implements, and the error reporting
      # they share.
      #
      # An error handler wraps a running event stream processor.
      # {Config#error_handler_class} chooses which one is used.
      module ErrorHandler
        # Runs the block, handling any `StandardError` it raises.
        # Implementations decide whether to retry or to give up.
        #
        # @raise [NotImplementedError] always; error handlers must override it
        def with_error_handling
          raise NotImplementedError, 'Please implement #with_error_handling method'
        end

        private

        def report_error(error)
          error = error.cause if error.instance_of?(EventSourcery::EventProcessingError)
          EventSourcery.logger.error(
            "Processor #{@processor_name} failed with #{error}.\n#{error.backtrace.join("\n")}"
          )

          EventSourcery.config.on_event_processor_error.call(error, @processor_name)
        end
      end
    end
  end
end
