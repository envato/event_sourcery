# frozen_string_literal: true

module EventSourcery
  module EventProcessing
    # Keeps every event stream processor class, so they can be found by name or
    # by kind.
    #
    # Classes register themselves when they include {EventStreamProcessor}.
    class EventStreamProcessorRegistry
      # Creates an empty registry.
      def initialize
        @processors = []
      end

      # Registers an event stream processor class.
      #
      # @param klass [Class] the class to register
      def register(klass)
        @processors << klass
      end

      # Finds a registered processor class by its name.
      #
      # @param processor_name [String, Symbol] the name of the processor
      # @return [Class, nil] the processor class, or `nil` if none has that name
      def find(processor_name)
        @processors.find do |processor|
          processor.processor_name == processor_name
        end
      end

      # Finds the registered processor classes that include the given module.
      #
      # @param constant [Module] the module to look for, such as a projector or
      #   reactor module
      # @return [Array<Class>] the matching processor classes; empty if none
      #   match
      def by_type(constant)
        @processors.select do |processor|
          processor.included_modules.include?(constant)
        end
      end

      # @return [Array<Class>] every registered processor class
      def all
        @processors
      end
    end
  end
end
