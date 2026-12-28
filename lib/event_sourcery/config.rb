# frozen_string_literal: true

require 'logger'

module EventSourcery
  # Configuration settings for EventSourcery.
  class Config
    # The default Proc an aggregate calls, with the event and the aggregate,
    # when it loads or applies an event it has no handler for.
    #
    # An aggregate can override it with the `on_unknown_event:` argument of
    # {AggregateRoot#initialize}. By default it raises
    # {AggregateRoot::UnknownEventError}.
    #
    # @return [Proc]
    attr_accessor :on_unknown_event

    # A Proc called with the exception and the processor name each time an event
    # stream processor's error handler catches an error.
    #
    # Use it to report errors, e.g. to an error reporting service like Rollbar.
    # By default it does nothing.
    #
    # @return [Proc]
    attr_accessor :on_event_processor_error

    # A Proc called with the exception and the processor name when an unhandled
    # exception ends an event stream processor's process.
    #
    # Use it to report errors, e.g. to an error reporting service like Rollbar.
    # By default it does nothing.
    #
    # @return [Proc]
    attr_accessor :on_event_processor_critical_error

    # Converts between event classes and the type strings stored with events.
    # Defaults to {EventStore::EventTypeSerializers::Underscored}.
    #
    # @return [#serialize, #deserialize]
    attr_accessor :event_type_serializer

    # The error handler class each event stream processor uses to handle errors.
    # Defaults to {EventProcessing::ErrorHandlers::ConstantRetry}.
    #
    # @return [Class]
    attr_accessor :error_handler_class

    attr_writer :logger,
                :event_body_serializer,
                :event_builder

    # The most events a subscription reads from the event store at a time.
    # Defaults to 1000.
    #
    # @return [Integer]
    attr_accessor :subscription_batch_size

    # @api private
    def initialize
      @on_unknown_event = proc { |event, aggregate|
        raise AggregateRoot::UnknownEventError, "#{event.type} is unknown to #{aggregate.class.name}"
      }
      @on_event_processor_error = proc { |exception, processor_name|
        # Does nothing by default.
      }
      @on_event_processor_critical_error = proc { |exception, processor_name|
        # Does nothing by default.
      }
      @event_builder = nil
      @event_type_serializer = EventStore::EventTypeSerializers::Underscored.new
      @error_handler_class = EventProcessing::ErrorHandlers::ConstantRetry
      @subscription_batch_size = 1000
    end

    # The logger EventSourcery writes to. By default EventSourcery logs to
    # STDOUT at level `Logger::INFO`.
    #
    # @return [Logger]
    def logger
      @logger ||= ::Logger.new($stdout).tap do |logger|
        logger.level = Logger::INFO
      end
    end

    # The event builder an event store uses to build event instances. By default
    # it is an {EventStore::EventBuilder}. Provide a custom builder here to
    # change how an event is built.
    #
    # @return [#build]
    def event_builder
      @event_builder || EventStore::EventBuilder.new(event_type_serializer: @event_type_serializer)
    end

    # The serializer that converts an event's body when the event is created. By
    # default it is an {EventBodySerializer} that stringifies hash keys and
    # converts times to ISO 8601 strings, inside nested hashes and arrays too.
    # Add serializers for other types with {EventBodySerializer#add}.
    #
    # @return [EventBodySerializer]
    def event_body_serializer
      @event_body_serializer ||=
        EventBodySerializer
        .new
        .add(Hash, EventBodySerializer::HashSerializer)
        .add(Array, EventBodySerializer::ArraySerializer)
        .add(Time, &:iso8601)
    end
  end
end
