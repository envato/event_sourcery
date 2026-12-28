# frozen_string_literal: true

module EventSourcery
  module Memory
    # Records, in memory, the ID of the last event each event stream processor
    # processed, so it can carry on from there.
    #
    # Note: This is not persisted and is generally used for testing.
    class Tracker
      # Creates a tracker with no processors.
      def initialize
        @state = Hash.new(0)
      end

      # Starts tracking a processor, or resets it, at event ID 0.
      #
      # @param processor_name [String] the name of the processor to track
      def setup(processor_name)
        @state[processor_name.to_s] = 0
      end

      # Records that the processor has processed the event with the given ID.
      #
      # @param processor_name [String] the name of the processor
      # @param event_id [Integer] the ID of the event it processed
      def processed_event(processor_name, event_id)
        @state[processor_name.to_s] = event_id
      end

      alias reset_last_processed_event_id setup

      # Returns the ID of the last event the processor processed.
      #
      # @param processor_name [String] the name of the processor
      # @return [Integer] the event ID, or 0 if it hasn't processed any
      def last_processed_event_id(processor_name)
        @state[processor_name.to_s]
      end

      # @return [Array<String>] the names of the tracked processors
      def tracked_processors
        @state.keys
      end
    end
  end
end
