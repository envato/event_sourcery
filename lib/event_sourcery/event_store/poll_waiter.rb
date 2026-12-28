# frozen_string_literal: true

module EventSourcery
  module EventStore
    # Calls a block repeatedly, sleeping between calls, until `:stop` is thrown.
    #
    # A {Subscription} uses it to poll the event store.
    class PollWaiter
      #
      # @param interval [Float] Optional. Seconds to sleep between calls.
      #   Defaults to `0.5`.
      def initialize(interval: 0.5)
        @interval = interval
      end

      # Calls the block and sleeps, repeatedly, until `:stop` is thrown (usually
      # by a subscription master).
      #
      # @param block [Proc] code block to be called when polling
      #
      # @see SignalHandlingSubscriptionMaster
      # @see Subscription
      def poll(&block)
        catch(:stop) do
          loop do
            block.call
            sleep @interval
          end
        end
      end
    end
  end
end
