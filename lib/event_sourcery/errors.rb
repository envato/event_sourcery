# frozen_string_literal: true

module EventSourcery
  # The base class of EventSourcery's errors, except
  # {AggregateRoot::UnknownEventError}.
  Error = Class.new(StandardError)

  # Raised by a tracker when it can't set up tracking for an event stream
  # processor: for example, when another copy of the processor holds its lock.
  UnableToLockProcessorError = Class.new(Error)

  # Raised by an event store when events are saved with an expected version that
  # doesn't match the aggregate's current version.
  ConcurrencyError = Class.new(Error)

  # Raised by an event store when one call saves events for more than one
  # aggregate.
  AtomicWriteToMultipleAggregatesNotSupported = Class.new(Error)

  # Raised when an event stream processor defines more than one catch-all
  # `process` handler.
  MultipleCatchAllHandlersDefined = Class.new(Error)

  # Wraps an error raised while an event stream processor processes an event,
  # and names the processor and the event in its message.
  #
  # The original error is available as `cause`.
  class EventProcessingError < Error
    # @return [Event] the event that was being processed
    attr_reader :event

    # @return [EventProcessing::EventStreamProcessor] the processor that raised
    #   the error
    attr_reader :processor

    # @param event [Event] the event that was being processed
    # @param processor [EventProcessing::EventStreamProcessor] the processor
    #   that raised the error
    def initialize(event:, processor:)
      super()
      @event = event
      @processor = processor
    end

    # The processor, the event and the original error, one per line.
    #
    # @return [String]
    def message
      parts = []
      parts << "#<#{processor.class} @@processor_name=#{processor.processor_name.inspect}>"
      parts << "#<#{event.class} @id=#{event.id.inspect}, @uuid=#{event.uuid.inspect}, @type=#{event.type.inspect}>"
      parts << "#<#{cause.class}: #{cause.message}>"
      "#{parts.join("\n")}\n"
    end
  end
end
