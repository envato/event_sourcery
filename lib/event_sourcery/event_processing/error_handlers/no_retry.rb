# frozen_string_literal: true

module EventSourcery
  module EventProcessing
    module ErrorHandlers
      # Error handler that exits the process on error without retrying.
      class NoRetry
        include EventSourcery::EventProcessing::ErrorHandlers::ErrorHandler

        # @param processor_name [String] the name of the processor, used when
        #   reporting errors
        def initialize(processor_name:)
          @processor_name = processor_name
        end

        # Runs the block. If it raises a `StandardError`, reports the error to
        # the log and {Config#on_event_processor_error}, then exits the process
        # with a failure status.
        def with_error_handling
          yield
        rescue StandardError => e
          report_error(e)
          Process.exit(false)
        end
      end
    end
  end
end
