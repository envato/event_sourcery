# frozen_string_literal: true

module EventSourcery
  module Memory
    # Turns a class into an in-memory projector: an event stream processor that
    # registers its handlers with `project`, and uses
    # {Memory::Config#event_tracker} unless given another tracker.
    module Projector
      def self.included(base)
        base.include(EventSourcery::EventProcessing::EventStreamProcessor)
        base.include(InstanceMethods)
        base.class_eval do
          class << self
            alias_method :project, :process
            alias_method :projector_name, :processor_name
          end
        end
      end

      # Instance methods for in-memory projectors.
      module InstanceMethods
        # @param tracker [Tracker] Optional. Defaults to
        #   {Memory::Config#event_tracker}.
        def initialize(tracker: EventSourcery::Memory.config.event_tracker)
          @tracker = tracker
        end

        # Projects the given event by running the handlers registered for its
        # type.
        #
        # @param event [Event] the event to project
        # @raise [EventProcessingError] if a handler raises
        def project(event)
          process(event)
        end
      end
    end
  end
end
