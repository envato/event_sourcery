# frozen_string_literal: true

module EventSourcery
  # Builds an aggregate root's state from its events and records the new events
  # it applies.
  #
  # Include it in your aggregate root classes, as shown in the example code.
  #
  # Excerpt from
  # {https://github.com/envato/event_sourcery/blob/HEAD/README.md#aggregates-and-command-handling EventSourcery Core Concepts}
  # on Aggregates follows:
  #
  # === Aggregates and Command Handling
  #
  #   An aggregate is a cluster of domain objects that can be treated as a
  #   single unit. Every transaction is scoped to a single aggregate. An
  #   aggregate will have one of its component objects be the aggregate root.
  #   Any references from outside the aggregate should only go to the
  #   aggregate root. The root can thus ensure the integrity of the aggregate
  #   as a whole.
  #
  #   — DDD Aggregate
  #
  # Clients execute domain transactions against the system by issuing commands
  # against aggregate roots. The result of these commands is new events being
  # saved to the event store. A typical EventSourcery application will have one
  # or more aggregate roots with multiple commands.
  #
  # The following partial example is taken from the EventSourceryTodoApp. Refer
  # to a more complete example
  # {https://github.com/envato/event_sourcery_todo_app/blob/HEAD/app/aggregates/todo.rb here}.
  #
  # @example
  #   module EventSourceryTodoApp
  #     module Aggregates
  #       class Todo
  #         include EventSourcery::AggregateRoot
  #
  #         # An event handler that updates the aggregate's state from an event
  #         apply TodoAdded do |event|
  #           @added = true
  #         end
  #
  #         # Method on the aggregate that processes a command and emits an
  #         # event as a result
  #         def add(payload)
  #           raise UnprocessableEntity, "Todo #{id.inspect} already exists" if added
  #
  #           apply_event(TodoAdded,
  #                       aggregate_id: id,
  #                       body: payload,
  #           )
  #         end
  #
  #         private
  #
  #         attr_reader :added
  #       end
  #     end
  #   end
  module AggregateRoot
    # Raised by default when an aggregate loads or applies an event that it has
    # no {ClassMethods#apply} handler for. Change this with
    # {Config#on_unknown_event} or the aggregate's `on_unknown_event:` argument.
    UnknownEventError = Class.new(RuntimeError)

    def self.included(base)
      base.extend(ClassMethods)
      base.class_eval do
        @event_handlers = Hash.new { |hash, key| hash[key] = [] }
      end
    end

    # Class methods for aggregate root event handling configuration.
    module ClassMethods
      # The event handlers registered with {#apply}, keyed by event type.
      #
      # @return [Hash{String => Array<Proc>}]
      attr_reader :event_handlers

      # Registers a block that updates the aggregate's state when it loads or
      # applies the given events.
      #
      # The block runs in the context of the aggregate instance.
      #
      # @param event_classes [Array<Class>] one or more event classes the
      #   handler is for
      # @yieldparam event [Event] the event being loaded or applied
      #
      # @example
      #   apply TodoAdded do |event|
      #     @added = true
      #   end
      def apply(*event_classes, &block)
        event_classes.each do |event_class|
          @event_handlers[event_class.type] << block
        end
      end
    end

    # Builds an aggregate instance and replays the given events to form its
    # current state.
    #
    # @param id [#to_str] UUID of the aggregate instance
    # @param events [Array<Event>] the aggregate's events, in order
    # @param on_unknown_event [Proc] Optional. Called with the event and the
    #   aggregate when an event has no handler registered with
    #   {ClassMethods#apply}. Defaults to {Config#on_unknown_event}.
    # @raise [UnknownEventError] by default, if an event has no handler
    def initialize(id, events, on_unknown_event: EventSourcery.config.on_unknown_event)
      @id = id.to_str
      @version = 0
      @on_unknown_event = on_unknown_event
      @changes = []
      load_history(events)
    end

    # The events applied since the aggregate was loaded, which are yet to be
    # saved.
    #
    # @return [Array<Event>]
    attr_reader :changes

    # Current version of the aggregate: the number of events it has loaded plus
    # the number of new events it has applied.
    #
    # @return [Integer]
    attr_reader :version

    # Forgets the events in {#changes}, once they have been saved.
    #
    # @api private
    def clear_changes
      @changes.clear
    end

    private

    def load_history(events)
      events.each do |event|
        mutate_state_from(event)
      end
    end

    attr_reader :id

    def apply_event(event_class, options = {})
      event = event_class.new(**options.merge(aggregate_id: id))
      mutate_state_from(event)
      @changes << event
    end

    def mutate_state_from(event)
      handlers = self.class.event_handlers[event.type]
      if handlers.any?
        handlers.each do |handler|
          instance_exec(event, &handler)
        end
      else
        @on_unknown_event.call(event, self)
      end
      increment_version
    end

    def increment_version
      @version += 1
    end
  end
end
